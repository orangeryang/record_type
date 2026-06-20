import SwiftUI

struct CurveView: View {
    @EnvironmentObject var store: StatsStore
    private var snap: StatsSnapshot { store.snapshot }

    @State private var range = "今日"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("高频时段曲线")
                    .font(Theme.display(22)).foregroundStyle(Theme.textStrong)
                Spacer()
                rangePicker
            }

            VStack(alignment: .leading, spacing: 6) {
                AreaLineChart(values: activeHours, compare: range == "今日" ? compareHours : nil,
                              lineColor: Theme.purple, fillColor: Theme.purple, showPeak: true)
                    .frame(height: 260)

                HStack {
                    ForEach(["0:00", "04", "08", "12", "16", "20", "24:00"], id: \.self) { t in
                        Text(t)
                        if t != "24:00" { Spacer() }
                    }
                }
                .font(Theme.body(11, .bold))
                .foregroundStyle(Theme.textFaint)
                .padding(.horizontal, 2)

                if range == "今日" {
                    HStack(spacing: 18) {
                        legendItem("今日", Theme.purple)
                        legendItem("昨日", Theme.purpleFaint)
                    }
                    .padding(.top, 8)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .cardStyle()

            HStack(spacing: 14) {
                miniCard("手速高峰", String(format: "%02d:00", peakHour), peakNote, Theme.pink)
                miniCard("最安静时段", String(format: "%02d:00", quietHour), "猫咪也要睡觉", Theme.mint)
                miniCard("夜间占比", "\(nightPercent)%", "22 点后的敲击", Theme.purple)
            }
        }
    }

    // 当前时间范围对应的真实数据。
    private var activeHours: [Double] {
        switch range {
        case "本周": return snap.weekHours
        case "本月": return snap.monthHours
        default:    return snap.hours
        }
    }

    private var compareHours: [Double] { snap.yesterdayHours }

    // 高峰 / 安静 / 夜间占比随所选范围实时重算。
    private var peakHour: Int {
        activeHours.indices.max(by: { activeHours[$0] < activeHours[$1] }) ?? 15
    }
    private var quietHour: Int {
        let nonZero = activeHours.indices.filter { activeHours[$0] > 0 }
        return (nonZero.min(by: { activeHours[$0] < activeHours[$1] })) ?? 4
    }
    private var nightPercent: Int {
        let total = activeHours.reduce(0, +)
        guard total > 0 else { return 0 }
        let night = (22...23).reduce(0.0) { $0 + activeHours[$1] } + (0...5).reduce(0.0) { $0 + activeHours[$1] }
        return Int((night / total * 100).rounded())
    }
    private var peakNote: String {
        switch peakHour {
        case 5..<11: return "上午最高产"
        case 11..<14: return "午间小高峰"
        case 14..<18: return "下午最忙碌"
        case 18..<23: return "夜里手速快"
        default: return "深夜还在敲"
        }
    }

    private var rangePicker: some View {
        HStack(spacing: 4) {
            ForEach(["今日", "本周", "本月"], id: \.self) { r in
                Text(r)
                    .font(Theme.body(12.5, range == r ? .heavy : .bold))
                    .foregroundStyle(range == r ? Theme.purple : Theme.textMuted)
                    .padding(.horizontal, 16).padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(range == r ? Color.white : .clear)
                            .shadow(color: range == r ? Theme.cardShadow : .clear, radius: 4, y: 2)
                    )
                    .contentShape(Rectangle())
                    .onTapGesture { range = r }
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: 0xF3E9EE)))
    }

    private func legendItem(_ label: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 18, height: 3)
            Text(label).font(Theme.body(12, .bold)).foregroundStyle(Theme.textMuted)
        }
    }

    private func miniCard(_ title: String, _ value: String, _ note: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(Theme.body(12, .bold)).foregroundStyle(Theme.textMuted)
            Text(value).font(Theme.display(26)).foregroundStyle(color)
            Text(note).font(Theme.body(11.5)).foregroundStyle(Theme.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .cardStyle(radius: 18)
    }
}
