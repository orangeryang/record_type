import SwiftUI

/// 还没有真实键盘数据时的空状态：不编造任何数字，只引导用户开启记录。
struct EmptyStateView: View {
    @EnvironmentObject var monitor: KeyboardMonitor
    @EnvironmentObject var router: Router

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 40)

            CatFace(size: 76).bobbing()
                .frame(width: 116, height: 104)

            Text("还没有键盘数据")
                .font(Theme.display(22))
                .foregroundStyle(Theme.textStrong)

            Text(message)
                .font(Theme.body(14))
                .foregroundStyle(Theme.textMuted)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .frame(maxWidth: 360)

            if monitor.status == .needsPermission {
                Button {
                    monitor.requestPermission()
                    monitor.openPrivacySettings()
                } label: {
                    Text("去授权「输入监控」")
                        .font(Theme.body(14, .heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 22).padding(.vertical, 11)
                        .background(Capsule().fill(Theme.pink))
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    router.section = .settings
                } label: {
                    Text("前往设置")
                        .font(Theme.body(14, .heavy)).foregroundStyle(Theme.pink)
                        .padding(.horizontal, 22).padding(.vertical, 11)
                        .background(Capsule().fill(Theme.navDashBg))
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var message: String {
        switch monitor.status {
        case .needsPermission:
            return "授予「输入监控」权限后，喵记会在这里展示你真实的键盘统计。授权后请退出并重新打开喵记。"
        case .paused:
            return "记录已暂停。在设置里重新开启记录，敲几下键盘，数据就会出现在这里。"
        default:
            return "开始敲键盘后，这里会实时显示你的真实统计。"
        }
    }
}
