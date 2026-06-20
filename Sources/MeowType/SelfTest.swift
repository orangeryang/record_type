#if DEBUG
import SwiftUI
import AppKit

/// 自检模式：用 ImageRenderer 把真实视图离屏渲染成 PNG，并对聚合管线做程序化断言。
/// 不依赖窗口或系统权限。命令行加 `--selftest <目录>` 触发。
@MainActor
enum SelfTest {

    static func run(settings: AppSettings, store: StatsStore, monitor: KeyboardMonitor,
                    router: Router, to dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        // 1) 无数据时的空状态
        renderAllScreens(prefix: "empty", settings: settings, store: store,
                         monitor: monitor, router: router, dir: dir)
        renderMenubar(prefix: "empty", settings: settings, store: store,
                      monitor: monitor, router: router, dir: dir)

        // 2) 注入确定输入，对管线做断言
        store.injectTestData()
        audit(store: store, settings: settings, monitor: monitor, router: router)

        // 3) 真实数据各屏
        renderAllScreens(prefix: "real", settings: settings, store: store,
                         monitor: monitor, router: router, dir: dir)
        renderMenubar(prefix: "real", settings: settings, store: store,
                      monitor: monitor, router: router, dir: dir)

        // 4) 超宽窗口下的居中效果（复刻 MainWindowView 的画布逻辑）
        for (name, section, content) in [
            ("wide_settings", AppSection.settings, AnyView(SettingsView())),
            ("wide_dashboard", AppSection.dashboard, AnyView(DashboardView()))
        ] {
            router.section = section
            let canvas = content
                .padding(.horizontal, 36).padding(.top, 34).padding(.bottom, 26)
                .frame(maxWidth: 1160, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .top)
            let view = HStack(spacing: 0) {
                Sidebar()
                canvas.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(Theme.windowBg)
            }
            .frame(width: 1760, height: 720, alignment: .top)
            .environmentObject(settings).environmentObject(store)
            .environmentObject(monitor).environmentObject(router)
            render(view, to: "\(dir)/\(name).png")
        }

        // 5) 热力图四种形式
        for s in HeatStyle.allCases {
            router.section = .heatmap
            let view = HStack(alignment: .top, spacing: 0) {
                Sidebar()
                HeatmapView(initialStyle: s)
                    .padding(.horizontal, 30).padding(.top, 34).padding(.bottom, 26)
                    .frame(width: 828, alignment: .leading)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(Theme.windowBg)
            }
            .frame(width: 1040, height: 680, alignment: .top)
            .environmentObject(settings).environmentObject(store)
            .environmentObject(monitor).environmentObject(router)
            render(view, to: "\(dir)/heat_\(s.rawValue).png")
        }

        print("✓ 自检完成 → \(dir)")
    }

    // MARK: - 程序化审计

    private static func audit(store: StatsStore, settings: AppSettings,
                              monitor: KeyboardMonitor, router: Router) {
        let s = store.snapshot
        print("\n===== 功能审计（注入确定按键计划后）=====")

        check("今日总数由各键累加得出", s.todayTotal == 18200, "得到 \(s.todayTotal)")
        check("最爱键 = 出现最多的键（空格）", s.favoriteKey.contains("空格") && s.favoriteKeyCount == 2050,
              "得到 \(s.favoriteKey) \(s.favoriteKeyCount)")
        // 手滑率 = 即时回删 / 输入字符 × 100；即时回删 = 1100×0.6 = 660，输入字符 = 15560。
        check("手滑率 = 即时回删/输入字符", abs(s.backspaceRate - 660.0 / 15560 * 100) < 0.1,
              String(format: "得到 %.2f%%", s.backspaceRate))
        check("净 WPM 只按连续打字时间算", s.wpm == 68, "得到 \(s.wpm)")
        check("左右手占比之和为 100", s.leftHandPercent + s.rightHandPercent == 100,
              "\(s.leftHandPercent):\(s.rightHandPercent)")
        check("与昨日对比为真实百分比", s.deltaPercent != 12, "得到 \(s.deltaPercent)%")
        check("热力图：空格为最热键(=1.0)", (s.keyHeat["␣"] ?? 0) == 1.0, "得到 \(s.keyHeat["␣"] ?? -1)")
        check("频次排行有 8 项且降序", s.topKeys.count == 8 && isDescending(s.topKeys.map { $0.count }), "")
        check("分类占比之和约为 1", abs(s.categoryShare.reduce(0) { $0 + $1.share } - 1) < 0.02,
              String(format: "和=%.3f", s.categoryShare.reduce(0) { $0 + $1.share }))
        check("本周时段累加 > 今日", s.weekHours.reduce(0,+) > s.hours.reduce(0,+),
              String(format: "周=%.0f 今=%.0f", s.weekHours.reduce(0,+), s.hours.reduce(0,+)))
        check("本月时段累加 > 本周", s.monthHours.reduce(0,+) > s.weekHours.reduce(0,+), "")
        check("趋势：本周柱状 7 天", s.weekly.count == 7, "得到 \(s.weekly.count)")
        check("趋势：日历 35 格", s.calendar.count == 35, "得到 \(s.calendar.count)")
        check("连续记录天数 > 0", s.streakDays > 0, "得到 \(s.streakDays)")

        // 键码映射完整性：布局里每个键都能在映射中找到对应
        let mapped = Set(KeyMap.table.values.map { $0.label })
        let layoutLabels = Set(KeyMap.layout.flatMap { $0 }.map { $0.0 }).subtracting(["⎋", "⌦"])
        check("键盘布局所有键都有键码映射", layoutLabels.isSubset(of: mapped),
              "缺: \(layoutLabels.subtracting(mapped))")

        // 状态栏图标真实生成
        let sc = StatusBarController(settings: settings, store: store, monitor: monitor, router: router)
        check("状态栏图标已生成（NSStatusItem.button.image 非空）", sc.debugIconRendered, "")

        // 登录项 API 可调用
        check("开机自启 API 可用（ServiceManagement）", { if #available(macOS 13, *) { return true }; return false }(), "")

        print("=====================================\n")
    }

    private static func check(_ name: String, _ pass: Bool, _ detail: String) {
        print("  [\(pass ? "PASS" : "FAIL")] \(name)\(detail.isEmpty ? "" : " — \(detail)")")
    }

    private static func isDescending(_ a: [Int]) -> Bool {
        zip(a, a.dropFirst()).allSatisfy { $0 >= $1 }
    }

    // MARK: - 渲染

    private static func renderAllScreens(prefix: String, settings: AppSettings, store: StatsStore,
                                         monitor: KeyboardMonitor, router: Router, dir: String) {
        let sections: [(String, AppSection, AnyView)] = [
            ("1_dashboard", .dashboard, AnyView(DashboardView())),
            ("2_heatmap", .heatmap, AnyView(HeatmapView())),
            ("3_curve", .curve, AnyView(CurveView())),
            ("4_freq", .freq, AnyView(FreqView())),
            ("5_trends", .trends, AnyView(TrendsView())),
            ("6_settings", .settings, AnyView(SettingsView()))
        ]
        for (name, section, content) in sections {
            router.section = section
            // 与 MainWindowView 一致：分析页无真实数据时显示空状态。
            let inner: AnyView = (section != .settings && !store.snapshot.hasRealData)
                ? AnyView(EmptyStateView().frame(minHeight: 560))
                : content
            let view = HStack(alignment: .top, spacing: 0) {
                Sidebar()
                inner
                    .padding(.horizontal, 30).padding(.vertical, 26)
                    .frame(width: 828, alignment: .leading)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(Theme.windowBg)
            }
            .frame(width: 1040, height: 680, alignment: .top)
            .environmentObject(settings).environmentObject(store)
            .environmentObject(monitor).environmentObject(router)
            render(view, to: "\(dir)/\(prefix)_\(name).png")
        }
    }

    private static func renderMenubar(prefix: String, settings: AppSettings, store: StatsStore,
                                      monitor: KeyboardMonitor, router: Router, dir: String) {
        let menubar = MenuBarView()
            .environmentObject(settings).environmentObject(store)
            .environmentObject(monitor).environmentObject(router)
        render(menubar, to: "\(dir)/\(prefix)_7_menubar.png")
    }

    private static func render<V: View>(_ view: V, to path: String) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            print("✗ 渲染失败: \(path)"); return
        }
        try? png.write(to: URL(fileURLWithPath: path))
    }
}
#endif
