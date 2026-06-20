import SwiftUI

struct TrendsView: View {
    @EnvironmentObject var store: StatsStore
    private var snap: StatsSnapshot { store.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("趋势回顾").font(Theme.display(22)).foregroundStyle(Theme.textStrong)

            HStack(alignment: .top, spacing: 14) {
                weeklyCard.frame(maxWidth: .infinity)
                calendarCard.frame(width: 300)
            }

            HStack(spacing: 14) {
                miniCard("本周总计", String(format: "%.1fk", weekTotal), Theme.pink)
                miniCard("连续记录", "\(snap.streakDays) 天 🔥", Theme.gold)
                miniCard("最高产的一天", snap.bestDay, Theme.mint)
            }
        }
    }

    private var weekly: [DayValue] {
        snap.weekly
    }
    private var weekTotal: Double { weekly.reduce(0) { $0 + $1.value } }

    private var weeklyCard: some View {
        let maxVal = max(weekly.map { $0.value }.max() ?? 1, 0.001)
        return VStack(alignment: .leading, spacing: 18) {
            Text("本周每日敲击").font(Theme.body(13, .bold)).foregroundStyle(Theme.textMuted)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Array(weekly.enumerated()), id: \.offset) { _, d in
                    VStack(spacing: 8) {
                        Text(String(format: "%.1f", d.value))
                            .font(Theme.body(12, .bold)).foregroundStyle(Theme.textMuted)
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.heat(0.35 + 0.55 * d.value / maxVal))
                            .frame(maxWidth: 34)
                            .frame(height: max(6, CGFloat(d.value / maxVal) * 150))
                        Text(d.label).font(Theme.body(12, .bold)).foregroundStyle(Theme.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 200, alignment: .bottom)
        }
        .padding(22)
        .cardStyle()
    }

    private var calendarCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("近 5 周日历热度").font(Theme.body(13, .bold)).foregroundStyle(Theme.textMuted)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 7), spacing: 7) {
                ForEach(Array(snap.calendar.enumerated()), id: \.offset) { _, v in
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Theme.heat(v))
                        .aspectRatio(1, contentMode: .fit)
                }
            }
            HStack(spacing: 8) {
                Text("低").font(Theme.body(11, .bold)).foregroundStyle(Theme.textMuted)
                HStack(spacing: 4) {
                    ForEach([0xE9F6F0, 0xC8EFD8, 0xFFD0A0, 0xFFA9BC, 0xFF6F91], id: \.self) { c in
                        RoundedRectangle(cornerRadius: 3).fill(Color(hex: UInt32(c))).frame(width: 12, height: 12)
                    }
                }
                Text("高").font(Theme.body(11, .bold)).foregroundStyle(Theme.textMuted)
            }
        }
        .padding(22)
        .frame(maxHeight: .infinity, alignment: .top)
        .cardStyle()
    }

    private func miniCard(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(Theme.body(12, .bold)).foregroundStyle(Theme.textMuted)
            Text(value).font(Theme.display(26)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .cardStyle(radius: 18)
    }
}
