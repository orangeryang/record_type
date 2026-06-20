import SwiftUI

/// 主窗口侧边栏的六个分区。
enum AppSection: String, CaseIterable, Identifiable {
    case dashboard, heatmap, curve, freq, trends, settings
    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "总览"
        case .heatmap:   return "键盘热力图"
        case .curve:     return "高频时段"
        case .freq:      return "频次排行"
        case .trends:    return "趋势回顾"
        case .settings:  return "设置"
        }
    }

    var tint: Color {
        switch self {
        case .dashboard: return Theme.pinkSoft
        case .heatmap:   return Theme.orange
        case .curve:     return Theme.purple
        case .freq:      return Theme.mint
        case .trends:    return Theme.gold
        case .settings:  return Theme.textMuted
        }
    }

    var activeBg: Color {
        switch self {
        case .dashboard: return Theme.navDashBg
        case .heatmap:   return Theme.navHeatBg
        case .curve:     return Theme.navCurveBg
        case .freq:      return Theme.navFreqBg
        case .trends:    return Theme.navTrendsBg
        case .settings:  return Theme.navSettingsBg
        }
    }
}

/// 全应用共享的当前选中分区。
final class Router: ObservableObject {
    @Published var section: AppSection = .dashboard
}
