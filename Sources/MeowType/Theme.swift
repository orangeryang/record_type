import SwiftUI

/// 马卡龙 / 果冻风格的全局配色与排版令牌。
/// 取值直接对应设计稿中的十六进制色值，保证视觉一致。
enum Theme {

    // MARK: - 背景

    static let appBg = Color(hex: 0xECE5F2)
    static let appBgWarm = Color(hex: 0xF6E1EC)   // 左上角粉色光晕
    static let appBgCool = Color(hex: 0xE2ECFB)   // 右下角蓝色光晕

    static let card = Color.white
    static let sidebarBg = Color(hex: 0xFCEDF3)
    static let windowBg = Color(hex: 0xFFF7FA)

    // MARK: - 文字

    static let textStrong = Color(hex: 0x4A3F47)
    static let textBody = Color(hex: 0x5A4750)
    static let textMid = Color(hex: 0x6B5560)
    static let textMuted = Color(hex: 0x9B8A93)
    static let textFaint = Color(hex: 0xC2A9B6)
    static let textLabel = Color(hex: 0xA293A8)

    // MARK: - 主题色（每个分析维度一个）

    static let pink = Color(hex: 0xFF7A9C)
    static let pinkSoft = Color(hex: 0xFF8BA7)
    static let pinkHot = Color(hex: 0xFF6F91)
    static let pinkBright = Color(hex: 0xFF9FB8)
    static let pinkPale = Color(hex: 0xFFD3E0)
    static let pinkPaler = Color(hex: 0xFFB6CB)

    static let mint = Color(hex: 0x5FCBA8)
    static let mintLight = Color(hex: 0x7AD7A8)

    static let purple = Color(hex: 0xA48FE8)
    static let purpleSoft = Color(hex: 0xB9A5F0)
    static let purpleFaint = Color(hex: 0xD9CEF2)

    static let orange = Color(hex: 0xFF9E80)
    static let gold = Color(hex: 0xE8A93C)

    static let green = Color(hex: 0x3FAE78)

    // MARK: - 导航项激活底色（按视图区分）

    static let navDashBg = Color(hex: 0xFFE0EA)
    static let navHeatBg = Color(hex: 0xFFE6D8)
    static let navCurveBg = Color(hex: 0xEBE3FB)
    static let navFreqBg = Color(hex: 0xD7F2E7)
    static let navTrendsBg = Color(hex: 0xFCEFCF)
    static let navSettingsBg = Color(hex: 0xEDE6E9)

    // MARK: - 隐私提示卡

    static let privacyBg = Color(hex: 0xFFF4D9)
    static let privacyBorder = Color(hex: 0xF4D98A)
    static let privacyTitle = Color(hex: 0x9A7B1F)
    static let privacyText = Color(hex: 0x8A7330)

    // MARK: - 卡片阴影

    static let cardShadow = Color(hex: 0x96_6E_82).opacity(0.10)

    // MARK: - 字体（用系统圆体替代设计稿的 Baloo 2 / Nunito，保持可爱观感且无需打包字体）

    static func display(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static func body(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    /// 单一粉色相的明度梯度（浅粉 → 品红）。色相统一、干净，替代杂乱的彩虹渐变。
    /// 低频近乎浅灰粉，高频是饱和的莓粉，与马卡龙主题协调。
    static func heatPink(_ t: Double) -> Color {
        let clamped = max(0, min(1, t))
        let stops: [(Double, (Double, Double, Double))] = [
            (0.00, (244, 238, 241)),   // 浅灰粉（几乎没敲过）
            (0.30, (255, 214, 226)),   // 浅粉
            (0.62, (255, 150, 180)),   // 中粉
            (1.00, (255, 74, 122))     // 饱和莓粉（最热）
        ]
        for i in 0..<(stops.count - 1) {
            let (p0, c0) = stops[i]
            let (p1, c1) = stops[i + 1]
            if clamped <= p1 {
                let f = (clamped - p0) / max(p1 - p0, 0.0001)
                return Color(red: (c0.0 + (c1.0 - c0.0) * f) / 255,
                             green: (c0.1 + (c1.1 - c0.1) * f) / 255,
                             blue: (c0.2 + (c1.2 - c0.2) * f) / 255)
            }
        }
        return Color(red: 1, green: 74.0 / 255, blue: 122.0 / 255)
    }

    /// 设计稿中的「冷 → 热」渐变取色函数（与原型 heat(t) 完全一致）。
    static func heat(_ t: Double) -> Color {
        let clamped = max(0, min(1, t))
        let stops: [(Double, (Double, Double, Double))] = [
            (0.00, (233, 247, 240)),
            (0.25, (200, 239, 216)),
            (0.45, (251, 238, 176)),
            (0.65, (255, 208, 160)),
            (0.82, (255, 169, 188)),
            (1.00, (255, 111, 145))
        ]
        for i in 0..<(stops.count - 1) {
            let (p0, c0) = stops[i]
            let (p1, c1) = stops[i + 1]
            if clamped <= p1 {
                let f = (clamped - p0) / max(p1 - p0, 0.0001)
                let r = c0.0 + (c1.0 - c0.0) * f
                let g = c0.1 + (c1.1 - c0.1) * f
                let b = c0.2 + (c1.2 - c0.2) * f
                return Color(red: r / 255, green: g / 255, blue: b / 255)
            }
        }
        return Color(red: 1, green: 111.0 / 255, blue: 145.0 / 255)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

/// 统一的卡片容器修饰：白底、圆角 20、柔和阴影。
struct CardBackground: ViewModifier {
    var radius: CGFloat = 20
    var fill: Color = Theme.card

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
                    .shadow(color: Theme.cardShadow, radius: 11, x: 0, y: 8)
            )
    }
}

extension View {
    func cardStyle(radius: CGFloat = 20, fill: Color = Theme.card) -> some View {
        modifier(CardBackground(radius: radius, fill: fill))
    }
}
