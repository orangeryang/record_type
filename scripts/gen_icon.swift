// 用 CoreGraphics 离屏绘制喵记的应用图标（1024×1024 PNG）。
// 运行：swift scripts/gen_icon.swift <输出路径.png>
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let S: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"

let cs = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(data: nil, width: Int(S), height: Int(S),
                          bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
    fatalError("无法创建上下文")
}

// 以「左上角为原点、y 向下」的坐标思考（翻转 y 轴）。
ctx.translateBy(x: 0, y: S)
ctx.scaleBy(x: 1, y: -1)

func rgb(_ hex: UInt32) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: CGColor, alpha: CGFloat = 1) {
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.setFillColor(color)
    ctx.fillEllipse(in: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
    ctx.restoreGState()
}

func triangle(_ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, _ color: CGColor) {
    ctx.setFillColor(color)
    ctx.beginPath()
    ctx.move(to: p1); ctx.addLine(to: p2); ctx.addLine(to: p3)
    ctx.closePath(); ctx.fillPath()
}

// 1) 圆角矩形背景 + 粉色渐变
let corner: CGFloat = S * 0.2237   // macOS squircle 近似圆角
let bg = CGPath(roundedRect: CGRect(x: 0, y: 0, width: S, height: S),
                cornerWidth: corner, cornerHeight: corner, transform: nil)
ctx.saveGState()
ctx.addPath(bg); ctx.clip()
let grad = CGGradient(colorsSpace: cs,
                      colors: [rgb(0xFFE0EA), rgb(0xFFB6CB)] as CFArray,
                      locations: [0, 1])!
ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: S), options: [])

// 顶部高光，增加果冻质感
ellipse(S * 0.5, S * 0.12, S * 0.55, S * 0.18, rgb(0xFFFFFF), alpha: 0.25)

// 2) 猫耳（粉）
let ear = rgb(0xFF9FB8)
triangle(CGPoint(x: 372, y: 320), CGPoint(x: 512, y: 320), CGPoint(x: 408, y: 168), ear)
triangle(CGPoint(x: 512, y: 320), CGPoint(x: 652, y: 320), CGPoint(x: 616, y: 168), ear)
// 耳朵内侧
triangle(CGPoint(x: 418, y: 312), CGPoint(x: 496, y: 312), CGPoint(x: 442, y: 222), rgb(0xFFD3E0))
triangle(CGPoint(x: 528, y: 312), CGPoint(x: 606, y: 312), CGPoint(x: 582, y: 222), rgb(0xFFD3E0))

// 3) 脸（白，带底部柔影）
ellipse(512, 512, 300, 268, rgb(0xFFFFFF))
ellipse(512, 600, 250, 120, rgb(0xFFE6EE), alpha: 0.5)
ellipse(512, 500, 300, 268, rgb(0xFFFFFF))   // 再覆一层让上半部纯白

// 4) 眼睛（深）
let eye = rgb(0x5A4750)
ellipse(424, 500, 26, 38, eye)
ellipse(600, 500, 26, 38, eye)
// 眼睛高光
ellipse(416, 486, 9, 12, rgb(0xFFFFFF))
ellipse(592, 486, 9, 12, rgb(0xFFFFFF))

// 5) 腮红
ellipse(392, 576, 44, 28, rgb(0xFF9FB8), alpha: 0.7)
ellipse(632, 576, 44, 28, rgb(0xFF9FB8), alpha: 0.7)

// 6) 鼻子
ellipse(512, 566, 20, 14, rgb(0xFF7A9C))

// 7) 胡须
ctx.setStrokeColor(rgb(0xE7B9C8))
ctx.setLineWidth(7)
ctx.setLineCap(.round)
for (sx, dir) in [(330, -1), (694, 1)] {
    for dy in [-18, 18] {
        ctx.beginPath()
        ctx.move(to: CGPoint(x: CGFloat(sx), y: 572 + CGFloat(dy)))
        ctx.addLine(to: CGPoint(x: CGFloat(sx) + CGFloat(dir) * 96, y: 560 + CGFloat(dy) * 1.4))
        ctx.strokePath()
    }
}

ctx.restoreGState()

guard let image = ctx.makeImage() else { fatalError("无法生成图像") }
let url = URL(fileURLWithPath: out)
guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fatalError("无法创建输出")
}
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("✓ 写出 \(out)")
