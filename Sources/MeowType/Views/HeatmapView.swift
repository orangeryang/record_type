import SwiftUI

/// 热力图的四种可视化形式。
enum HeatStyle: String, CaseIterable, Identifiable {
    case keyboard = "键盘"
    case bubble = "气泡"
    case grid = "网格"
    case height = "立体"
    var id: String { rawValue }
}

struct HeatmapView: View {
    @EnvironmentObject var store: StatsStore
    private var snap: StatsSnapshot { store.snapshot }

    @State private var style: HeatStyle
    private let gap: CGFloat = 7

    init(initialStyle: HeatStyle = .keyboard) {
        _style = State(initialValue: initialStyle)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("键盘热力图").font(Theme.display(22)).foregroundStyle(Theme.textStrong)
                Spacer()
                stylePicker
            }

            VStack(spacing: 20) {
                Group {
                    switch style {
                    case .keyboard: keyboardView(height: false)
                    case .height:   keyboardView(height: true)
                    case .bubble:   bubbleView
                    case .grid:     gridView
                    }
                }
                .frame(maxWidth: .infinity)

                legend
            }
            .padding(.vertical, 22).padding(.horizontal, 24)
            .frame(maxWidth: .infinity)
            .cardStyle()

            HStack(spacing: 14) {
                miniCard("本周最热键", snap.hottestKey + " · \(snap.hottestShare)%", Theme.pinkHot)
                miniCard("最辛苦的手指", snap.busiestFinger, Theme.purple)
                miniCard("左右手占比", "\(snap.leftHandPercent)% · \(snap.rightHandPercent)%", Theme.mint)
            }
        }
    }

    // MARK: 形式切换

    private var stylePicker: some View {
        HStack(spacing: 4) {
            ForEach(HeatStyle.allCases) { s in
                Text(s.rawValue)
                    .font(Theme.body(12.5, style == s ? .heavy : .bold))
                    .foregroundStyle(style == s ? Theme.pinkHot : Theme.textMuted)
                    .padding(.horizontal, 13).padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(style == s ? Color.white : .clear)
                            .shadow(color: style == s ? Theme.cardShadow : .clear, radius: 4, y: 2)
                    )
                    .contentShape(Rectangle())
                    .onTapGesture { withAnimation(.easeInOut(duration: 0.18)) { style = s } }
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: 0xF3E9EE)))
    }

    // MARK: A 键盘 / E 立体

    private func keyboardView(height: Bool) -> some View {
        VStack(spacing: gap) {
            ForEach(Array(KeyMap.layout.enumerated()), id: \.offset) { _, row in
                keyboardRow(row, height: height)
            }
        }
        .frame(maxWidth: 640)
        .padding(.bottom, height ? 8 : 0)
    }

    private func keyboardRow(_ row: [(String, Double)], height: Bool) -> some View {
        let totalWeight = row.reduce(0) { $0 + $1.1 }
        return GeometryReader { geo in
            let avail = geo.size.width - gap * CGFloat(row.count - 1)
            HStack(spacing: gap) {
                ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                    keyCap(label: cell.0, width: avail * CGFloat(cell.1 / totalWeight), height: height)
                }
            }
        }
        .frame(height: 42)
    }

    private func keyCap(label: String, width: CGFloat, height raised: Bool) -> some View {
        let t = snap.keyHeat[label] ?? 0
        let depth = raised ? CGFloat(2 + t * 9) : 0   // 越热凸起越高
        return ZStack {
            if raised {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Theme.heatPink(t)).overlay(Color.black.opacity(0.22))
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .frame(width: width, height: 42)
                    .offset(y: depth)
            }
            Text(label)
                .font(Theme.body(12.5, .heavy))
                .foregroundStyle(t >= 0.55 ? .white : Theme.textMid)
                .frame(width: width, height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Theme.heatPink(t))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(LinearGradient(colors: [.white.opacity(0.35), .clear, .black.opacity(0.05)],
                                                     startPoint: .top, endPoint: .bottom))
                        )
                        .shadow(color: Color(hex: 0xFF_5C_86).opacity(raised ? 0 : t * 0.25), radius: 3, x: 0, y: 1)
                )
        }
        .frame(width: width, height: 42 + depth, alignment: .top)
    }

    // MARK: C 气泡

    private var bubbleView: some View {
        let items = snap.keyHeat
            .filter { $0.value > 0.03 }
            .sorted { $0.value > $1.value }
            .prefix(28)
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 6)], spacing: 6) {
            ForEach(Array(items), id: \.key) { item in
                let d = 30 + CGFloat(item.value) * 44
                Circle()
                    .fill(Theme.heatPink(item.value))
                    .frame(width: d, height: d)
                    .overlay(
                        Text(item.key)
                            .font(Theme.body(min(15, 9 + d * 0.12), .heavy))
                            .foregroundStyle(item.value >= 0.55 ? .white : Theme.textMid)
                    )
                    .frame(height: 76)
            }
        }
        .frame(maxWidth: 600)
    }

    // MARK: D 方块网格

    private var gridView: some View {
        let letters = (0..<26).map { String(UnicodeScalar(65 + $0)!) }
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
            ForEach(letters, id: \.self) { l in
                let t = snap.keyHeat[l] ?? 0
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.heatPink(t))
                    .aspectRatio(1, contentMode: .fit)
                    .overlay(
                        Text(l).font(Theme.body(15, .heavy))
                            .foregroundStyle(t >= 0.55 ? .white : Theme.textMid)
                    )
            }
        }
        .frame(maxWidth: 460)
    }

    // MARK: 图例 / 小卡

    private var legend: some View {
        HStack(spacing: 12) {
            Text("少").font(Theme.body(11.5, .bold)).foregroundStyle(Theme.textMuted)
            LinearGradient(
                colors: stride(from: 0.0, through: 1.0, by: 0.1).map { Theme.heatPink($0) },
                startPoint: .leading, endPoint: .trailing
            )
            .frame(width: 220, height: 10)
            .clipShape(Capsule())
            Text("多").font(Theme.body(11.5, .bold)).foregroundStyle(Theme.textMuted)
        }
    }

    private func miniCard(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.body(12, .bold)).foregroundStyle(Theme.textMuted)
            Text(value).font(Theme.display(24)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .cardStyle(radius: 18)
    }
}
