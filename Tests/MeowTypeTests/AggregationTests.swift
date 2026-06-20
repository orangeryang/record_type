import XCTest
@testable import MeowType

/// 聚合管线纯函数的单元测试：验证派生指标由输入真实计算得出，锁定其行为。
final class AggregationTests: XCTestCase {

    // MARK: - 净 WPM（只按连续打字的时间作分母）

    func testActiveWPMOnSteadyTyping() {
        // 均匀 0.1765s 间隔的连续敲击 → 净 WPM ≈ 68（与间隔成反比、与数量无关）。
        let now: TimeInterval = 10_000
        let stamps = (0..<200).map { now - Double($0) * 0.1765 }
        XCTAssertEqual(StatsStore.activeWPM(stamps, now: now), 68)
    }

    func testActiveWPMTooFewSamples() {
        // 样本不足 3 个时不估算。
        let now: TimeInterval = 10_000
        XCTAssertEqual(StatsStore.activeWPM([now, now - 0.2], now: now), 0)
    }

    func testActiveWPMIgnoresStalePauses() {
        // 落在统计窗口（14s）外的远段字符被裁掉，只按近段连续打字算。
        let now: TimeInterval = 10_000
        var stamps: [TimeInterval] = []
        for i in 0..<5 { stamps.append(now - Double(i) * 0.2) }        // 近段：连续快打
        for i in 0..<5 { stamps.append(now - 40 - Double(i) * 0.2) }   // 远段：窗口外
        XCTAssertGreaterThan(StatsStore.activeWPM(stamps, now: now), 0)
    }

    // MARK: - 连续记录天数

    func testStreakCountsConsecutiveDays() {
        let today = day("2026-06-20", total: 100)
        let history = [day("2026-06-17", total: 0),
                       day("2026-06-18", total: 50),
                       day("2026-06-19", total: 80)]
        // 今天 + 末尾两天有数据，再往前断开 → 3。
        XCTAssertEqual(StatsStore.streak(today: today, history: history), 3)
    }

    func testStreakKeepsHistoryRunWhenTodayEmpty() {
        // 今天还没敲键，但昨天及之前连续有记录：保留既有连续天数、不归零（设计如此，
        // 避免每天开机时连续记录先掉到 0）。
        let today = day("2026-06-20", total: 0)
        let history = [day("2026-06-18", total: 50), day("2026-06-19", total: 80)]
        XCTAssertEqual(StatsStore.streak(today: today, history: history), 2)
    }

    func testStreakBreaksOnMissingCalendarDay() {
        let today = day("2026-06-20", total: 100)
        let history = [day("2026-06-18", total: 50)]
        XCTAssertEqual(StatsStore.streak(today: today, history: history), 1)
    }

    // MARK: - 左右手占比与最辛苦手指

    func testHandBreakdown() {
        let counts = ["A": 30, "J": 10]   // A=左小指，J=右食指
        let r = StatsStore.handBreakdown(counts)
        XCTAssertEqual(r.left, 75)
        XCTAssertEqual(r.right, 25)
        XCTAssertEqual(r.finger, "左小指")
    }

    func testHandBreakdownExcludesThumbFromHands() {
        // 空格归拇指，不计入左右手占比，但可成为最辛苦手指。
        let counts = ["A": 10, "J": 10, "␣": 100]
        let r = StatsStore.handBreakdown(counts)
        XCTAssertEqual(r.left, 50)
        XCTAssertEqual(r.right, 50)
        XCTAssertEqual(r.finger, "拇指")
    }

    // MARK: - 分类占比

    func testCategoryBreakdownSharesSumToOne() {
        let counts = [KeyCategory.letter.rawValue: 50, KeyCategory.number.rawValue: 50]
        let shares = StatsStore.categoryBreakdown(counts, total: 100)
        let letter = shares.first { $0.category == .letter }
        XCTAssertEqual(letter?.share ?? 0, 0.5, accuracy: 0.0001)
        XCTAssertEqual(shares.reduce(0) { $0 + $1.share }, 1.0, accuracy: 0.0001)
    }

    // MARK: - 趋势分解

    func testWeeklyBreakdownHasSevenDays() {
        let today = day("2026-06-20", total: 7000)
        XCTAssertEqual(StatsStore.weeklyBreakdown(today: today, history: []).count, 7)
    }

    func testWeeklyBreakdownUsesRecordDateKey() {
        let today = day("2026-01-07", total: 7000)
        let labels = StatsStore.weeklyBreakdown(today: today, history: []).map(\.label)
        XCTAssertEqual(labels, ["一", "二", "三", "四", "五", "六", "日"])
    }

    func testCalendarBreakdownHas35Cells() {
        let today = day("2026-06-20", total: 7000)
        XCTAssertEqual(StatsStore.calendarBreakdown(today: today, history: []).count, 35)
    }

    func testSumHoursAccumulatesAcrossDays() {
        var a = day("2026-06-19", total: 0); a.hourCounts[3] = 10
        var b = day("2026-06-20", total: 0); b.hourCounts[3] = 5
        XCTAssertEqual(StatsStore.sumHours([a, b])[3], 15)
    }

    func testDaysWithDataIgnoresEmptyDays() {
        let today = day("2026-06-20", total: 100)
        let history = [day("2026-06-18", total: 0), day("2026-06-19", total: 50)]
        XCTAssertEqual(StatsStore.daysWithData(today: today, history: history), 2)
    }

    // MARK: - 工具

    private func day(_ key: String, total: Int) -> DayRecord {
        var d = DayRecord(dateKey: key)
        d.total = total
        return d
    }
}
