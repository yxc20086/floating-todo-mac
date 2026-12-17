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
