import SwiftUI
import AppKit

extension Notification.Name {
    static let meowOpenMain = Notification.Name("meow.openMain")
}

/// 应用入口。外壳完全由 AppKit 托管（NSWindow + NSStatusItem），
/// SwiftUI 只负责渲染内容 —— 这样可避开 MenuBarExtra 在命令行构建下的渲染问题，
/// 并用 NSStatusItem + Timer 实现真正的状态栏动画。
@main
struct MeowTypeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        // 不自动开窗的占位场景；真正的窗口由 AppDelegate 管理。
        Settings { EmptyView() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {

    let settings = AppSettings()
    lazy var store = StatsStore()
    lazy var monitor = KeyboardMonitor(store: store, settings: settings)
    let router = Router()

    private var mainWindow: NSWindow?
    private var statusController: StatusBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 权限诊断模式：打印系统对当前二进制的真实授权状态后退出。
        if CommandLine.arguments.contains("--checkperm") {
            print(KeyboardMonitor.diagnostics(includeExecutablePath: true))
            exit(0)
        }

        // 自检模式：离屏渲染各视图为 PNG 后退出，不进入 GUI（仅 DEBUG 构建）。
        #if DEBUG
        if let i = CommandLine.arguments.firstIndex(of: "--selftest"),
           i + 1 < CommandLine.arguments.count {
            SelfTest.run(settings: settings, store: store, monitor: monitor,
                         router: router, to: CommandLine.arguments[i + 1])
            exit(0)
        }
        #endif

        // 每次启动记录权限状态；不输出本机可执行路径。
        NSLog("MeowType 权限状态:\n\(KeyboardMonitor.diagnostics())")

        // 按设置决定是否在 Dock 显示图标（.accessory = 隐藏、只驻留状态栏）。
        NSApp.setActivationPolicy(settings.hideDock ? .accessory : .regular)

        statusController = StatusBarController(settings: settings, store: store,
                                               monitor: monitor, router: router)

        NotificationCenter.default.addObserver(self, selector: #selector(showMainWindow),
                                               name: .meowOpenMain, object: nil)

        LoginItem.apply(settings.launchAtLogin)   // 启动时同步登录项与用户设置

        showMainWindow()
        monitor.start()
        NSApp.activate(ignoringOtherApps: true)
    }

    /// 显示主窗口；首次调用时按需创建，关闭后复用同一实例。
    @objc func showMainWindow() {
        if mainWindow == nil {
            let root = MainWindowView()
                .environmentObject(settings)
                .environmentObject(store)
                .environmentObject(monitor)
                .environmentObject(router)

            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1040, height: 680),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered, defer: false
            )
            window.title = "喵记 MeowType"
            // 透明标题栏 + 内容延伸到顶部：去掉割裂的黑色标题条，粉色铺满到顶、交通灯浮在内容上。
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.styleMask.insert(.fullSizeContentView)
            window.backgroundColor = NSColor(Theme.sidebarBg)
            window.isReleasedWhenClosed = false
            window.contentMinSize = NSSize(width: 900, height: 640)
            window.contentView = NSHostingView(rootView: root)
            window.center()
            window.delegate = self
            mainWindow = window
        }
        mainWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// 重新激活应用时，若此前未授权则再尝试启动监听（授权后切回即可生效，多数情况免重启）。
    func applicationDidBecomeActive(_ notification: Notification) {
        if monitor.status == .needsPermission && monitor.hasPermission {
            monitor.start()
        }
    }

    /// 关闭主窗口时仅隐藏、保留实例，应用继续驻留状态栏。
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.flush()
    }
}
