import AppKit
import SwiftUI
import Combine

/// 状态栏控制器：用 NSStatusItem 显示一只会动的小猫，点击弹出 SwiftUI 下拉小窗。
/// 只负责动画节奏、点击与弹窗；逐帧的图标绘制委托给 `CatIconRenderer`。
final class StatusBarController {

    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private let settings: AppSettings

    private let store: StatsStore
    private var timer: Timer?
    private var phase: Double = 0
    private var displayedIntensity: Double = 0   // 平滑后的实时强度，避免动画忽快忽慢
    private var cancellables = Set<AnyCancellable>()

    init(settings: AppSettings, store: StatsStore, monitor: KeyboardMonitor, router: Router) {
        self.settings = settings
        self.store = store
        statusItem = NSStatusBar.system.statusItem(withLength: 30)

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(togglePopover)
            button.imageScaling = .scaleNone
        }

        popover.behavior = .transient
        popover.contentSize = NSSize(width: 300, height: 360)
        popover.contentViewController = NSHostingController(
            rootView: MenuBarView()
                .environmentObject(settings)
                .environmentObject(store)
                .environmentObject(monitor)
                .environmentObject(router)
        )

        // 设置变化（风格 / 强度 / 记录开关）时即时反映到图标。
        settings.objectWillChange
            .sink { [weak self] in DispatchQueue.main.async { self?.renderIcon() } }
            .store(in: &cancellables)

        startTimer()
        renderIcon()
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            guard let self else { return }

            // 真实输入强度驱动动画：不打字 → 趋于 0（静止）；敲得越快越接近 1。
            let target = self.settings.recording
                ? self.store.liveIntensity(sensitivity: self.settings.intensity)
                : 0
            // 平滑过渡：上升很快（跟手），回落稍缓但不拖泥带水（停手约 0.5s 内归于平静）。
            let rate = target > self.displayedIntensity ? 0.45 : 0.12
            self.displayedIntensity += (target - self.displayedIntensity) * rate

            if self.displayedIntensity > 0.02 {
                let period = 1.1 - 0.85 * self.displayedIntensity   // 强度越高周期越短、动画越快
                self.phase += (1.0 / 30) / period
                if self.phase > 1 { self.phase -= 1 }
            }
            self.renderIcon()
        }
    }

    /// 自检用：状态栏按钮是否已生成图标。
    var debugIconRendered: Bool { statusItem.button?.image != nil }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func renderIcon() {
        statusItem.button?.image = CatIconRenderer.makeImage(
            style: settings.menubarStyle,
            phase: phase,
            intensity: displayedIntensity,
            mono: settings.iconMono
        )
    }
}
