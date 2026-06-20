import Foundation
import ServiceManagement

/// 「开机时自动启动」的真实实现：用 ServiceManagement 注册 / 注销登录项。
enum LoginItem {

    /// 当前是否已注册为登录项。
    static var isEnabled: Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }

    /// 应用设置；返回是否成功（失败通常是因为未正式签名 / 不在标准位置）。
    @discardableResult
    static func apply(_ enabled: Bool) -> Bool {
        guard #available(macOS 13.0, *) else { return false }
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            return true
        } catch {
            NSLog("LoginItem 设置失败：\(error.localizedDescription)")
            return false
        }
    }
}
