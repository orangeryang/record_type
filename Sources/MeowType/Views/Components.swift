import SwiftUI

/// 通用统计小卡片：标题（弱化）+ 大数值 + 副文案。
struct StatCard<Value: View>: View {
    var title: String
    var valueColor: Color
    var caption: String? = nil
    var valueSize: CGFloat = 30
    @ViewBuilder var value: () -> Value

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Theme.body(12.5, .bold))
                .foregroundStyle(Theme.textMuted)
            value()
                .font(Theme.display(valueSize))
                .foregroundStyle(valueColor)
            if let caption {
                Text(caption)
                    .font(Theme.body(11.5))
                    .foregroundStyle(Theme.textMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .cardStyle()
    }
}

/// 视图标题行：大标题 + 可选副标题。
struct SectionTitle: View {
    var title: String
    var subtitle: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .font(Theme.display(22))
                .foregroundStyle(Theme.textStrong)
            if let subtitle {
                Text(subtitle)
                    .font(Theme.body(13))
                    .foregroundStyle(Theme.textMuted)
            }
        }
    }
}

/// 胶囊开关，复刻设计稿的 toggle 观感。
struct JellyToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(isOn ? Theme.mintLight : Color(hex: 0xE8DEE4))
            Circle()
                .fill(.white)
                .shadow(color: .black.opacity(0.18), radius: 2.5, x: 0, y: 2)
                .padding(3)
        }
        .frame(width: 50, height: 28)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isOn)
        .contentShape(Capsule())
        .onTapGesture { isOn.toggle() }
    }
}
