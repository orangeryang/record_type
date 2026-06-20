import SwiftUI

struct FreqView: View {
    @EnvironmentObject var store: StatsStore
    private var snap: StatsSnapshot { store.snapshot }

    private static let catColors: [KeyCategory: Color] = [
        .letter: Color(hex: 0xFF9FB5), .spaceReturn: Color(hex: 0xFFC79A),
        .modifier: Color(hex: 0xB9A5F0), .punct: Color(hex: 0x7ED9C3), .number: Color(hex: 0xFFE08A)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("按键频次排行").font(Theme.display(22)).foregroundStyle(Theme.textStrong)

            HStack(alignment: .top, spacing: 14) {
                rankingCard.frame(maxWidth: .infinity)
                donutCard.frame(width: 300)
            }
        }
    }

    private var topKeys: [KeyCount] {
        snap.topKeys
    }

    private var rankingCard: some View {
        let maxVal = Double(topKeys.first?.count ?? 1)
        return VStack(spacing: 12) {
            ForEach(Array(topKeys.enumerated()), id: \.offset) { i, item in
                HStack(spacing: 12) {
                    Text(item.label)
                        .font(Theme.body(13, .heavy))
                        .foregroundStyle(Theme.textMid)
                        .frame(width: 30, height: 30)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Color(hex: 0xF3E9EE)))

                    GeometryReader { geo in
                        Capsule().fill(Color(hex: 0xF5EDF1))
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(Theme.heat(1 - Double(i) * 0.1))
                                    .frame(width: geo.size.width * CGFloat(Double(item.count) / maxVal))
                            }
                    }
                    .frame(height: 18)

                    Text(item.count.formatted(.number.grouping(.automatic)))
                        .font(Theme.body(14, .bold))
                        .foregroundStyle(Theme.textMid)
                        .frame(width: 56, alignment: .trailing)
                }
            }
        }
        .padding(22)
        .cardStyle()
    }

    private var shares: [CategoryShare] {
        let s = snap.categoryShare
        return s.filter { $0.share > 0 }
    }

    private var donutCard: some View {
        let top = shares.max(by: { $0.share < $1.share })
        return VStack(alignment: .leading, spacing: 0) {
            Text("按键分类").font(Theme.body(13, .bold)).foregroundStyle(Theme.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)

            ZStack {
                Circle()
                    .fill(AngularGradient(gradient: Gradient(stops: conicStops()),
                                          center: .center, angle: .degrees(-90)))
                Circle().fill(Theme.card).padding(34)
                VStack(spacing: 0) {
                    Text("\(Int((top?.share ?? 0) * 100))%")
                        .font(Theme.display(26)).foregroundStyle(Theme.textStrong)
                    Text(top?.name ?? "字母").font(Theme.body(11, .bold)).foregroundStyle(Theme.textMuted)
                }
            }
            .frame(width: 170, height: 170)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity)

            VStack(spacing: 7) {
                ForEach(Array(shares.enumerated()), id: \.offset) { _, s in
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Self.catColors[s.category] ?? Theme.pink)
                            .frame(width: 10, height: 10)
                        Text(s.name).font(Theme.body(12, .bold)).foregroundStyle(Theme.textMid)
                        Spacer()
                        Text("\(Int((s.share * 100).rounded()))%")
                            .font(Theme.body(12, .bold)).foregroundStyle(Theme.textMuted)
                    }
                }
            }
        }
        .padding(22)
        .cardStyle()
    }

    private func conicStops() -> [Gradient.Stop] {
        var stops: [Gradient.Stop] = []
        var acc = 0.0
        let total = max(shares.reduce(0) { $0 + $1.share }, 0.0001)
        for s in shares {
            let color = Self.catColors[s.category] ?? Theme.pink
            let start = acc / total
            acc += s.share
            let end = acc / total
            stops.append(.init(color: color, location: start))
            stops.append(.init(color: color, location: end))
        }
        return stops
    }
}
