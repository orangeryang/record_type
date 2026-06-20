import Foundation
import Combine
import CoreGraphics
import IOKit.hid
import Carbon.HIToolbox
import AppKit
import ApplicationServices

/// 监听权限与运行状态。
enum MonitorStatus {
    case needsPermission   // 未授予「输入监控」权限
    case running           // 正在记录
    case paused            // 用户暂停
    case failed            // 事件钩子创建失败
}

/// 全局键盘监听器：用 CGEventTap 以「只读」方式统计每一次敲击。
///
/// 隐私保证：回调里只把虚拟键码交给 StatsStore 做频次/时间聚合，
/// 既不修改也不转发事件；当系统处于安全输入（密码框）时直接跳过。
final class KeyboardMonitor: ObservableObject {

    @Published private(set) var status: MonitorStatus = .needsPermission

    private let store: StatsStore
    private let settings: AppSettings

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var thread: Thread?
    private var threadRunLoop: CFRunLoop?

    private var previousFlags: CGEventFlags = []

    init(store: StatsStore, settings: AppSettings) {
        self.store = store
        self.settings = settings
    }

    // MARK: - 权限

    /// 是否已获得输入监控权限（不弹窗）。
    var hasPermission: Bool {
        IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    }

    /// 请求输入监控权限（首次会弹出系统授权框）。
    func requestPermission() {
        _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
    }

    /// 权限诊断：返回系统对「当前二进制」的真实授权状态。
    /// 正常启动日志不包含本机可执行路径；仅 `--checkperm` 显式诊断时输出路径。
    static func diagnostics(includeExecutablePath: Bool = false) -> String {
        let access = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)
        let inputMon: String
        switch access {
        case kIOHIDAccessTypeGranted: inputMon = "granted ✓"
        case kIOHIDAccessTypeDenied:  inputMon = "denied ✗"
        default:                       inputMon = "unknown（从未授权过此版本）"
        }
        let ax = AXIsProcessTrusted() ? "trusted ✓" : "not trusted ✗"
        var lines = [
            "输入监控 (Input Monitoring): \(inputMon)",
            "辅助功能 (Accessibility):     \(ax)"
        ]
        if includeExecutablePath {
            let exec = Bundle.main.executablePath ?? CommandLine.arguments.first ?? "?"
            lines.append("可执行路径: \(exec)")
        }
        return lines.joined(separator: "\n")
    }

    /// 打开「系统设置 → 隐私与安全性 → 输入监控」。
    func openPrivacySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!
        NSWorkspace.shared.open(url)
    }

    // MARK: - 生命周期

    func start() {
        guard hasPermission else {
            requestPermission()
            DispatchQueue.main.async { self.status = .needsPermission }
            return
        }
        guard eventTap == nil else {
            applyRecordingState()
            return
        }

        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
        let refcon = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, refcon in
                if let refcon {
                    let monitor = Unmanaged<KeyboardMonitor>.fromOpaque(refcon).takeUnretainedValue()
                    monitor.handle(type: type, event: event)
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: refcon
        ) else {
            DispatchQueue.main.async { self.status = .failed }
            return
        }

        eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source

        // 在专用线程的 run loop 上接收事件，避免阻塞主线程。
        let t = Thread { [weak self] in
            guard let self else { return }
            let rl = CFRunLoopGetCurrent()
            self.threadRunLoop = rl
            CFRunLoopAddSource(rl, source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            CFRunLoopRun()
        }
        t.name = "MeowType.KeyboardMonitor"
        t.start()
        thread = t

        applyRecordingState()
    }

    /// 根据用户的「记录开关」启用 / 暂停事件钩子。
    func applyRecordingState() {
        guard let tap = eventTap else { return }
        let on = settings.recording
        CGEvent.tapEnable(tap: tap, enable: on)
        DispatchQueue.main.async { self.status = on ? .running : .paused }
    }

    // MARK: - 事件处理（运行在监听线程上）

    private func handle(type: CGEventType, event: CGEvent) {
        // 系统级钩子被超时禁用时会收到此类型，需重新启用。
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: settings.recording) }
            return
        }
        guard settings.recording else { return }

        // 安全输入（密码框）时跳过，履行「自动排除密码框」。
        if settings.excludePassword && IsSecureEventInputEnabled() {
            return
        }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))

        switch type {
        case .keyDown:
            store.record(keyCode: keyCode)

        case .flagsChanged:
            // 仅在修饰键「按下」的上升沿计数，避免松开时重复统计。
            let flags = event.flags
            if isModifierPressEdge(keyCode: keyCode, flags: flags) {
                store.record(keyCode: keyCode)
            }
            previousFlags = flags

        default:
            break
        }
    }

    private func isModifierPressEdge(keyCode: UInt16, flags: CGEventFlags) -> Bool {
        let maskFor: CGEventFlags
        switch keyCode {
        case 56, 60: maskFor = .maskShift
        case 59, 62: maskFor = .maskControl
        case 58, 61: maskFor = .maskAlternate
        case 54, 55: maskFor = .maskCommand
        case 57:     maskFor = .maskAlphaShift
        case 63:     maskFor = .maskSecondaryFn
        default:     return false
        }
        let nowOn = flags.contains(maskFor)
        let wasOn = previousFlags.contains(maskFor)
        return nowOn && !wasOn
    }
}
