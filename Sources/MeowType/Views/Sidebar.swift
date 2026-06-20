import SwiftUI

struct Sidebar: View {
    @EnvironmentObject var router: Router
    @EnvironmentObject var settings: AppSettings

    private let analysis: [AppSection] = [.dashboard, .heatmap, .curve, .freq, .trends]

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("分析")
                .font(Theme.body(11, .heavy))
                .foregroundStyle(Theme.textFaint)
                .tracking(1.1)
                .padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 8)

            ForEach(analysis) { section in
                navItem(section)
            }

            Spacer()

            navItem(.settings)

            HStack(spacing: 8) {
                PulsingDot()
                Text(settings.privacyTag)
                    .font(Theme.body(11))
                    .foregroundStyle(Theme.textMuted)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 13).fill(Color.white.opacity(0.6)))
            .padding(.top, 8)
        }
        .padding(.horizontal, 14).padding(.top, 40).padding(.bottom, 18)
        .frame(width: 212)
        .background(Theme.sidebarBg)
    }

    private func navItem(_ section: AppSection) -> some View {
        let active = router.section == section
        return HStack(spacing: 11) {
            Image(systemName: icon(section))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(section.tint)
                .frame(width: 18)
            Text(section.title)
                .font(Theme.body(13.5, .bold))
                .foregroundStyle(Theme.textBody)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(active ? section.activeBg : .clear)
                .overlay(RoundedRectangle(cornerRadius: 13)
                    .stroke(active ? section.tint.opacity(0.4) : .clear, lineWidth: 1.6))
        )
        .contentShape(Rectangle())
        .onTapGesture { router.section = section }
    }

    private func icon(_ section: AppSection) -> String {
        switch section {
        case .dashboard: return "square.grid.2x2.fill"
        case .heatmap:   return "keyboard.fill"
        case .curve:     return "waveform.path.ecg"
        case .freq:      return "chart.bar.fill"
        case .trends:    return "chart.line.uptrend.xyaxis"
        case .settings:  return "slider.horizontal.3"
        }
    }
}

/// 呼吸的小绿点，表示「正在记录」。
struct PulsingDot: View {
    var color: Color = Theme.mintLight
    var size: CGFloat = 8
    @State private var on = false

    var body: some View {
        Circle().fill(color)
            .frame(width: size, height: size)
            .scaleEffect(on ? 0.7 : 1)
            .opacity(on ? 0.35 : 1)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { on = true }
            }
    }
}
