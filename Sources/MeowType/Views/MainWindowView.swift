import SwiftUI

struct MainWindowView: View {
    @EnvironmentObject var router: Router
    @EnvironmentObject var store: StatsStore

    var body: some View {
        HStack(spacing: 0) {
            Sidebar()
            ScrollView {
                content
                    .padding(.horizontal, 36)
                    .padding(.top, 34).padding(.bottom, 26)
                    // 限制内容最大宽度，超宽窗口时整体居中、两侧对称留白，
                    // 而不是左对齐、右侧出现一大片空白。
                    .frame(maxWidth: 1160, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .top)
            }
            .background(Theme.windowBg)
        }
        .frame(minWidth: 900, minHeight: 640)
    }

    @ViewBuilder
    private var content: some View {
        // 设置页始终可用；分析页在没有真实数据时显示空状态，绝不编造数字。
        if router.section == .settings {
            SettingsView()
        } else if !store.snapshot.hasRealData {
            EmptyStateView()
                .frame(minHeight: 560)
        } else {
            switch router.section {
            case .dashboard: DashboardView()
            case .heatmap:   HeatmapView()
            case .curve:     CurveView()
            case .freq:      FreqView()
            case .trends:    TrendsView()
            case .settings:  EmptyView()
            }
        }
    }
}
