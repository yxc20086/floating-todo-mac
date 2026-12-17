import AppKit

// Draw directly at each iconset scale so that small checkmarks and edges stay sharp.
private typealias Path = NSBezierPath
private let extend: NSGradient.DrawingOptions = [.drawsBeforeStartingLocation, .drawsAfterEndingLocation]

private func shade(_ path: Path, _ colors: [NSColor], _ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    path.addClip()
    NSGradient(colors: colors)!.draw(from: .init(x: x1, y: y1), to: .init(x: x2, y: y2), options: extend)
    NSGraphicsContext.restoreGraphicsState()
}

private func glow(_ path: Path, _ tint: NSColor, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    path.addClip()
    let center = NSPoint(x: x, y: y)
    NSGradient(starting: tint, ending: tint.withAlphaComponent(0))!.draw(
        fromCenter: center, radius: 0, toCenter: center, radius: radius, options: extend)
    NSGraphicsContext.restoreGraphicsState()
}

private func cast(_ path: Path, _ tint: NSColor, _ dx: CGFloat, _ dy: CGFloat, _ blur: CGFloat) {
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.saveGState()
    let scale = hypot(ctx.ctm.a, ctx.ctm.b)
    ctx.setShadow(offset: .init(width: dx * scale, height: -dy * scale), blur: blur * scale, color: tint.cgColor)
    paint(path, tint.withAlphaComponent(1))
    ctx.restoreGState()
}

private func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
    Path(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}

private func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
    Path(ovalIn: NSRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
}

private func tile(_ inset: CGFloat) -> Path {
    let a = 100 + inset
    let b = 924 - inset
    let r = 258 - inset
    let k = r * 0.79
    let path = linePath(a + r, a)
    path.line(to: .init(x: b - r, y: a))
    curve(path, b - r + k, a, b, a + r - k, b, a + r)
    path.line(to: .init(x: b, y: b - r))
    curve(path, b, b - r + k, b - r + k, b, b - r, b)
    path.line(to: .init(x: a + r, y: b))
    curve(path, a + r - k, b, a, b - r + k, a, b - r)
    path.line(to: .init(x: a, y: a + r))
    curve(path, a, a + r - k, a + r - k, a, a + r, a)
    path.close()
    return path
}

private func backdrop() {
    let base = tile(0)
    cast(base, color(0x06251C, 0.32), 0, 15, 25)
    shade(base, [color(0xC8FFEB), color(0x61CCAC), color(0x087F69), color(0x075344)], 512, 100, 512, 924)
    let face = tile(7)
    shade(face, [color(0x75E6BE), color(0x2BC49D), color(0x0C927D), color(0x086D65)], 345, 95, 630, 924)
    glow(face, color(0xCEFFEB, 0.56), 285, 132, 460)
    glow(face, color(0x128676, 0.6), 843, 815, 310)
    paint(face, color(0xE2FFF7, 0.25), 4)
}

private func sheet() -> Path {
    let page = linePath(311, 238)
    page.line(to: .init(x: 705, y: 238))
    curve(page, 762, 238, 784, 261, 784, 317)
    page.line(to: .init(x: 784, y: 668))
    curve(page, 784, 691, 779, 702, 762, 718)
    page.line(to: .init(x: 680, y: 795))
    curve(page, 664, 810, 646, 815, 621, 815)
    page.line(to: .init(x: 311, y: 815))
    curve(page, 254, 815, 231, 791, 231, 736)
    page.line(to: .init(x: 231, y: 317))
    curve(page, 231, 262, 254, 238, 311, 238)
    page.close()
    return page
}

private func note(small: Bool) {
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.saveGState()
    ctx.translateBy(x: 507, y: 533)
    ctx.rotate(by: 5 * .pi / 180)
    ctx.translateBy(x: -507, y: -533)
    let back = rounded(244, 260, 540, 552, 78)
    cast(back, color(0x003C32, 0.46), 10, 19, 32)
    shade(back, [color(0xDEFFF1), color(0xABF3D7), color(0x77D9B3)], 280, 255, 724, 805)
    paint(back, color(0xE3FFF3, 0.72), 4)
    ctx.restoreGState()

    ctx.saveGState()
    ctx.translateBy(x: 507, y: 526)
    ctx.rotate(by: -7 * .pi / 180)
    ctx.translateBy(x: -507, y: -526)
    let paper = sheet()
    cast(paper, color(0x00382D, 0.4), 8, 21, 31)
    shade(paper, [color(0xEDEADA), color(0xC3BFA9)], 240, 760, 700, 816)
    ctx.translateBy(x: 0, y: -9)
    shade(paper, [color(0xFFFFFF), color(0xFFFDF3), color(0xF3F0DD)], 320, 242, 656, 825)
    paint(paper, color(0xFFFFF9, 0.85), 5)

    // The turned corner casts its shadow only on the page.
    let fold = linePath(635, 814)
    curve(fold, 677, 804, 638, 733, 677, 698)
    curve(fold, 705, 672, 768, 711, 784, 668)
    curve(fold, 784, 691, 779, 702, 762, 718)
    fold.line(to: .init(x: 680, y: 795))
    curve(fold, 665, 808, 652, 812, 635, 814)
    ctx.saveGState()
    paper.addClip()
    cast(fold, color(0x735C33, 0.3), -7, -6, 24)
    shade(fold, [color(0xFFFFFF), color(0xF7F4DF), color(0xD4D1BD)], 683, 699, 733, 757)
    ctx.restoreGState()

    let check = oval(367, 433, 65, 65)
    shade(check, [color(0x35CE9F), color(0x079777), color(0x047461)], 346, 367, 390, 504)
    let tick = linePath(336, 432)
    tick.line(to: .init(x: 358, y: 454))
    tick.line(to: .init(x: 399, y: 410))
    tick.lineJoinStyle = .round
    paint(tick, .white, small ? 29 : 22)
    paint(oval(367, 619, 48, 48), color(0x82B6A4), small ? 34 : 24)
    for (y, w) in [(433, 224), (619, 173)] {
        let h: CGFloat = small ? 49 : 38
        let bar = rounded(477, CGFloat(y) - h / 2, CGFloat(w), h, h / 2)
        shade(bar, [color(0x3F8975), color(0x66A58D)], 477, CGFloat(y), 695, CGFloat(y))
    }
    ctx.restoreGState()
}

private func pin() {
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.saveGState()
    ctx.translateBy(x: 635, y: 348)
    ctx.scaleBy(x: 0.88, y: 0.88)
    ctx.rotate(by: 29 * .pi / 180)
    glow(oval(27, -36, 134, 115), color(0x794612, 0.24), 34, -29, 100)
    let needle = linePath(-12, -79)
    needle.line(to: .init(x: 12, y: -79))
    needle.line(to: .init(x: 7, y: -4))
    curve(needle, 6, 6, -6, 6, -7, -4)
    needle.close()
    shade(needle, [color(0x453F2D), color(0xEFE5C8), color(0x766649)], -12, 0, 10, 0)
    let base = oval(0, -76, 103, 43)
    cast(base, color(0x83460D, 0.3), 8, 24, 21)
    shade(base, [color(0xFFBC31), color(0xB0590B)], 0, -90, 0, -34)
    let body = linePath(-102, -82)
    curve(body, -101, -116, -52, -110, -48, -147)
    body.line(to: .init(x: -48, y: -202))
    body.line(to: .init(x: 48, y: -202))
    body.line(to: .init(x: 48, y: -147))
    curve(body, 52, -110, 101, -116, 102, -82)
    curve(body, 102, -25, -102, -25, -102, -82)
    body.close()
    shade(
        body, [color(0xDB7C0B), color(0xFFCE40), color(0xFFF193), color(0xFFBC15), color(0xE77B05), color(0xFFBD11)],
        -101, -102, 104, -89)
    glow(body, color(0xA95303, 0.7), 10, -178, 71)
    let rim = rounded(-92, -216, 184, 86, 43)
    cast(rim, color(0x813E02, 0.22), 3, 10, 18)
    shade(
        rim, [color(0xCC6900), color(0xFFE67A), color(0xFFB408), color(0xE58000), color(0xB65504)], -92, -169, 95, -169)
    let head = oval(0, -206, 92, 56)
    shade(head, [color(0xFFF6AF), color(0xFFDA40), color(0xFFAC00)], -31, -256, 44, -162)
    glow(head, color(0xFFFFE7, 0.88), -52, -227, 61)
    paint(head, color(0xFFF6B1, 0.74), 5)
    ctx.restoreGState()
}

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
    backdrop()
    note(small: side <= 32)
    pin()
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(to: url)
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        try render(size * factor, folder.appendingPathComponent("icon_\(size)x\(size)\(factor == 2 ? "@2x" : "").png"))
    }
}
