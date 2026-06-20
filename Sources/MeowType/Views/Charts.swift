import SwiftUI

/// 把数值序列映射成坐标点，并用 Catmull-Rom 生成平滑曲线 —— 与设计稿 smooth()/area() 等价。
enum ChartMath {
    static func points(_ values: [Double], width: CGFloat, height: CGFloat, maxOverride: Double? = nil) -> [CGPoint] {
        let maxV = max(maxOverride ?? (values.max() ?? 1), 0.0001)
        let n = max(values.count - 1, 1)
        return values.enumerated().map { i, v in
            CGPoint(x: CGFloat(i) / CGFloat(n) * width,
                    y: height - 6 - CGFloat(v / maxV) * (height - 14))
        }
    }

    static func smooth(_ pts: [CGPoint]) -> Path {
        var path = Path()
        guard let first = pts.first else { return path }
        path.move(to: first)
        for i in 0..<(pts.count - 1) {
            let p0 = pts[i - 1 >= 0 ? i - 1 : i]
            let p1 = pts[i]
            let p2 = pts[i + 1]
            let p3 = pts[i + 2 < pts.count ? i + 2 : i + 1]
            // 把控制点的 y 钳制在本段两端点之间：贝塞尔曲线落在控制点凸包内，
            // 因此曲线 y 不会超出 [p1.y, p2.y]，杜绝从 0 猛升/骤降处的过冲（跌破基线）。
            let loY = min(p1.y, p2.y), hiY = max(p1.y, p2.y)
            let c1y = min(max(p1.y + (p2.y - p0.y) / 6, loY), hiY)
            let c2y = min(max(p2.y - (p3.y - p1.y) / 6, loY), hiY)
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: c1y)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: c2y)
            path.addCurve(to: p2, control1: c1, control2: c2)
        }
        return path
    }
}

/// 平滑面积折线图：渐变填充 + 主曲线，可叠加一条虚线对比曲线与高峰圆点。
struct AreaLineChart: View {
    var values: [Double]
    var compare: [Double]? = nil          // 对比曲线（如昨日），虚线绘制
    var lineColor: Color
    var fillColor: Color
    var showPeak: Bool = false
    var lineWidth: CGFloat = 3

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let maxV = max(values.max() ?? 1, compare?.max() ?? 0, 0.0001)
            let pts = ChartMath.points(values, width: w, height: h, maxOverride: maxV)
            let line = ChartMath.smooth(pts)

            ZStack {
                // 填充
                line.appendingClose(width: w, height: h)
                    .fill(LinearGradient(colors: [fillColor.opacity(0.34), fillColor.opacity(0.02)],
                                         startPoint: .top, endPoint: .bottom))

                // 对比曲线（虚线）
                if let compare {
                    let cpts = ChartMath.points(compare, width: w, height: h, maxOverride: maxV)
                    ChartMath.smooth(cpts)
                        .stroke(Theme.purpleFaint,
                                style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5]))
                }

                // 主曲线
                line.stroke(lineColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))

                // 高峰标记
                if showPeak, let peakIdx = values.indices.max(by: { values[$0] < values[$1] }) {
                    let p = pts[peakIdx]
                    Circle()
                        .fill(Color.white)
                        .frame(width: 14, height: 14)
                        .overlay(Circle().stroke(lineColor, lineWidth: 3.5))
                        .position(p)
                }
            }
        }
    }
}

private extension Path {
    /// 在折线末端补上到底边的闭合路径，形成填充区域。
    func appendingClose(width: CGFloat, height: CGFloat) -> Path {
        var p = self
        p.addLine(to: CGPoint(x: width, y: height))
        p.addLine(to: CGPoint(x: 0, y: height))
        p.closeSubpath()
        return p
    }
}
