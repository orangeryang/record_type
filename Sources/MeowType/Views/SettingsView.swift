import SwiftUI
import AppKit

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var monitor: KeyboardMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("设置").font(Theme.display(22)).foregroundStyle(Theme.textStrong)

            if monitor.status == .needsPermission {
                permissionCard
            }

            recordingCard
            privacyNote
            switchesCard
            animationCard
        }
        // 表单较窄，在内容区里水平居中，避免右侧大片空白。
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity, alignment: .top)
    }

    // MARK: 权限引导（未授权时显示）

    private var permissionCard: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("需要「输入监控」权限").font(Theme.body(15, .heavy)).foregroundStyle(Theme.privacyTitle)
                Text("授予后请退出并重新打开喵记，才能在本机统计键盘节奏")
                    .font(Theme.body(12.5)).foregroundStyle(Theme.privacyText)
            }
            Spacer()
            Button {
                monitor.requestPermission()
                monitor.openPrivacySettings()
            } label: {
                Text("去授权").font(Theme.body(13, .heavy)).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 9)
                    .background(Capsule().fill(Theme.gold))
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Theme.privacyBg).overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.privacyBorder, lineWidth: 1.5)))
    }

    // MARK: 记录开关

    private var recordingCard: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(settings.recording ? "记录已开启" : "记录已暂停")
                    .font(Theme.body(15, .heavy)).foregroundStyle(Theme.textStrong)
                Text(settings.recording ? "正在静默记录键盘活动" : "点击右侧开关恢复记录")
                    .font(Theme.body(12.5)).foregroundStyle(Theme.textMuted)
            }
            Spacer()
            JellyToggle(isOn: $settings.recording)
                .onChange(of: settings.recording) { _ in monitor.applyRecordingState() }
        }
        .padding(.horizontal, 20).padding(.vertical, 18)
        .frame(maxWidth: .infinity)
        .cardStyle(radius: 18)
    }

    // MARK: 隐私说明

    private var privacyNote: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("🔒 关于隐私").font(Theme.body(14, .heavy)).foregroundStyle(Theme.privacyTitle)
            Text("记录「按了什么键 + 时间」确实约等于记录内容。所以喵记始终采用仅统计模式：只累加每个键的频次与时间分布，敲完即丢弃实际字符顺序，永不还原成可读文本，也永远只存在本机。")
                .font(Theme.body(12.5))
                .foregroundStyle(Theme.privacyText)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20).padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Theme.privacyBg).overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.privacyBorder, lineWidth: 1.5)))
    }

    // MARK: 开关组

    private var switchesCard: some View {
        VStack(spacing: 0) {
            lockedSettingRow("仅统计模式", "已锁定：只保存频次与时间分布，不保存按键序列", divider: true)
            settingRow("自动排除密码框", "检测到密码输入时暂停记录",
                       $settings.excludePassword, divider: true)
            settingRow("开机时自动启动", "登录后自动运行并驻留状态栏",
                       $settings.launchAtLogin, divider: true)
                .onChange(of: settings.launchAtLogin) { on in
                    LoginItem.apply(on)
                }
            settingRow("在 Dock 中隐藏", "只在状态栏驻留，不显示 Dock 图标（仍可从状态栏小猫打开主面板）",
                       $settings.hideDock, divider: false)
                .onChange(of: settings.hideDock) { hide in
                    NSApp.setActivationPolicy(hide ? .accessory : .regular)
                    NSApp.activate(ignoringOtherApps: true)
                }
        }
        .padding(.horizontal, 20)
        .cardStyle(radius: 18)
    }

    private func settingRow(_ title: String, _ desc: String, _ binding: Binding<Bool>, divider: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.body(15, .heavy)).foregroundStyle(Theme.textStrong)
                    Text(desc).font(Theme.body(12.5)).foregroundStyle(Theme.textMuted)
                }
                Spacer()
                JellyToggle(isOn: binding)
            }
            .padding(.vertical, 14)
            if divider { Divider().overlay(Color(hex: 0xF3ECEF)) }
        }
    }

    private func lockedSettingRow(_ title: String, _ desc: String, divider: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.body(15, .heavy)).foregroundStyle(Theme.textStrong)
                    Text(desc).font(Theme.body(12.5)).foregroundStyle(Theme.textMuted)
                }
                Spacer()
                Text("已开启")
                    .font(Theme.body(12, .heavy))
                    .foregroundStyle(Theme.mint)
            }
            .padding(.vertical, 14)
            if divider { Divider().overlay(Color(hex: 0xF3ECEF)) }
        }
    }

    // MARK: 状态栏动画

    private var animationCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("状态栏图标动画").font(Theme.body(15, .heavy)).foregroundStyle(Theme.textStrong)
                Text("高频输入时，让小猫用喜欢的方式动起来").font(Theme.body(12.5)).foregroundStyle(Theme.textMuted)
            }

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    styleTile(.heat, "🔥 发热", Theme.pinkSoft, Color(hex: 0xFFE7EE))
                    styleTile(.bounce, "🐰 弹跳", Theme.purple, Color(hex: 0xEEE8FB))
                    styleTile(.wave, "〰️ 波形", Theme.mint, Color(hex: 0xDFF4EC))
                }
                HStack(spacing: 10) {
                    styleTile(.run, "🏃 奔跑", Color(hex: 0x7FB3F5), Color(hex: 0xE6F0FF))
                    styleTile(.typing, "⌨️ 打字", Theme.orange, Color(hex: 0xFFF1DD))
                    styleTile(.tail, "🌀 甩尾", Theme.purpleSoft, Color(hex: 0xF3E9FF))
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("动画强度 · 越高越欢快").font(Theme.body(12, .bold)).foregroundStyle(Theme.textMuted)
                Slider(value: $settings.intensity, in: 0...1).tint(Theme.pink)
            }
            .padding(.top, 4)

            Divider().overlay(Color(hex: 0xF3ECEF)).padding(.vertical, 2)

            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("融入菜单栏 · 单色图标").font(Theme.body(14, .heavy)).foregroundStyle(Theme.textStrong)
                    Text("用系统模板风格（自动适配黑/白），和其他菜单栏图标统一")
                        .font(Theme.body(12)).foregroundStyle(Theme.textMuted)
                }
                Spacer()
                JellyToggle(isOn: $settings.iconMono)
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(radius: 18)
    }

    private func styleTile(_ style: MenubarStyle, _ label: String, _ ring: Color, _ bg: Color) -> some View {
        let selected = settings.menubarStyle == style
        return Text(label)
            .font(Theme.body(13, .heavy)).foregroundStyle(Theme.textMid)
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(selected ? bg : Color(hex: 0xF8F0F4))
                    .overlay(RoundedRectangle(cornerRadius: 13)
                        .stroke(selected ? ring : .clear, lineWidth: 2))
            )
            .contentShape(Rectangle())
            .onTapGesture { settings.menubarStyle = style }
    }
}
