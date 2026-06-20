import SwiftUI
import AppKit

/// 状态栏图标点开后的下拉小窗：实时数据 + 暂停 / 打开主面板。
struct MenuBarView: View {
    @EnvironmentObject var store: StatsStore
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var monitor: KeyboardMonitor
    @EnvironmentObject var router: Router

    private var snap: StatsSnapshot { store.snapshot }

    var body: some View {
        VStack(spacing: 14) {
            header
            if snap.hasRealData {
                AreaLineChart(values: snap.hours, lineColor: Theme.pinkSoft, fillColor: Theme.pinkSoft, lineWidth: 2)
                    .frame(height: 42)
                statsRow
            } else {
                Text(emptyHint)
                    .font(Theme.body(12.5)).foregroundStyle(Theme.textMuted)
                    .multilineTextAlignment(.center).lineSpacing(3)
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
            }
            buttonsRow
            footer
        }
        .padding(18)
        .frame(width: 300)
        .background(Theme.card)
    }

    private var emptyHint: String {
        monitor.status == .needsPermission
            ? "还没有数据。开启「输入监控」权限后，这里会显示你真实的键盘统计。"
            : "还没有数据。开始敲键盘后这里会实时更新。"
    }

    private var header: some View {
        HStack(spacing: 12) {
            CatFace(size: 46).bobbing(period: 2.4).frame(width: 68, height: 62)
            VStack(alignment: .leading, spacing: 0) {
                Text("今天已记录").font(Theme.body(12, .bold)).foregroundStyle(Theme.textMuted)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(snap.hasRealData ? snap.todayTotal.formatted(.number.grouping(.automatic)) : "—")
                        .font(Theme.display(26)).foregroundStyle(Theme.pink)
                    Text("次").font(Theme.body(13, .bold)).foregroundStyle(Theme.textFaint)
                }
            }
            Spacer()
        }
    }

    private var statsRow: some View {
        HStack(spacing: 8) {
            pill("\(snap.wpm)", "WPM", Theme.mint, Color(hex: 0xF0FAF5))
            pill("\(snap.sessionKeys.formatted())", "本次会话", Theme.purple, Color(hex: 0xF3EFFC))
            pill("\(snap.activeMinutes / 60)h", "活跃", Theme.gold, Color(hex: 0xFFF3DD))
        }
    }

    private func pill(_ value: String, _ label: String, _ color: Color, _ bg: Color) -> some View {
        VStack(spacing: 2) {
            Text(value).font(Theme.display(18)).foregroundStyle(color)
            Text(label).font(Theme.body(10.5, .bold)).foregroundStyle(Theme.textMuted)
        }
        .frame(maxWidth: .infinity).padding(10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(bg))
    }

    private var buttonsRow: some View {
        HStack(spacing: 8) {
            Button(action: togglePause) {
                Text(settings.recording ? "⏸ 暂停记录" : "▶ 继续记录")
                    .font(Theme.body(13, .heavy)).foregroundStyle(Color(hex: 0xC0607F))
                    .frame(maxWidth: .infinity).padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xFCEDF3)))
            }
            .buttonStyle(.plain)

            Button(action: openMain) {
                Text("打开主面板")
                    .font(Theme.body(13, .heavy)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.mint)
                        .shadow(color: Theme.mint.opacity(0.35), radius: 6, y: 4))
            }
            .buttonStyle(.plain)
        }
    }

    private var footer: some View {
        HStack {
            Text("喵记 MeowType · v1.0")
                .font(Theme.body(10.5, .bold)).foregroundStyle(Theme.textFaint)
            Spacer()
            Button {
                store.flush()
                NSApp.terminate(nil)
            } label: {
                Text("退出").font(Theme.body(11, .bold)).foregroundStyle(Theme.textMuted)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 2)
    }

    private func togglePause() {
        settings.recording.toggle()
        monitor.applyRecordingState()
    }

    private func openMain() {
        router.section = .dashboard
        NotificationCenter.default.post(name: .meowOpenMain, object: nil)
    }
}
