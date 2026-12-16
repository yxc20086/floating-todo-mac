import AppKit

func render(_ side: Int, _ url: URL) throws {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    let scale = CGFloat(side) / 1024
    context.cgContext.translateBy(x: 0, y: CGFloat(side))
    context.cgContext.scaleBy(x: scale, y: -scale)
    let path = NSBezierPath(roundedRect: .init(x: 100, y: 100, width: 824, height: 824), xRadius: 188, yRadius: 188)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = .init(width: 0, height: -15 * scale)
    shadow.shadowBlurRadius = 25 * scale
    shadow.shadowColor = color(0x122A21, 0.32)
    shadow.set()
    paint(path, color(0x2D7967))
    NSGraphicsContext.restoreGraphicsState()
    path.addClip()
    NSGradient(starting: color(0x67C9AC), ending: color(0x1D765D))!.draw(in: path, angle: 80)
    dot(701, 318, 99, color(0xFFE2A1))
    let hill = linePath(60, 559)
    curve(hill, 322, 297, 413, 723, 684, 480)
    curve(hill, 838, 329, 927, 384, 970, 410)
    hill.line(to: .init(x: 970, y: 980))
    hill.line(to: .init(x: 60, y: 980))
    paint(hill, color(0x186B56, 0.52))
    let foreground = linePath(79, 706)
    curve(foreground, 391, 382, 546, 873, 966, 564)
    foreground.line(to: .init(x: 966, y: 952))
    foreground.line(to: .init(x: 79, y: 952))
    paint(foreground, color(0x0C503F, 0.5))
    let tick = linePath(296, 517)
    tick.line(to: .init(x: 449, y: 663))
    tick.line(to: .init(x: 719, y: 366))
    tick.lineJoinStyle = .round
    paint(tick, color(0x195847, 0.18), 127)
    paint(tick, color(0xFFFFF6), 108)
    paint(path, color(0xFFFFFF, 0.22), 13)
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(to: url)
}
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        try render(size * factor, folder.appendingPathComponent("icon_\(size)x\(size)\(factor == 2 ? "@2x" : "").png"))
    }
}
