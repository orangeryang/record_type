import AppKit
import CoreGraphics

/// 状态栏小猫图标的纯绘制器。给定风格、相位与强度，逐帧用 CoreGraphics 渲染出一帧图标。
/// 与状态栏控制、动画节奏完全解耦：不持有任何状态，便于单独测试与复用。
enum CatIconRenderer {

    /// 生成一帧状态栏图标。
    /// - Parameters:
    ///   - style: 动画风格（发热 / 弹跳 / 波形 / 奔跑 / 打字 / 甩尾）。
    ///   - phase: 动画相位（0–1）。
    ///   - intensity: 实时输入强度（0–1），0 静止、1 满格活跃。
    ///   - mono: 单色模板图（系统按菜单栏明暗自动反色），否则马卡龙彩色。
    static func makeImage(style: MenubarStyle, phase: Double, intensity: Double, mono: Bool) -> NSImage {
        let p = phase
        let amp = CGFloat(intensity)
        let size = NSSize(width: mono ? 22 : 26, height: mono ? 18 : 20)
        let image = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            if mono { drawMono(in: ctx, rect: rect, style: style, p: p, amp: amp) }
            else { draw(in: ctx, rect: rect, style: style, p: p, amp: amp) }
            return true
        }
        // 单色用模板图：系统按浅色/深色菜单栏自动反色，融入其他图标。
        image.isTemplate = mono
        return image
    }

    // MARK: - 单色模板图标（融入菜单栏）

    private static func drawMono(in ctx: CGContext, rect: NSRect, style: MenubarStyle, p: Double, amp: CGFloat) {
        let cx = rect.midX
        let black = CGColor(gray: 0, alpha: 1)

        // 奔跑 / 打字用专门的侧身轮廓，单独绘制。
        switch style {
        case .run:    drawMonoRun(ctx, rect: rect, black: black, p: p, amp: amp); return
        case .typing: drawMonoTyping(ctx, rect: rect, black: black, p: p, amp: amp); return
        default: break
        }

        var cy = rect.midY - 1
        var catCx = cx
        var scale: CGFloat = 1
        switch style {
        case .bounce: cy += max(0, sin(p * .pi)) * 3 * amp          // 跳
        case .heat:   scale = 1 + 0.12 * amp * CGFloat(sin(p * 2 * .pi))  // 呼吸
        case .wave:   cy += 2.5; scale = 0.82                        // 缩小上移，给下方波形留位
        case .tail:   catCx = cx - 1                                 // 给右侧尾巴留位
        case .run, .typing: break                                   // 已在上面处理
        }

        monoCat(ctx, center: CGPoint(x: catCx, y: cy), r: 6.2 * scale, color: black)

        ctx.setFillColor(black)
        switch style {
        case .wave:
            // 一条流动的正弦声波
            let baseY = rect.minY + 4
            let amplitude = 0.6 + 1.8 * amp
            let k = 2.0 * Double.pi * 1.5 / Double(rect.width)
            ctx.setStrokeColor(black); ctx.setLineCap(.round); ctx.setLineJoin(.round); ctx.setLineWidth(1.6)
            ctx.beginPath()
            var first = true
            var x = rect.minX
            while x <= rect.maxX {
                let y = baseY + CGFloat(sin(Double(x - rect.minX) * k + p * 2 * .pi)) * amplitude
                if first { ctx.move(to: CGPoint(x: x, y: y)); first = false }
                else { ctx.addLine(to: CGPoint(x: x, y: y)) }
                x += 0.5
            }
            ctx.strokePath()

        case .tail:
            // 蹲坐身体 + 从身后优雅甩动的卷尾
            ctx.setFillColor(black)
            ctx.fillEllipse(in: CGRect(x: catCx - 3, y: rect.minY + 1, width: 7, height: 5.5))
            let sway = CGFloat(sin(p * 2 * .pi))
            let tipX = rect.maxX - 2 + sway * 2 * amp
            let tipY = cy + sway * 3.2 * amp
            ctx.setStrokeColor(black); ctx.setLineCap(.round); ctx.setLineJoin(.round); ctx.setLineWidth(2)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: catCx + 2.5, y: rect.minY + 2.5))
            ctx.addCurve(to: CGPoint(x: tipX, y: tipY),
                         control1: CGPoint(x: catCx + 6, y: rect.minY + 2 - sway * 1.2 * amp),
                         control2: CGPoint(x: tipX + 1.2, y: tipY - 3.2))
            ctx.strokePath()
            ctx.fillEllipse(in: CGRect(x: tipX - 1, y: tipY - 1, width: 2, height: 2))

        case .heat, .bounce, .run, .typing:
            break
        }
    }

    /// 单色：侧身弹跳奔跑的小猫剪影（圆身 + 头 + 耳 + 前后两腿 + 卷尾 + 镂空眼）。
    private static func drawMonoRun(_ ctx: CGContext, rect: NSRect, black: CGColor, p: Double, amp: CGFloat) {
        let gallop = CGFloat(sin(p * 2 * .pi))
        let bob = max(0, gallop) * 1.6 * amp
        let bcx = rect.midX - 0.5, bcy = rect.midY - 1 + bob

        // 速度线
        ctx.setStrokeColor(black); ctx.setLineCap(.round); ctx.setLineWidth(1)
        for i in 0..<2 {
            let ly = bcy + CGFloat(i) * 3 - 1.5
            let len = 1 + CGFloat((sin((p + Double(i) * 0.3) * 2 * .pi) + 1) / 2) * 3 * amp
            ctx.beginPath()
            ctx.move(to: CGPoint(x: rect.minX + 1, y: ly))
            ctx.addLine(to: CGPoint(x: rect.minX + 1 + len, y: ly))
            ctx.strokePath()
        }
        // 前后两腿反相摆动，短而带弧
        ctx.setLineWidth(1.4); ctx.setLineCap(.round)
        let swing = gallop * 1.9 * amp
        func leg(_ x: CGFloat, _ s: CGFloat) {
            ctx.beginPath()
            ctx.move(to: CGPoint(x: x, y: bcy - 1.5))
            ctx.addQuadCurve(to: CGPoint(x: x + s, y: rect.minY + 1.5),
                             control: CGPoint(x: x + s * 0.4, y: bcy - 3.2))
            ctx.strokePath()
        }
        leg(bcx - 3, swing); leg(bcx + 2.4, -swing)
        // 尾巴
        let tsw = gallop * 1.6 * amp
        ctx.setLineWidth(1.6)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: bcx - 4.5, y: bcy))
        ctx.addQuadCurve(to: CGPoint(x: rect.minX + 2, y: bcy + 4 + tsw),
                         control: CGPoint(x: bcx - 6.8, y: bcy + 2.5))
        ctx.strokePath()
        // 圆润身体 + 头
        ctx.setFillColor(black)
        ctx.fillEllipse(in: CGRect(x: bcx - 5.5, y: bcy - 2.2, width: 10.5, height: 6.2))
        let hx = bcx + 5, hy = bcy + 1
        ctx.fillEllipse(in: CGRect(x: hx - 2.9, y: hy - 2.9, width: 5.8, height: 5.8))
        // 耳朵
        fillTri(ctx, CGPoint(x: hx - 2.4, y: hy + 1.4), CGPoint(x: hx - 0.6, y: hy + 1.7), CGPoint(x: hx - 2, y: hy + 3.7))
        fillTri(ctx, CGPoint(x: hx + 0.4, y: hy + 1.7), CGPoint(x: hx + 2.2, y: hy + 1.4), CGPoint(x: hx + 1, y: hy + 3.7))
        // 镂空眼睛（小而精神）
        ctx.setBlendMode(.clear)
        ctx.fillEllipse(in: CGRect(x: hx + 0.6, y: hy - 0.1, width: 1.3, height: 1.5))
        ctx.setBlendMode(.normal)
    }

    /// 单色：端坐敲键盘的小猫剪影（猫脸轻点 + 圆角键盘 + 两只圆爪交替敲）。
    private static func drawMonoTyping(_ ctx: CGContext, rect: NSRect, black: CGColor, p: Double, amp: CGFloat) {
        let cx = rect.midX
        let nod = CGFloat(sin(p * 2 * .pi)) * 0.6 * amp
        monoCat(ctx, center: CGPoint(x: cx, y: rect.midY + 2 - nod), r: 4.6, color: black)
        // 圆角键盘（镂空圆键）
        ctx.setFillColor(black)
        ctx.addPath(CGPath(roundedRect: CGRect(x: cx - 6, y: rect.minY + 0.5, width: 12, height: 2.6),
                           cornerWidth: 1.1, cornerHeight: 1.1, transform: nil))
        ctx.fillPath()
        ctx.setBlendMode(.clear)
        var kx = cx - 4.6
        for _ in 0..<4 { ctx.fillEllipse(in: CGRect(x: kx, y: rect.minY + 1.2, width: 1.1, height: 1.1)); kx += 2.5 }
        ctx.setBlendMode(.normal)
        // 短圆小臂 + 圆爪，交替敲击
        let tapL = CGFloat(max(0, sin(p * 2 * .pi))) * 1.6 * amp
        let tapR = CGFloat(max(0, sin((p + 0.5) * 2 * .pi))) * 1.6 * amp
        func arm(_ x: CGFloat, _ lift: CGFloat) {
            let py = rect.minY + 3 + lift
            ctx.setStrokeColor(black); ctx.setLineWidth(1.5); ctx.setLineCap(.round)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: cx + (x - cx) * 0.5, y: rect.midY - 0.3))
            ctx.addQuadCurve(to: CGPoint(x: x, y: py + 1), control: CGPoint(x: x, y: rect.midY - 1))
            ctx.strokePath()
            ctx.setFillColor(black)
            ctx.fillEllipse(in: CGRect(x: x - 1.4, y: py - 0.2, width: 2.8, height: 2.6))
        }
        arm(cx - 3.2, tapL); arm(cx + 3.2, tapR)
    }

    /// 黑色猫剪影 + 镂空眼睛（透明）。配合 isTemplate 由系统上色。
    private static func monoCat(_ ctx: CGContext, center: CGPoint, r: CGFloat, color: CGColor) {
        func tri(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) {
            ctx.beginPath(); ctx.move(to: a); ctx.addLine(to: b); ctx.addLine(to: c)
            ctx.closePath(); ctx.fillPath()
        }
        ctx.setFillColor(color)
        let ey = center.y + r * 0.45
        tri(CGPoint(x: center.x - r * 0.95, y: ey), CGPoint(x: center.x - r * 0.05, y: ey),
            CGPoint(x: center.x - r * 0.5, y: ey + r))
        tri(CGPoint(x: center.x + r * 0.05, y: ey), CGPoint(x: center.x + r * 0.95, y: ey),
            CGPoint(x: center.x + r * 0.5, y: ey + r))
        ctx.fillEllipse(in: CGRect(x: center.x - r, y: center.y - r * 0.9, width: r * 2, height: r * 1.75))
        // 镂空眼睛
        ctx.setBlendMode(.clear)
        let eyeR = r * 0.17
        for dx in [-r * 0.36, r * 0.36] {
            ctx.fillEllipse(in: CGRect(x: center.x + dx - eyeR, y: center.y - eyeR * 0.6,
                                       width: eyeR * 2, height: eyeR * 2.2))
        }
        ctx.setBlendMode(.normal)
    }

    // MARK: - 马卡龙彩色图标

    private static func draw(in ctx: CGContext, rect: NSRect, style: MenubarStyle, p: Double, amp: CGFloat) {
        let w = rect.width, h = rect.height
        let tile = CGRect(x: (w - 20) / 2, y: (h - 18) / 2, width: 20, height: 18)
        let radius: CGFloat = 5

        func rounded(_ r: CGRect) -> CGPath {
            CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
        }

        switch style {
        case .heat:
            // 强度决定升温程度：空闲时停在冷色，敲得越快越红。
            let t = Double(amp) * (sin(p * 2 * .pi) + 1) / 2
            let bg = lerp(0xFFE0A8, 0xFF6F91, t)
            ctx.addPath(rounded(tile)); ctx.setFillColor(bg); ctx.fillPath()
            drawCat(ctx, center: CGPoint(x: tile.midX, y: tile.midY - 1), scale: 0.85,
                    head: rgb(0xFFFFFF), ear: rgb(0xFFFFFF), eye: rgb(0xFF7A9C))

        case .bounce:
            // 马卡龙橘猫：奶橘底 + 橘黄脸 + 深橘条纹 + 粉腮粉鼻。
            ctx.addPath(rounded(tile)); ctx.setFillColor(rgb(0xFFEEDA)); ctx.fillPath()
            let bounce = max(0, sin(p * .pi)) * 4 * amp   // 空闲不跳
            drawCat(ctx, center: CGPoint(x: tile.midX, y: tile.midY - 1 + bounce), scale: 0.82,
                    head: rgb(0xFFBE7A), ear: rgb(0xFFA85C), eye: rgb(0x6E4423),
                    stripe: rgb(0xF59A4B), cheek: rgb(0xFF9FB0), nose: rgb(0xFF7E92))

        case .wave:
            // 一条流动的正弦声波，小猫坐在波上轻轻起伏。
            ctx.addPath(rounded(tile)); ctx.setFillColor(rgb(0xDFF4EC)); ctx.fillPath()
            let baseY = tile.minY + 4
            let amplitude = 0.8 + 2.0 * amp                 // 空闲近乎平直，越快起伏越大
            let k = 2.0 * Double.pi * 1.5 / Double(tile.width)
            func waveY(_ x: CGFloat, _ phase: Double) -> CGFloat {
                baseY + CGFloat(sin(Double(x - tile.minX) * k + phase * 2 * .pi)) * amplitude
            }
            func strokeWave(_ phase: Double, dy: CGFloat, color: CGColor, width: CGFloat) {
                ctx.setStrokeColor(color); ctx.setLineCap(.round); ctx.setLineJoin(.round); ctx.setLineWidth(width)
                ctx.beginPath()
                var first = true
                var x = tile.minX
                while x <= tile.maxX {
                    let y = waveY(x, phase) + dy
                    if first { ctx.move(to: CGPoint(x: x, y: y)); first = false }
                    else { ctx.addLine(to: CGPoint(x: x, y: y)) }
                    x += 0.5
                }
                ctx.strokePath()
            }
            strokeWave(p + 0.45, dy: -1.4, color: rgb(0x9FE0CC, 0.75), width: 1.5)   // 后层淡波
            strokeWave(p, dy: 0, color: rgb(0x4FC2A0), width: 2)                     // 前层主波
            let bob = CGFloat(sin(p * 2 * .pi)) * 1.0 * amp
            drawCat(ctx, center: CGPoint(x: tile.midX, y: tile.midY + 2.2 + bob), scale: 0.6,
                    head: rgb(0x73D2B6), ear: rgb(0x73D2B6), eye: rgb(0x2E8A6E), cheek: rgb(0xB7EBDD))

        case .run:
            // 天蓝小猫圆滚滚地弹跳奔跑：身体起伏、前后腿反相蹬地、尾巴扬起、身后带速度线。
            ctx.addPath(rounded(tile)); ctx.setFillColor(rgb(0xE6F0FF)); ctx.fillPath()
            let gallop = CGFloat(sin(p * 2 * .pi))
            let bob = max(0, gallop) * 2.2 * amp
            let bcx = tile.midX - 0.5, bcy = tile.midY - 1 + bob
            let body = rgb(0x86B7F6), dark = rgb(0x5E97E0)

            // 身后速度线（越快越长）
            ctx.setStrokeColor(rgb(0xAFCDF4, 0.8)); ctx.setLineCap(.round); ctx.setLineWidth(1.1)
            for i in 0..<2 {
                let ly = bcy + CGFloat(i) * 3 - 1.5
                let len = 1.5 + CGFloat((sin((p + Double(i) * 0.3) * 2 * .pi) + 1) / 2) * 3.5 * amp
                ctx.beginPath()
                ctx.move(to: CGPoint(x: tile.minX + 1.5, y: ly))
                ctx.addLine(to: CGPoint(x: tile.minX + 1.5 + len, y: ly))
                ctx.strokePath()
            }
            // 前后两腿反相摆动，短而带弧
            ctx.setStrokeColor(dark); ctx.setLineWidth(1.6); ctx.setLineCap(.round)
            let swing = gallop * 2.1 * amp
            func leg(_ x: CGFloat, _ s: CGFloat) {
                ctx.beginPath()
                ctx.move(to: CGPoint(x: x, y: bcy - 1.5))
                ctx.addQuadCurve(to: CGPoint(x: x + s, y: tile.minY + 2),
                                 control: CGPoint(x: x + s * 0.4, y: bcy - 3.5))
                ctx.strokePath()
            }
            leg(bcx - 3.2, swing); leg(bcx + 2.6, -swing)
            // 扬起的尾巴
            let tsw = gallop * 1.8 * amp
            ctx.setStrokeColor(dark); ctx.setLineWidth(1.8)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: bcx - 5, y: bcy))
            ctx.addQuadCurve(to: CGPoint(x: tile.minX + 2.5, y: bcy + 4.5 + tsw),
                             control: CGPoint(x: bcx - 7.5, y: bcy + 3))
            ctx.strokePath()
            // 圆润身体
            ctx.setFillColor(body)
            ctx.fillEllipse(in: CGRect(x: bcx - 6, y: bcy - 2.5, width: 11.5, height: 7))
            // 头
            let hx = bcx + 5.5, hy = bcy + 1
            ctx.fillEllipse(in: CGRect(x: hx - 3.2, y: hy - 3.2, width: 6.4, height: 6.4))
            // 耳朵
            ctx.setFillColor(dark)
            fillTri(ctx, CGPoint(x: hx - 2.6, y: hy + 1.6), CGPoint(x: hx - 0.6, y: hy + 1.9), CGPoint(x: hx - 2.2, y: hy + 4.2))
            fillTri(ctx, CGPoint(x: hx + 0.4, y: hy + 1.9), CGPoint(x: hx + 2.4, y: hy + 1.6), CGPoint(x: hx + 1.2, y: hy + 4.2))
            // 眼睛（小而精神）
            ctx.setFillColor(rgb(0x35589E))
            ctx.fillEllipse(in: CGRect(x: hx + 0.7, y: hy - 0.1, width: 1.4, height: 1.6))

        case .typing:
            // 奶橘小猫端坐敲键盘：头随节奏轻点，两只圆爪一上一下交替敲。
            ctx.addPath(rounded(tile)); ctx.setFillColor(rgb(0xFFF1DD)); ctx.fillPath()
            let head = rgb(0xFFC98A), ear = rgb(0xFFB266)
            let cx = tile.midX
            let nod = CGFloat(sin(p * 2 * .pi)) * 0.7 * amp
            drawCat(ctx, center: CGPoint(x: cx, y: tile.midY + 2.6 - nod), scale: 0.72,
                    head: head, ear: ear, eye: rgb(0x6E4423),
                    cheek: rgb(0xFF9FB0), nose: rgb(0xFF7E92))
            // 圆角键盘 + 圆按键
            let kbY = tile.minY + 1.5
            ctx.addPath(CGPath(roundedRect: CGRect(x: cx - 7, y: kbY, width: 14, height: 3.2),
                               cornerWidth: 1.4, cornerHeight: 1.4, transform: nil))
            ctx.setFillColor(rgb(0xD98A45)); ctx.fillPath()
            ctx.setFillColor(rgb(0xFFF1DD))
            var kx = cx - 5.4
            for _ in 0..<5 { ctx.fillEllipse(in: CGRect(x: kx, y: kbY + 1, width: 1.3, height: 1.3)); kx += 2.5 }
            // 短圆小臂 + 圆爪，交替敲击
            let tapL = CGFloat(max(0, sin(p * 2 * .pi))) * 1.8 * amp
            let tapR = CGFloat(max(0, sin((p + 0.5) * 2 * .pi))) * 1.8 * amp
            func arm(_ x: CGFloat, _ lift: CGFloat) {
                let py = kbY + 2.2 + lift
                ctx.setStrokeColor(ear); ctx.setLineWidth(2); ctx.setLineCap(.round)
                ctx.beginPath()
                ctx.move(to: CGPoint(x: cx + (x - cx) * 0.5, y: tile.midY - 0.5))
                ctx.addQuadCurve(to: CGPoint(x: x, y: py + 1), control: CGPoint(x: x, y: tile.midY - 1))
                ctx.strokePath()
                ctx.setFillColor(head)
                ctx.fillEllipse(in: CGRect(x: x - 1.6, y: py - 0.3, width: 3.2, height: 3))
            }
            arm(cx - 3.6, tapL); arm(cx + 3.6, tapR)

        case .tail:
            // 薰衣草小猫蹲坐，一条卷曲的尾巴从身后优雅地左右甩动。
            ctx.addPath(rounded(tile)); ctx.setFillColor(rgb(0xF3E9FF)); ctx.fillPath()
            let cx = tile.midX - 2, cy = tile.midY - 0.5
            let dark = rgb(0xB493E8)
            // 蹲坐的身体（在脸下方），让尾巴自身后长出
            ctx.setFillColor(rgb(0xC9AEEF))
            ctx.fillEllipse(in: CGRect(x: cx - 3.5, y: tile.minY + 1.5, width: 8.5, height: 7))
            // 以根部为支点、尾尖画弧的卷尾
            let sway = CGFloat(sin(p * 2 * .pi))
            let tipX = tile.maxX - 3.5 + sway * 2.5 * amp
            let tipY = cy + 1 + sway * 4 * amp
            ctx.setStrokeColor(dark); ctx.setLineCap(.round); ctx.setLineJoin(.round); ctx.setLineWidth(2.4)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: cx + 2.5, y: tile.minY + 3))
            ctx.addCurve(to: CGPoint(x: tipX, y: tipY),
                         control1: CGPoint(x: cx + 7, y: tile.minY + 2.5 - sway * 1.5 * amp),
                         control2: CGPoint(x: tipX + 1.5, y: tipY - 4))
            ctx.strokePath()
            // 尾尖小圆点
            ctx.setFillColor(dark)
            ctx.fillEllipse(in: CGRect(x: tipX - 1.2, y: tipY - 1.2, width: 2.4, height: 2.4))
            drawCat(ctx, center: CGPoint(x: cx, y: cy), scale: 0.78,
                    head: rgb(0xC9AEEF), ear: rgb(0xB493E8), eye: rgb(0x5B3E8C), cheek: rgb(0xE7D8F8))
        }
    }

    /// 填充一个三角形（先设置好 fillColor 再调用）。
    private static func fillTri(_ ctx: CGContext, _ a: CGPoint, _ b: CGPoint, _ c: CGPoint) {
        ctx.beginPath(); ctx.move(to: a); ctx.addLine(to: b); ctx.addLine(to: c)
        ctx.closePath(); ctx.fillPath()
    }

    /// 画一只极简小猫脸（耳朵 + 圆脸 + 两眼）。坐标系原点左下。
    /// `stripe`/`cheek`/`nose` 为可选细节：橘猫弹跳款会用条纹 + 腮红 + 鼻子让它更可爱。
    private static func drawCat(_ ctx: CGContext, center: CGPoint, scale: CGFloat,
                               head: CGColor, ear: CGColor, eye: CGColor,
                               stripe: CGColor? = nil, cheek: CGColor? = nil, nose: CGColor? = nil) {
        let r = 6.0 * scale
        func tri(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ color: CGColor) {
            ctx.setFillColor(color); ctx.beginPath()
            ctx.move(to: a); ctx.addLine(to: b); ctx.addLine(to: c); ctx.closePath(); ctx.fillPath()
        }
        // 耳朵
        let ey = center.y + r * 0.5
        tri(CGPoint(x: center.x - r * 0.9, y: ey), CGPoint(x: center.x - r * 0.1, y: ey),
            CGPoint(x: center.x - r * 0.5, y: ey + r * 0.9), ear)
        tri(CGPoint(x: center.x + r * 0.1, y: ey), CGPoint(x: center.x + r * 0.9, y: ey),
            CGPoint(x: center.x + r * 0.5, y: ey + r * 0.9), ear)
        // 脸
        let faceRect = CGRect(x: center.x - r, y: center.y - r * 0.9, width: r * 2, height: r * 1.8)
        ctx.setFillColor(head)
        ctx.fillEllipse(in: faceRect)

        // 橘猫额头条纹（裁剪在脸内）
        if let stripe {
            ctx.saveGState()
            ctx.addEllipse(in: faceRect); ctx.clip()
            ctx.setFillColor(stripe)
            for dx in [-r * 0.22, r * 0.22] {
                ctx.fill(CGRect(x: center.x + dx - r * 0.07, y: center.y + r * 0.45,
                                width: r * 0.14, height: r * 0.55))
            }
            ctx.fill(CGRect(x: center.x - r * 0.05, y: center.y + r * 0.5, width: r * 0.1, height: r * 0.5))
            ctx.restoreGState()
        }
        // 腮红
        if let cheek {
            ctx.setFillColor(cheek)
            for dx in [-r * 0.62, r * 0.62] {
                ctx.fillEllipse(in: CGRect(x: center.x + dx - r * 0.2, y: center.y - r * 0.42,
                                           width: r * 0.4, height: r * 0.28))
            }
        }
        // 眼睛
        ctx.setFillColor(eye)
        let eyeR = r * 0.18
        for dx in [-r * 0.4, r * 0.4] {
            ctx.fillEllipse(in: CGRect(x: center.x + dx - eyeR, y: center.y - eyeR,
                                       width: eyeR * 2, height: eyeR * 2.4))
        }
        // 鼻子
        if let nose {
            ctx.setFillColor(nose)
            ctx.fillEllipse(in: CGRect(x: center.x - r * 0.12, y: center.y - r * 0.5,
                                       width: r * 0.24, height: r * 0.18))
        }
    }

    // MARK: - 颜色工具

    private static func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    private static func lerp(_ a: UInt32, _ b: UInt32, _ t: Double) -> CGColor {
        func ch(_ h: UInt32, _ s: UInt32) -> CGFloat {
            CGFloat(Double((h >> s) & 0xFF)) / 255
        }
        let f = CGFloat(t)
        return CGColor(red: ch(a, 16) + (ch(b, 16) - ch(a, 16)) * f,
                       green: ch(a, 8) + (ch(b, 8) - ch(a, 8)) * f,
                       blue: ch(a, 0) + (ch(b, 0) - ch(a, 0)) * f, alpha: 1)
    }
}
