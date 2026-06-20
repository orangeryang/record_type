import Foundation
import SwiftUI

/// 状态栏图标动画风格。
enum MenubarStyle: String, CaseIterable, Codable {
    case heat    // 🔥 发热变色
    case bounce  // 🐾 弹跳
    case wave    // 〰️ 波形
    case run     // 🏃 奔跑
    case typing  // ⌨️ 打字
    case tail    // 🌀 甩尾

    var emoji: String {
        switch self {
        case .heat: return "🔥"; case .bounce: return "🐾"; case .wave: return "〰️"
        case .run: return "🏃"; case .typing: return "⌨️"; case .tail: return "🌀"
        }
    }
    var title: String {
        switch self {
        case .heat: return "发热"; case .bounce: return "弹跳"; case .wave: return "波形"
        case .run: return "奔跑"; case .typing: return "打字"; case .tail: return "甩尾"
        }
    }
}

/// 用户设置，持久化到 UserDefaults，全应用共享。
final class AppSettings: ObservableObject {

    @AppStorage("recording") var recording: Bool = true
    @AppStorage("excludePassword") var excludePassword: Bool = true
    @AppStorage("launchAtLogin") var launchAtLogin: Bool = false
    /// 在 Dock 中隐藏：app 变为 .accessory，只驻留状态栏、不显示 Dock 图标。
    @AppStorage("hideDock") var hideDock: Bool = false
    @AppStorage("menubarStyle") private var menubarStyleRaw: String = MenubarStyle.heat.rawValue

    /// 状态栏图标用单色模板风格（融入菜单栏，系统自动适配黑/白），否则用马卡龙彩色。
    @AppStorage("iconMono") var iconMono: Bool = false

    /// 状态栏动画强度（0–1），越高动画越快。
    @AppStorage("intensity") var intensity: Double = 0.7

    var menubarStyle: MenubarStyle {
        get { MenubarStyle(rawValue: menubarStyleRaw) ?? .heat }
        set { menubarStyleRaw = newValue.rawValue }
    }

    var privacyTag: String { "仅统计 · 本机" }
}
