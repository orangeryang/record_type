import SwiftUI

/// 三角形（用于猫耳）。
private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}

/// 可爱猫脸吉祥物，按 `size`（头宽）等比缩放，颜色可定制。
/// 用纯 SwiftUI 形状重绘设计稿中的猫，眼睛会自动眨。
struct CatFace: View {
    var size: CGFloat
    var head: Color = Theme.pinkPale
    var ear: Color = Theme.pinkPaler
    var eye: Color = Theme.textStrong
    var cheek: Color = Theme.pinkBright
    var nose: Color = Theme.pink
    var showCheeks: Bool = true
    var showNose: Bool = true
    var showWhiskers: Bool = true
    var blink: Bool = true

    @State private var eyeScale: CGFloat = 1

    private var headH: CGFloat { size * 0.84 }
    private var earSize: CGFloat { size * 0.34 }
    private var eyeW: CGFloat { size * 0.115 }
    private var eyeH: CGFloat { size * 0.16 }

    var body: some View {
        ZStack {
            // 耳朵
            Triangle()
                .fill(ear)
                .frame(width: earSize, height: earSize * 1.05)
                .rotationEffect(.degrees(-22))
                .offset(x: -size * 0.27, y: -headH * 0.42)
            Triangle()
                .fill(ear)
                .frame(width: earSize, height: earSize * 1.05)
                .rotationEffect(.degrees(22))
                .offset(x: size * 0.27, y: -headH * 0.42)

            // 头
            Ellipse()
                .fill(head)
                .frame(width: size, height: headH)
                .overlay(
                    Ellipse()
                        .fill(
                            LinearGradient(colors: [Color.white.opacity(0.45), .clear, Color.black.opacity(0.05)],
                                           startPoint: .top, endPoint: .bottom)
                        )
                        .frame(width: size, height: headH)
                )

            // 胡须
            if showWhiskers {
                whiskers
            }

            // 脸部细节
            HStack(spacing: size * 0.34) {
                eyeShape
                eyeShape
            }
            .offset(y: headH * 0.02)

            if showCheeks {
                HStack(spacing: size * 0.4) {
                    Ellipse().fill(cheek).opacity(0.7)
                        .frame(width: size * 0.16, height: size * 0.1)
                    Ellipse().fill(cheek).opacity(0.7)
                        .frame(width: size * 0.16, height: size * 0.1)
                }
                .offset(y: headH * 0.14)
            }

            if showNose {
                Ellipse().fill(nose)
                    .frame(width: size * 0.09, height: size * 0.07)
                    .offset(y: headH * 0.1)
            }
        }
        .frame(width: size * 1.5, height: headH * 1.6)
        .onAppear(perform: startBlink)
    }

    private var eyeShape: some View {
        Capsule()
            .fill(eye)
            .frame(width: eyeW, height: eyeH)
            .scaleEffect(x: 1, y: eyeScale, anchor: .center)
    }

    private var whiskers: some View {
        let len = size * 0.24
        let h = max(size * 0.022, 1)
        return ZStack {
            ForEach(0..<2, id: \.self) { i in
                Capsule().fill(Theme.pinkBright.opacity(0.65))
                    .frame(width: len, height: h)
                    .rotationEffect(.degrees(i == 0 ? 8 : -6))
                    .offset(x: -size * 0.52, y: headH * (i == 0 ? 0.06 : 0.16))
                Capsule().fill(Theme.pinkBright.opacity(0.65))
                    .frame(width: len, height: h)
                    .rotationEffect(.degrees(i == 0 ? -8 : 6))
                    .offset(x: size * 0.52, y: headH * (i == 0 ? 0.06 : 0.16))
            }
        }
    }

    private func startBlink() {
        guard blink else { return }
        Timer.scheduledTimer(withTimeInterval: 4.2, repeats: true) { _ in
            withAnimation(.easeInOut(duration: 0.08)) { eyeScale = 0.1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.easeInOut(duration: 0.1)) { eyeScale = 1 }
            }
        }
    }
}

/// 轻微上下摆动 + 摇头，对应设计稿的 bob 动画。
struct Bobbing: ViewModifier {
    var period: Double = 3.4
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(on ? 1.5 : -1.5))
            .offset(y: on ? -4 : 0)
            .onAppear {
                withAnimation(.easeInOut(duration: period / 2).repeatForever(autoreverses: true)) {
                    on = true
                }
            }
    }
}

extension View {
    func bobbing(period: Double = 3.4) -> some View { modifier(Bobbing(period: period)) }
}
