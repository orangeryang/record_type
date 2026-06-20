import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var store: StatsStore

    private var snap: StatsSnapshot { store.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            header
            statGrid
        }
    }

    // MARK: 问候

    private var header: some View {
        HStack(spacing: 16) {
            CatFace(size: 62).bobbing()
                .frame(width: 92, height: 84)
            VStack(alignment: .leading, spacing: 5) {
                Text("\(greeting)，今天也敲得很起劲喵～")
                    .font(Theme.display(24))
                    .foregroundStyle(Theme.textStrong)
                Text(dateLine)
                    .font(Theme.body(13.5))
                    .foregroundStyle(Theme.textMuted)
            }
        }
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case ..<11: return "早上好呀"
        case ..<13: return "中午好呀"
        case ..<18: return "下午好呀"
        default:    return "晚上好呀"
        }
    }

    private var dateLine: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy 年 M 月 d 日"
        return "\(f.string(from: Date())) · 已陪你记录 \(snap.recordedDays) 天"
    }

    // MARK: 统计卡片网格

    private var statGrid: some View {
        HStack(alignment: .top, spacing: 14) {
            bigCard
                .frame(maxWidth: .infinity)
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    speedCard
                    activeCard
                }
                HStack(spacing: 14) {
                    backspaceCard
                    favoriteCard
                }
            }
            .frame(width: 360)
        }
    }

    private var total: Int { snap.todayTotal }
    private var delta: Int { snap.deltaPercent }

    private var bigCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("今日按键总数")
                .font(Theme.body(13, .bold))
                .foregroundStyle(Theme.textMuted)
            Text(total.formatted(.number.grouping(.automatic)))
                .font(Theme.display(48))
                .foregroundStyle(Theme.pink)
                .padding(.top, 6)
            HStack(spacing: 5) {
                Text("\(delta >= 0 ? "▲" : "▼") \(abs(delta))% \(delta >= 0 ? "比昨天更勤快" : "比昨天放松些")")
            }
            .font(Theme.body(12, .heavy))
            .foregroundStyle(Theme.green)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(Capsule().fill(Color(hex: 0xE6F7EE)))
            .padding(.top, 8)

            Spacer(minLength: 14)

            AreaLineChart(values: snap.hours, lineColor: Theme.pinkSoft, fillColor: Theme.pinkSoft, lineWidth: 2.5)
                .frame(height: 70)
            HStack {
                Text("0 时"); Spacer(); Text("12 时"); Spacer(); Text("现在")
            }
            .font(Theme.body(10.5, .bold))
            .foregroundStyle(Theme.textFaint)
            .padding(.top, 4)
        }
        .padding(22)
        .frame(maxHeight: .infinity, alignment: .top)
        .cardStyle()
    }

    private var speedCard: some View {
        StatCard(title: "实时速度", valueColor: Theme.mint, caption: "手速在线 🐾") {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("\(snap.wpm)")
                Text(" WPM").font(Theme.body(14)).foregroundStyle(Theme.mint.opacity(0.7))
            }
        }
    }

    private var activeCard: some View {
        let mins = snap.activeMinutes
        return StatCard(title: "活跃时长", valueColor: Theme.purple, caption: "今天键盘很忙") {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("\(mins / 60)")
                Text("h ").font(Theme.body(14))
                Text("\(mins % 60)")
                Text("m").font(Theme.body(14))
            }
        }
    }

    private var backspaceCard: some View {
        let rate = snap.backspaceRate
        return StatCard(title: "手滑率 · 即时回删", valueColor: Theme.orange, caption: "每百字打错就删的次数") {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(String(format: "%.1f", rate))
                Text("%").font(Theme.body(14))
            }
        }
    }

    private var favoriteCard: some View {
        let label = snap.favoriteKey
        let count = snap.favoriteKeyCount
        return StatCard(title: "最爱按键", valueColor: Theme.gold,
                        caption: "敲了 \(count.formatted()) 次", valueSize: 26) {
            Text(label)
        }
    }
}
