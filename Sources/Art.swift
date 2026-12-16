import AppKit

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: alpha)
}
extension NSView {
    var night: Bool { effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua }
}
struct Palette {
    let dark: Bool
    func mix(_ light: Int, _ darkColor: Int, _ opacity: CGFloat = 1) -> NSColor {
        color(dark ? darkColor : light, opacity)
    }
    var paper: NSColor { mix(0xFCFCF9, 0x202927) }
    var ink: NSColor { mix(0x203C35, 0xEDF6F0) }
    var detail: NSColor { mix(0x61766F, 0xACC0BA) }
    var muted: NSColor { mix(0x7A8A84, 0x97ABA5) }
    var mint: NSColor { mix(0x227C61, 0x85D7B7) }
    var faint: NSColor { mix(0xE9F2EC, 0x2D403A) }
    var hair: NSColor { mix(0x233E31, 0xBCD5C7, 0.105) }
    var gold: NSColor { mix(0xEB9B3E, 0xF5BB66) }
}

func roundBox(_ rect: NSRect, _ radius: CGFloat, _ fill: NSColor, stroke: NSColor? = nil, width: CGFloat = 1) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    fill.setFill()
    path.fill()
    if let stroke = stroke {
        path.lineWidth = width
        stroke.setStroke()
        path.stroke()
    }
}
func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: NSColor) {
    c.setFill()
    NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)).fill()
}
func shape(_ fill: NSColor, _ points: [(CGFloat, CGFloat)]) {
    let path = NSBezierPath()
    path.move(to: .init(x: points[0].0, y: points[0].1))
    for (x, y) in points.dropFirst() { path.line(to: NSPoint(x: x, y: y)) }
    path.close()
    fill.setFill()
    path.fill()
}
func curve(_ path: NSBezierPath, _ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x: CGFloat, _ y: CGFloat)
{
    path.curve(to: .init(x: x, y: y), controlPoint1: .init(x: x1, y: y1), controlPoint2: .init(x: x2, y: y2))
}
func linePath(_ x: CGFloat, _ y: CGFloat) -> NSBezierPath {
    let path = NSBezierPath()
    path.move(to: .init(x: x, y: y))
    return path
}
func paint(_ path: NSBezierPath, _ c: NSColor, _ width: CGFloat = 0) {
    if width > 0 {
        c.setStroke()
        path.lineCapStyle = .round
        path.lineWidth = width
        path.stroke()
    } else {
        c.setFill()
        path.fill()
    }
}
func landscape(dark: Bool, paper: NSColor) {
    let p = Palette(dark: dark)
    let sky = NSRect(x: 0, y: 0, width: 348, height: 120)
    NSGradient(colors: [p.mix(0xDDF1EE, 0x203845), p.mix(0xFFF3D8, 0x405258), paper])!.draw(in: sky, angle: 90)
    let sun = p.mix(0xFFBF67, 0xFFF0BD)
    dot(203, 50, 22, sun.withAlphaComponent(0.13))
    dot(203, 50, 15, sun)
    if dark {
        for (x, y) in [(138, 28), (175, 15), (226, 19), (164, 41), (119, 52), (234, 46), (257, 40), (194, 11)] {
            dot(CGFloat(x), CGFloat(y), 0.95, color(0xFFFFCE, 0.82))
        }
    }
    for (x, y, w) in [(123, 53, 47), (157, 49, 24), (216, 57, 30), (184, 63, 28), (83, 70, 58), (301, 45, 37)] {
        roundBox(NSRect(x: x, y: y, width: w, height: 2), 1, color(0xFFFFFF, dark ? 0.10 : 0.55))
    }
    func ridge(_ c: NSColor, _ points: [(CGFloat, CGFloat)]) {
        shape(c, points + [(348, 120), (0, 120)])
    }
    ridge(
        p.mix(0xC7DED2, 0x375358),
        [
            (0, 73), (55, 79), (90, 69), (100, 71), (124, 65), (151, 75), (183, 62), (199, 67), (237, 51), (246, 53),
            (255, 50), (275, 58), (305, 49), (327, 56), (348, 45),
        ])
    ridge(
        p.mix(0x98C8BB, 0x2F484A),
        [
            (0, 78), (84, 75), (101, 79), (137, 74), (168, 80), (210, 71), (225, 65), (239, 67), (256, 64), (282, 53),
            (290, 54), (299, 51), (318, 59), (348, 53),
        ])
    let slope = linePath(0, 94)
    curve(slope, 95, 81, 120, 99, 185, 80)
    curve(slope, 235, 66, 269, 80, 306, 69)
    curve(slope, 326, 63, 335, 58, 348, 62)
    slope.line(to: .init(x: 348, y: 120))
    slope.line(to: .init(x: 0, y: 120))
    paint(slope, p.mix(0x74AD99, 0x24433F))
    func tree(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ c: NSColor) {
        let w = h * 0.24
        shape(
            c,
            [
                (x, y - h), (x + w * 0.63, y - h * 0.51), (x + w * 0.33, y - h * 0.55), (x + w * 0.9, y - h * 0.25),
                (x + w * 0.53, y - h * 0.28), (x + w, y - h * 0.05), (x + 0.6, y - h * 0.05), (x + 0.6, y),
                (x - 0.6, y), (x - 0.6, y - h * 0.05), (x - w, y - h * 0.05), (x - w * 0.53, y - h * 0.28),
                (x - w * 0.9, y - h * 0.25), (x - w * 0.33, y - h * 0.55), (x - w * 0.63, y - h * 0.51),
            ])
    }
    let mid = p.mix(0x4A8B7A, 0x193936)
    for (x, y, h) in [
        (180, 87, 10), (186, 85, 15), (193, 85, 11), (224, 84, 9), (229, 82, 12), (235, 81, 8), (279, 78, 17),
        (286, 76, 24), (295, 75, 18), (302, 73, 15), (310, 72, 21), (319, 69, 18), (330, 67, 16),
    ] {
        tree(CGFloat(x), CGFloat(y), CGFloat(h), mid)
    }
    let hill = linePath(0, 101)
    curve(hill, 88, 87, 117, 103, 187, 85)
    curve(hill, 224, 75, 258, 82, 312, 72)
    curve(hill, 335, 68, 343, 69, 348, 70)
    hill.line(to: .init(x: 348, y: 120))
    hill.line(to: .init(x: 0, y: 120))
    paint(hill, p.mix(0xACCA91, 0x375C4D))
    // A tiny cabin on the ridge
    let roof = p.mix(0xBB5B33, 0xA76145)
    shape(p.mix(0xF8D4A1, 0x98795B), [(246, 81), (246, 72), (264, 72), (264, 80)])
    shape(p.mix(0xFFF2CE, 0xBC9870), [(261, 81), (261, 72), (267, 65), (273, 72), (273, 80)])
    shape(roof, [(251, 65), (267, 65), (261, 73), (244, 73)])
    shape(p.mix(0x854332, 0x6A4135), [(259, 73), (266, 64.8), (268, 64.8), (275, 73), (272, 73), (267, 67), (262, 73)])
    roundBox(.init(x: 253, y: 62, width: 2.8, height: 6), 0.2, roof)
    roundBox(.init(x: 265, y: 74, width: 3.8, height: 6.7), 0.3, p.mix(0x784830, 0xFFC679))
    for x in [249, 255] { roundBox(.init(x: x, y: 75, width: 3, height: 3), 0.4, p.mix(0x805239, 0xFFE9A4)) }
    let trail = linePath(267, 80)
    curve(trail, 271, 85, 219, 86, 247, 92)
    curve(trail, 264, 96, 268, 97, 278, 107)
    trail.line(to: NSPoint(x: 295, y: 107))
    curve(trail, 265, 89, 218, 93, 255, 86)
    curve(trail, 272, 83, 271, 81, 268, 80)
    paint(trail, p.mix(0xFFF0CA, 0x8B956C))
    let front = p.mix(0x367868, 0x152F2D)
    for (x, y, h) in [
        (296, 88, 17), (305, 89, 27), (316, 85, 34), (327, 82, 24), (339, 83, 36), (348, 81, 21), (163, 96, 16),
        (171, 94, 12), (155, 96, 10),
    ] {
        tree(CGFloat(x), CGFloat(y), CGFloat(h), front)
    }
    let near = linePath(0, 104)
    curve(near, 60, 92, 144, 75, 209, 98)
    curve(near, 258, 113, 308, 72, 348, 76)
    near.line(to: .init(x: 348, y: 120))
    near.line(to: .init(x: 0, y: 120))
    paint(near, front)
    let mist = linePath(0, 76)
    curve(mist, 75, 76, 125, 107, 221, 97)
    curve(mist, 270, 92, 314, 99, 348, 91)
    mist.line(to: .init(x: 348, y: 120))
    mist.line(to: .init(x: 0, y: 120))
    paint(mist, paper)
    NSGradient(colors: [paper, paper.withAlphaComponent(0.96), paper.withAlphaComponent(0)])!.draw(
        in: NSRect(x: 0, y: 0, width: 193, height: 112), angle: 0)
    for (x, y, s) in [(157.0, 32.0, 0.89), (172.0, 26.0, 0.62), (172.0, 39.0, 0.48)] {
        let bird = linePath(x - 6 * s, y - 2 * s)
        curve(bird, x - 3 * s, y - 2 * s, x - 1 * s, y, x, y + 1 * s)
        curve(bird, x + 1 * s, y - s, x + 3 * s, y - 4 * s, x + 6 * s, y - 4 * s)
        paint(bird, p.mix(0x416D63, 0xC2DED1), 1.3 * s)
    }
}
func planeArt(done: Bool, dark: Bool) {
    let p = Palette(dark: dark)
    let line = linePath(9, 45)
    curve(line, 36, 54, 57, 24, 43, 25)
    curve(line, 29, 26, 46, 56, 74, 26)
    line.setLineDash([3, 4], count: 2, phase: 0)
    paint(line, p.mix(0x87B5A4, 0x609380), 1.45)
    let mint = p.mix(0x58AE91, 0x77BB9D)
    shape(p.mix(0xACDCC1, 0xA5DCC1), [(52, 19), (102, 6), (87, 43), (74, 29)])
    shape(mint, [(52, 19), (102, 6), (72, 26)])
    shape(p.mix(0x2F8068, 0x408469), [(72, 26), (102, 6), (76, 30), (73, 39)])
    shape(p.mix(0x469C7C, 0x559F81), [(73, 39), (76, 30), (81, 34)])
    for (x, y, r) in [(36.0, 10.0, 4.7), (111.0, 32.0, 3.6), (103.0, 42.0, 2.2)] {
        shape(
            p.gold,
            [
                (x - r, y), (x - 0.25 * r, y - 0.25 * r), (x, y - r), (x + 0.25 * r, y - 0.25 * r), (x + r, y),
                (x + 0.25 * r, y + 0.25 * r), (x, y + r), (x - 0.25 * r, y + 0.25 * r),
            ])
    }
    if done {
        dot(86, 37, 11, p.mint)
        let tick = linePath(81, 37)
        tick.line(to: .init(x: 85, y: 41))
        tick.line(to: .init(x: 92, y: 33))
        paint(tick, p.paper, 2)
    }
}
