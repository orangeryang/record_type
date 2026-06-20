import Foundation
import Combine

/// 单日聚合记录。始终只保存频次与时间分布，从不保存字符顺序。
struct DayRecord: Codable {
    var dateKey: String
    var total: Int = 0
    var hourCounts: [Double] = Array(repeating: 0, count: 24)
    var keyCounts: [String: Int] = [:]
    var categoryCounts: [String: Int] = [:]
    var backspaceCount: Int = 0
    var immediateBackspaceCount: Int = 0   // 「即时回删」：刚敲完就删（<1.5s），更接近真实手滑
    var activeSeconds: Double = 0

    init(dateKey: String) { self.dateKey = dateKey }
}

/// Top 按键条目（频次排行）。
struct KeyCount: Equatable {
    let label: String
    let count: Int
}

/// 按键分类占比（频次环图）。
struct CategoryShare: Equatable {
    let category: KeyCategory
    let name: String
    let share: Double
}

/// 某天的聚合值（趋势柱状）。
struct DayValue: Equatable {
    let label: String
    let value: Double
}

/// 提供给视图的只读快照。由计时器在主线程上周期性地从原子计数器重建，
/// 把「高频记录」与「界面刷新」彻底解耦，避免每次敲击都触发重绘。
/// 实现 Equatable：仅当内容真正变化时才发布，空闲时不重复触发重绘。
struct StatsSnapshot: Equatable {
    var hasRealData = false

    // Dashboard
    var todayTotal = 0
    var deltaPercent = 0
    var wpm = 0
    var activeMinutes = 0
    var backspaceRate = 0.0
    var favoriteKey = "—"
    var favoriteKeyCount = 0
    var recordedDays = 0
    var hours: [Double] = Array(repeating: 0, count: 24)

    // Heatmap
    var keyHeat: [String: Double] = [:]   // 归一化到 0–1
    var hottestKey = "—"
    var hottestShare = 0
    var busiestFinger = "—"
    var leftHandPercent = 0
    var rightHandPercent = 0

    // Curve
    var yesterdayHours: [Double] = Array(repeating: 0, count: 24)
    var weekHours: [Double] = Array(repeating: 0, count: 24)      // 本周各时段累加
    var monthHours: [Double] = Array(repeating: 0, count: 24)     // 本月各时段累加
    var peakHour = 0
    var quietHour = 0
    var nightPercent = 0

    // Freq
    var topKeys: [KeyCount] = []
    var categoryShare: [CategoryShare] = []

    // Trends
    var weekly: [DayValue] = []
    var calendar: [Double] = []
    var weekTotalK = 0.0
    var streakDays = 0
    var bestDay = "—"

    // Menu bar
    var sessionKeys = 0
}

/// 键盘统计的中枢：接收按键事件、做 O(1) 聚合、持久化，并对外发布快照。
final class StatsStore: ObservableObject {

    @Published private(set) var snapshot = StatsSnapshot()

    private let lock = NSLock()
    private var today: DayRecord
    private var history: [DayRecord] = []          // 过去若干天，旧→新
    private var charTimestamps: [TimeInterval] = []  // 近 60s 字符敲击时刻，用于 WPM
    private var lastEventTime: TimeInterval = 0
    private var sessionKeys = 0
    private var dirty = false               // 有未落盘的改动
    private var snapshotDirty = false       // 有未反映到快照的改动
    private let idleThreshold: TimeInterval = 5      // 间隔大于此值不计入「活跃时长」
    private let maxHistoryDays = 60
    private let storeURL: URL

    private let calendar = Calendar.current   // 缓存实例，避免热路径反复取 .current
    private var dayEnd: TimeInterval = 0      // 当天结束（次日 00:00）时间戳：跨天判断退化为一次比较

    private var refreshTimer: Timer?
    private var saveTimer: Timer?

    init() {
        storeURL = StatsStore.makeStoreURL()
        today = DayRecord(dateKey: StatsStore.dateKey(for: Date()))
        removeLegacyRecentSequenceFile()
        load()
        rebuildSnapshot(force: true)
        startTimers()
    }

    // MARK: - 记录（可能在监听线程上被调用）

    func record(keyCode: UInt16) {
        // 所有耗时计算放在锁外完成，临界区只保留 O(1) 纯计数。
        let now = Date().timeIntervalSince1970
        let date = Date(timeIntervalSince1970: now)
        let token = KeyMap.token(for: keyCode)
        let hour = calendar.component(.hour, from: date)
        let isBackspace = keyCode == KeyMap.backspaceCode
        let producesText = token.category.producesText

        lock.lock()
        rolloverIfNeeded(now: now, date: date)

        today.total += 1
        today.keyCounts[token.label, default: 0] += 1
        today.categoryCounts[token.category.rawValue, default: 0] += 1
        today.hourCounts[hour] += 1

        if isBackspace {
            today.backspaceCount += 1
            // 距上一次按键很短的退格 = 打错马上删，才算「手滑」；回头编辑的退格不计。
            if lastEventTime > 0, now - lastEventTime < 1.5 {
                today.immediateBackspaceCount += 1
            }
        }

        if lastEventTime > 0 {
            let gap = now - lastEventTime
            if gap < idleThreshold { today.activeSeconds += gap }
        }
        lastEventTime = now

        // WPM 只统计真正产生字符的键（字母/数字/标点/空格回车），
        // 排除退格、方向键、修饰键 —— 这样「输入速度」才经得起推敲。
        if producesText {
            charTimestamps.append(now)
        }

        sessionKeys += 1
        dirty = true
        snapshotDirty = true
        lock.unlock()
    }

    /// 实时输入强度（0–1）：由最近 `window` 秒内的真实敲击数得出，供状态栏动画跟随。
    /// 窗口很短（更跟手），不敲键时迅速回到 0。`sensitivity` 越高越容易满格。
    func liveIntensity(window: TimeInterval = 1.2, sensitivity: Double = 0.7) -> Double {
        let now = Date().timeIntervalSince1970
        lock.lock()
        let recent = charTimestamps.reduce(0.0) { $0 + (now - $1 < window ? 1 : 0) }
        lock.unlock()
        // 满格所需击键数：灵敏度高 → ~4 击即满，灵敏度低 → 需 ~11 击（按 1.2s 窗口）。
        let needed = 11 - 7 * max(0, min(1, sensitivity))
        return max(0, min(1, recent / needed))
    }

    /// 净手速（WPM）：取最近一段时间的字符敲击，**只累加连续打字（相邻间隔 < 2s）的时间**作为分母，
    /// 把所有停顿排除在外。停止打字后窗口内字符渐少，自然回落到 0。
    /// 标准换算：5 个字符 ≈ 1 个词。
    static func activeWPM(_ timestamps: [TimeInterval], now: TimeInterval,
                          window: TimeInterval = 14, activeGap: TimeInterval = 2.0) -> Int {
        let recent = timestamps.filter { now - $0 <= window }.sorted()
        guard recent.count >= 3 else { return 0 }   // 样本太少不估算
        var activeSpan = 0.0
        var chars = 0
        for i in 1..<recent.count {
            let gap = recent[i] - recent[i - 1]
            if gap <= activeGap {        // 这一击与上一击是「连续打字」
                activeSpan += gap
                chars += 1
            }
        }
        guard activeSpan >= 0.5 else { return 0 }
        let words = Double(chars) / 5.0
        return Int((words / (activeSpan / 60.0)).rounded())
    }

    // MARK: - 计时器

    private func startTimers() {
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in
            self?.rebuildSnapshot()
        }
        saveTimer = Timer.scheduledTimer(withTimeInterval: 12, repeats: true) { [weak self] _ in
            self?.persistIfDirty()
        }
    }

    /// 跨天时把「今天」并入历史并新建当天记录。
    /// 绝大多数按键 `now < dayEnd`，只做一次浮点比较即返回，不触碰 DateFormatter / Calendar。
    private func rolloverIfNeeded(now: TimeInterval, date: Date) {
        guard now >= dayEnd else { return }
        let currentKey = StatsStore.dateKey(for: date)
        if currentKey != today.dateKey {
            history.append(today)
            if history.count > maxHistoryDays { history.removeFirst(history.count - maxHistoryDays) }
            today = DayRecord(dateKey: currentKey)
        }
        dayEnd = Self.startOfNextDay(after: date, calendar: calendar)
    }

    /// 次日 00:00 的时间戳，作为当天的右边界。
    private static func startOfNextDay(after date: Date, calendar: Calendar) -> TimeInterval {
        let start = calendar.startOfDay(for: date)
        let next = calendar.date(byAdding: .day, value: 1, to: start) ?? date.addingTimeInterval(86400)
        return next.timeIntervalSince1970
    }

    // MARK: - 快照重建

    /// 重建只读快照。`force` 用于 init / 注入测试数据时强制刷新。
    private func rebuildSnapshot(force: Bool = false) {
        lock.lock()
        let now = Date().timeIntervalSince1970
        charTimestamps.removeAll { now - $0 > 60 }
        // 无新按键、且没有活跃字符仍在影响 WPM 时，快照不会变化，跳过整轮派生计算。
        guard force || snapshotDirty || !charTimestamps.isEmpty else {
            lock.unlock(); return
        }
        snapshotDirty = false
        let today = self.today
        let history = self.history
        let recentChars = charTimestamps   // 复制一份在锁外计算
        let session = sessionKeys
        lock.unlock()

        let wpm = Self.activeWPM(recentChars, now: now)

        var snap = StatsSnapshot()
        let hasData = today.total > 0
        snap.hasRealData = hasData
        guard hasData else {
            if snap != snapshot { snapshot = snap }   // 无真实数据：全部为零，界面显示空状态
            return
        }

        // —— Dashboard ——
        snap.todayTotal = today.total
        snap.wpm = wpm   // 净手速：只按真正连续打字的时间算，排除停顿（见 activeWPM）
        snap.activeMinutes = Int(today.activeSeconds / 60)

        // 手滑率 = 即时回删 / 输入字符 × 100：每打 100 个字符，有几次「打错马上删」。
        let textKeys = [KeyCategory.letter, .number, .punct, .spaceReturn]
            .reduce(0) { $0 + (today.categoryCounts[$1.rawValue] ?? 0) }
        snap.backspaceRate = textKeys > 0 ? Double(today.immediateBackspaceCount) / Double(textKeys) * 100 : 0

        snap.hours = today.hourCounts
        snap.sessionKeys = session

        let yesterday = history.last
        if let y = yesterday, y.total > 0 {
            snap.deltaPercent = Int((Double(today.total - y.total) / Double(y.total) * 100).rounded())
            snap.yesterdayHours = y.hourCounts
        } else {
            snap.yesterdayHours = today.hourCounts.map { $0 * 0.78 }
        }

        // 本周 / 本月各时段累加（供高频时段曲线的时间范围切换使用）。
        let allDays = history + [today]
        snap.weekHours = Self.sumHours(allDays.suffix(7))
        snap.monthHours = Self.sumHours(allDays.suffix(30))

        if let fav = today.keyCounts.max(by: { $0.value < $1.value }) {
            snap.favoriteKey = StatsStore.prettyLabel(fav.key)
            snap.favoriteKeyCount = fav.value
        }

        snap.recordedDays = Self.daysWithData(today: today, history: history)
        snap.streakDays = Self.streak(today: today, history: history)

        // —— Heatmap ——
        let maxKey = max(today.keyCounts.values.max() ?? 1, 1)
        snap.keyHeat = today.keyCounts.mapValues { min(1, Double($0) / Double(maxKey)) }
        if let hottest = today.keyCounts.max(by: { $0.value < $1.value }) {
            snap.hottestKey = StatsStore.prettyLabel(hottest.key)
            snap.hottestShare = Int((Double(hottest.value) / Double(today.total) * 100).rounded())
        }
        let hands = Self.handBreakdown(today.keyCounts)
        snap.leftHandPercent = hands.left
        snap.rightHandPercent = hands.right
        snap.busiestFinger = hands.finger

        // —— Curve ——
        snap.peakHour = today.hourCounts.indices.max(by: { today.hourCounts[$0] < today.hourCounts[$1] }) ?? 15
        let nonZero = today.hourCounts.indices.filter { today.hourCounts[$0] > 0 }
        snap.quietHour = (nonZero.min(by: { today.hourCounts[$0] < today.hourCounts[$1] })) ?? 4
        let night = (22...23).reduce(0.0) { $0 + today.hourCounts[$1] }
            + (0...5).reduce(0.0) { $0 + today.hourCounts[$1] }
        snap.nightPercent = Int((night / Double(today.total) * 100).rounded())

        // —— Freq ——
        snap.topKeys = today.keyCounts.sorted { $0.value > $1.value }.prefix(8)
            .map { KeyCount(label: $0.key, count: $0.value) }
        snap.categoryShare = Self.categoryBreakdown(today.categoryCounts, total: today.total)

        // —— Trends ——
        snap.weekly = Self.weeklyBreakdown(today: today, history: history)
        snap.calendar = Self.calendarBreakdown(today: today, history: history)
        snap.weekTotalK = (Double(snap.weekly.reduce(0) { $0 + $1.value })) // 已是千次单位
        if let best = snap.weekly.max(by: { $0.value < $1.value }) {
            snap.bestDay = "周" + best.label
        }

        if snap != snapshot { snapshot = snap }
    }

    // MARK: - 派生计算

    static func sumHours<S: Sequence>(_ days: S) -> [Double] where S.Element == DayRecord {
        var acc = Array(repeating: 0.0, count: 24)
        for d in days where d.hourCounts.count == 24 {
            for i in 0..<24 { acc[i] += d.hourCounts[i] }
        }
        return acc
    }

    static func daysWithData(today: DayRecord, history: [DayRecord]) -> Int {
        history.filter { $0.total > 0 }.count + (today.total > 0 ? 1 : 0)
    }

    static func streak(today: DayRecord, history: [DayRecord]) -> Int {
        let cal = Calendar.current
        guard var cursor = Self.date(fromKey: today.dateKey) else {
            return today.total > 0 ? 1 : 0
        }

        var totalsByDate: [String: Int] = [:]
        for day in history {
            totalsByDate[day.dateKey] = day.total
        }
        totalsByDate[today.dateKey] = today.total

        var count = 0
        if today.total > 0 {
            count = 1
        }

        while let previous = cal.date(byAdding: .day, value: -1, to: cursor) {
            cursor = previous
            let key = Self.dateKey(for: cursor)
            guard (totalsByDate[key] ?? 0) > 0 else { break }
            count += 1
        }

        return count
    }

    static func handBreakdown(_ counts: [String: Int]) -> (left: Int, right: Int, finger: String) {
        var left = 0, right = 0
        var fingerTotals: [String: Int] = [:]
        for (label, n) in counts {
            guard let (hand, finger) = KeyMap.fingerMap[label] else { continue }
            fingerTotals[finger, default: 0] += n
            switch hand {
            case .left: left += n
            case .right: right += n
            case .thumb: break
            }
        }
        let sum = max(left + right, 1)
        let leftPct = Int((Double(left) / Double(sum) * 100).rounded())
        let busiest = fingerTotals.max(by: { $0.value < $1.value })?.key ?? "右手食指"
        return (leftPct, 100 - leftPct, busiest)
    }

    static func categoryBreakdown(_ counts: [String: Int], total: Int) -> [CategoryShare] {
        let names: [(KeyCategory, String)] = [
            (.letter, "字母"), (.spaceReturn, "空格 / 回车"),
            (.modifier, "修饰键"), (.punct, "标点"), (.number, "数字")
        ]
        let denom = Double(max(total, 1))
        return names.map { cat, name in
            CategoryShare(category: cat, name: name, share: Double(counts[cat.rawValue] ?? 0) / denom)
        }
    }

    static func weeklyBreakdown(today: DayRecord, history: [DayRecord]) -> [DayValue] {
        let names = ["日", "一", "二", "三", "四", "五", "六"]
        let cal = Calendar.current
        var byKey: [String: Int] = [:]
        for day in history { byKey[day.dateKey] = day.total }
        byKey[today.dateKey] = today.total

        // 取本周一到周日。
        guard let todayDate = Self.date(fromKey: today.dateKey) else { return [] }
        let weekday = cal.component(.weekday, from: todayDate)   // 1=周日
        let mondayOffset = (weekday + 5) % 7                     // 距本周一的天数
        guard let monday = cal.date(byAdding: .day, value: -mondayOffset, to: cal.startOfDay(for: todayDate)) else {
            return []
        }
        var result: [DayValue] = []
        for i in 0..<7 {
            guard let d = cal.date(byAdding: .day, value: i, to: monday) else { continue }
            let key = StatsStore.dateKey(for: d)
            let wd = cal.component(.weekday, from: d) - 1
            result.append(DayValue(label: names[wd], value: Double(byKey[key] ?? 0) / 1000))
        }
        return result
    }

    static func calendarBreakdown(today: DayRecord, history: [DayRecord]) -> [Double] {
        let cal = Calendar.current
        var byKey: [String: Int] = [:]
        for day in history { byKey[day.dateKey] = day.total }
        byKey[today.dateKey] = today.total
        let maxVal = Double(max(byKey.values.max() ?? 1, 1))

        guard let todayDate = Self.date(fromKey: today.dateKey),
              let start = cal.date(byAdding: .day, value: -34, to: cal.startOfDay(for: todayDate)) else {
            return []
        }

        var result: [Double] = []
        for i in 0..<35 {
            guard let d = cal.date(byAdding: .day, value: i, to: start) else { continue }
            let key = StatsStore.dateKey(for: d)
            let v = Double(byKey[key] ?? 0) / maxVal
            result.append(v > 0 ? 0.1 + 0.85 * v : 0.06)
        }
        return result
    }

    // MARK: - 持久化

    private func persistIfDirty() {
        lock.lock()
        let needsSave = dirty
        let payload = Persisted(today: today, history: history)
        dirty = false
        lock.unlock()
        guard needsSave else { return }
        save(payload)
    }

    func flush() { persistIfDirty() }

    private struct Persisted: Codable {
        var today: DayRecord
        var history: [DayRecord]
    }

    private func save(_ payload: Persisted) {
        do {
            let data = try JSONEncoder().encode(payload)
            try data.write(to: storeURL, options: .atomic)
        } catch {
            NSLog("MeowType 保存统计失败: \(error.localizedDescription)")
        }
    }

    private func load() {
        let data: Data
        do {
            data = try Data(contentsOf: storeURL)
        } catch {
            // 首次运行尚无文件属正常，仅在其他读取错误时记录。
            if (error as NSError).code != NSFileReadNoSuchFileError {
                NSLog("MeowType 读取统计失败: \(error.localizedDescription)")
            }
            return
        }
        do {
            let payload = try JSONDecoder().decode(Persisted.self, from: data)
            let todayKey = StatsStore.dateKey(for: Date())
            if payload.today.dateKey == todayKey {
                today = payload.today
                history = payload.history
            } else {
                // 跨天启动：把上次的「今天」并入历史。
                history = payload.history + [payload.today]
                if history.count > maxHistoryDays { history.removeFirst(history.count - maxHistoryDays) }
                today = DayRecord(dateKey: todayKey)
            }
        } catch {
            NSLog("MeowType 解析统计失败: \(error.localizedDescription)")
        }
    }

#if DEBUG
    // MARK: - 自检注入（仅 --selftest 使用，验证聚合管线从输入真实计算输出）

    /// 喂入一组确定的虚拟键码计划，验证各派生指标由输入真实计算得出（而非写死示意值）。
    func injectTestData() {
        let cal = Calendar.current
        let nowHour = cal.component(.hour, from: Date())

        // 一段贴近真实英文打字的按键计划（虚拟键码 → 次数）。
        let plan: [(UInt16, Int)] = [
            (49, 2050), (14, 1540), (51, 1100), (17, 1030), (0, 930), (31, 860),
            (36, 740), (34, 720), (45, 690), (1, 650), (15, 610), (4, 540),
            (37, 500), (2, 470), (8, 430), (32, 420), (46, 400), (13, 380),
            (3, 360), (5, 340), (16, 330), (35, 320), (11, 300), (9, 250),
            (56, 820), (55, 720), (43, 360), (47, 340)
        ]

        lock.lock()
        today = DayRecord(dateKey: today.dateKey)
        for (kc, n) in plan {
            let token = KeyMap.token(for: kc)
            today.keyCounts[token.label, default: 0] += n
            today.categoryCounts[token.category.rawValue, default: 0] += n
            today.total += n
            if kc == KeyMap.backspaceCode {
                today.backspaceCount += n
                today.immediateBackspaceCount += Int(Double(n) * 0.6)   // 假设 60% 是即时回删
            }
        }
        // 把总量按一条真实形态的时段曲线铺到 24 小时。
        let shape = [0.12, 0.06, 0.03, 0.02, 0.01, 0.02, 0.08, 0.2, 0.4, 0.72, 0.9, 0.96,
                     0.6, 0.5, 0.85, 1.0, 0.8, 0.5, 0.36, 0.45, 0.68, 0.82, 0.52, 0.28]
        let shapeSum = shape.reduce(0, +)
        today.hourCounts = shape.map { Double(today.total) * $0 / shapeSum }
        today.activeSeconds = 4 * 3600 + 12 * 60

        // 过去 25 天历史，让趋势 / 日历 / 昨日对比都有真实数据。
        history = (1...25).map { i in
            let date = cal.date(byAdding: .day, value: -i, to: Date())!
            var d = DayRecord(dateKey: StatsStore.dateKey(for: date))
            d.total = 5200 + (i * 911) % 9000
            d.hourCounts = shape.map { Double(d.total) * $0 / shapeSum }
            return d
        }

        // 均匀间隔 0.1765s 的连续字符敲击 → 净 WPM ≈ 68（与间隔成反比，与数量无关）。
        let now = Date().timeIntervalSince1970
        charTimestamps = (0..<200).map { now - Double($0) * 0.1765 }
        sessionKeys = 1204
        _ = nowHour
        lock.unlock()

        rebuildSnapshot(force: true)
    }
#endif

    // MARK: - 工具

    static func prettyLabel(_ label: String) -> String {
        switch label {
        case "␣": return "␣ 空格"
        case "⌫": return "⌫ 删除"
        case "⏎": return "⏎ 回车"
        default: return label
        }
    }

    private static let dateKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
    private static let dateKeyLock = NSLock()

    /// 日期 → "yyyy-MM-dd"。复用同一个 DateFormatter（创建开销大），跨线程访问加锁。
    static func dateKey(for date: Date) -> String {
        dateKeyLock.lock(); defer { dateKeyLock.unlock() }
        return dateKeyFormatter.string(from: date)
    }

    private static func date(fromKey key: String) -> Date? {
        dateKeyLock.lock(); defer { dateKeyLock.unlock() }
        return dateKeyFormatter.date(from: key)
    }

    private static func makeStoreURL() -> URL {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("MeowType", isDirectory: true)
        try? fm.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("stats.json")
    }

    private func removeLegacyRecentSequenceFile() {
        let legacyURL = storeURL.deletingLastPathComponent().appendingPathComponent("recent_keys.json")
        try? FileManager.default.removeItem(at: legacyURL)
    }
}
