import AppKit

/// Local civil time. The panel needs no location access, network or animation timer.
struct LandscapeTime: Equatable {
    let minuteOfDay: Int

    init(_ date: Date, calendar: Calendar = .autoupdatingCurrent) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        minuteOfDay = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    var hour: CGFloat { CGFloat(minuteOfDay) / 60 }

    private func ramp(_ start: CGFloat, _ end: CGFloat) -> CGFloat {
        let x = min(1, max(0, (hour - start) / (end - start)))
        return x * x * (3 - 2 * x)
    }

    var starlight: CGFloat { 1 - ramp(4.75, 6.25) + ramp(18.25, 19.75) }
    var sunlight: CGFloat { ramp(5.5, 6.5) - ramp(18, 19) }
    var lamps: CGFloat { 1 - ramp(5.5, 7.5) + ramp(17, 19) }

    var sun: NSPoint {
        let arc = min(1, max(0, (hour - 5.5) / 13.5))
        // Keep the whole disk clear of the fixed pin button even at the narrowest size.
        return NSPoint(x: 180 + arc * 29, y: 69 - 41 * sin(arc * .pi))
    }

    var moon: NSPoint {
        let arc = ((hour < 12 ? hour + 24 : hour) - 18) / 12.5
        return NSPoint(x: 181 + arc * 25, y: 56 - 28 * sin(arc * .pi))
    }
}

private struct MountainColors {
    let sky, horizon, far, ridge, meadow, forest: Int

    private static let night = MountainColors(
        sky: 0x142047, horizon: 0x4B659C, far: 0x415B86, ridge: 0x2D476D, meadow: 0x375879, forest: 0x112747)
    private static let stops: [(hour: CGFloat, colors: MountainColors)] = [
        (4.5, night),
        (
            5.5,
            MountainColors(
                sky: 0x515987, horizon: 0xF5AB94, far: 0x9C84A2, ridge: 0x6D7096, meadow: 0x687C87, forest: 0x273E5C)
        ),
        (
            6.5,
            MountainColors(
                sky: 0xF0B7B1, horizon: 0xFFE6AB, far: 0xE9AF94, ridge: 0xBC8C88, meadow: 0xC3B278, forest: 0x495E60)
        ),
        (
            8.5,
            MountainColors(
                sky: 0xB6E6E3, horizon: 0xFFF2CD, far: 0xC1DCD0, ridge: 0x91C8BA, meadow: 0xB2D083, forest: 0x307869)
        ),
        (
            12.5,
            MountainColors(
                sky: 0x7FCAF4, horizon: 0xDBF5F7, far: 0xA1D1D9, ridge: 0x6BB5B1, meadow: 0xA3D373, forest: 0x1C7060)
        ),
        (
            16,
            MountainColors(
                sky: 0xABDCEB, horizon: 0xFFEDBE, far: 0xB3D4C1, ridge: 0x80B7A0, meadow: 0xBBCC72, forest: 0x326B57)
        ),
        (
            17.75,
            MountainColors(
                sky: 0xF2A091, horizon: 0xFFD68A, far: 0xE49675, ridge: 0xB86E6B, meadow: 0xC79866, forest: 0x593F50)
        ),
        (
            18.75,
            MountainColors(
                sky: 0x65518D, horizon: 0xF69683, far: 0xA26986, ridge: 0x705380, meadow: 0x815A78, forest: 0x342F54)
        ),
        (20, night),
    ]

    static func at(_ time: LandscapeTime, dark: Bool) -> (KeyPath<Self, Int>) -> NSColor {
        let next = stops.firstIndex(where: { $0.hour >= time.hour }) ?? stops.count - 1
        let a = stops[max(0, next - 1)]
        let b = stops[next]
        let fraction = min(1, max(0, (time.hour - a.hour) / max(1, b.hour - a.hour)))
        let shade = dark ? 0.40 * time.sunlight : 0
        return { key in
            let hue = color(a.colors[keyPath: key]).blended(withFraction: fraction, of: color(b.colors[keyPath: key]))!
            return hue.blended(withFraction: shade, of: color(0x102B36))!
        }
    }
}

private func halo(_ position: NSPoint, _ radius: CGFloat, _ tint: NSColor) {
    NSGradient(starting: tint, ending: tint.withAlphaComponent(0))!.draw(
        fromCenter: position, radius: 0, toCenter: position, radius: radius, options: [])
}

private func skyDetails(_ time: LandscapeTime, dark: Bool) {
    let stars = time.starlight
    if stars > 0 {
        let light = color(0xFFF7DE, stars)
        for (x, y, r) in [
            (138.0, 28.0, 1.0), (163, 11, 0.7), (169, 35, 1.1), (220, 14, 0.7), (145, 45, 0.8),
            (240, 50, 0.9), (271, 8, 1.0), (305, 46, 0.8), (337, 11, 0.8), (201, 8, 0.7), (186, 55, 0.6),
        ] {
            if hypot(x - time.moon.x, y - time.moon.y) < 16 { continue }
            dot(x, y, r, light)
        }
        for (x, y) in [(155.0, 22.0), (214, 12), (289, 9)] {
            shape(
                light,
                [
                    (x, y - 3.2), (x + 0.8, y - 0.7), (x + 2.5, y), (x + 0.8, y + 0.7),
                    (x, y + 3.2), (x - 0.8, y + 0.7), (x - 2.5, y), (x - 0.8, y - 0.7),
                ])
        }
        let m = time.moon
        halo(m, 30, color(0xFCEAC6, 0.26 * stars))
        let moon = linePath(m.x + 3, m.y - 14)
        curve(moon, m.x - 17, m.y - 16, m.x - 21, m.y + 12, m.x - 2, m.y + 14)
        curve(moon, m.x + 6, m.y + 15, m.x + 12, m.y + 10, m.x + 14, m.y + 4)
        curve(moon, m.x + 1, m.y + 9, m.x - 7, m.y - 6, m.x + 3, m.y - 14)
        paint(moon, color(0xFFF2CB, stars))
    }
    if time.sunlight > 0 {
        let sun = time.sun
        let strength = time.sunlight
        let warmth = min(1, abs(time.hour - 12.5) / 5)
        let disk = color(0xFFF8CA).blended(withFraction: warmth, of: color(0xFFB448))!
        halo(sun, 47, color(0xFFF1AD, 0.80 * strength))
        dot(sun.x, sun.y, 21, color(0xFFF6C1, 0.3 * strength))
        dot(sun.x, sun.y, 14, disk.withAlphaComponent(strength))
    }
    for (x, y, w) in [(123, 53, 47), (157, 49, 24), (216, 57, 30), (184, 63, 28), (83, 70, 58), (301, 45, 37)] {
        roundBox(NSRect(x: x, y: y, width: w, height: 2), 1, color(0xFFFFFF, (dark ? 0.3 : 0.53) * (1 - stars)))
    }
}

func landscape(time: LandscapeTime, dark: Bool, paper: NSColor) {
    let tone = MountainColors.at(time, dark: dark)
    let sky = NSRect(x: 0, y: 0, width: 348, height: 120)
    NSGradient(colors: [tone(\.sky), tone(\.horizon), paper])!.draw(in: sky, angle: 90)
    skyDetails(time, dark: dark)
    func ridge(_ c: NSColor, _ points: [(CGFloat, CGFloat)]) {
        shape(c, points + [(348, 120), (0, 120)])
    }
    ridge(
        tone(\.far),
        [
            (0, 73), (55, 79), (90, 69), (100, 71), (124, 65), (151, 75), (183, 62), (199, 67), (237, 51), (246, 53),
            (255, 50), (275, 58), (305, 49), (327, 56), (348, 45),
        ])
    ridge(
        tone(\.ridge),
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
    paint(slope, tone(\.ridge).blended(withFraction: 0.36, of: tone(\.forest))!)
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
    let mid = tone(\.forest).blended(withFraction: 0.24, of: tone(\.ridge))!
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
    paint(hill, tone(\.meadow))
    // The cabin follows the sky even when the list uses a fixed appearance.
    func cabin(_ day: Int, _ night: Int) -> NSColor {
        color(day).blended(withFraction: time.lamps, of: color(night))!
    }
    let roof = cabin(0xBB5B33, 0xA76145)
    shape(cabin(0xF8D4A1, 0x725869), [(246, 81), (246, 72), (264, 72), (264, 80)])
    shape(cabin(0xFFF2CE, 0xA67860), [(261, 81), (261, 72), (267, 65), (273, 72), (273, 80)])
    shape(roof, [(251, 65), (267, 65), (261, 73), (244, 73)])
    shape(cabin(0x854332, 0x6A4135), [(259, 73), (266, 64.8), (268, 64.8), (275, 73), (272, 73), (267, 67), (262, 73)])
    roundBox(.init(x: 253, y: 62, width: 2.8, height: 6), 0.2, roof)
    roundBox(.init(x: 265, y: 74, width: 3.8, height: 6.7), 0.3, cabin(0x784830, 0xFFC679))
    for x in [249, 255] { roundBox(.init(x: x, y: 75, width: 3, height: 3), 0.4, cabin(0x805239, 0xFFE9A4)) }
    if time.lamps > 0 {
        halo(NSPoint(x: 253, y: 76), 11, color(0xFFBC57, 0.36 * time.lamps))
        halo(NSPoint(x: 267, y: 79), 10, color(0xFFCA70, 0.42 * time.lamps))
    }
    let trail = linePath(267, 80)
    curve(trail, 271, 85, 219, 86, 247, 92)
    curve(trail, 264, 96, 268, 97, 278, 107)
    trail.line(to: NSPoint(x: 295, y: 107))
    curve(trail, 265, 89, 218, 93, 255, 86)
    curve(trail, 272, 83, 271, 81, 268, 80)
    paint(trail, cabin(0xFFF0CA, 0x8392AA))
    let front = tone(\.forest)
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
    NSGradient(colors: [
        paper, paper, paper, paper.withAlphaComponent(0.95), paper.withAlphaComponent(0.45),
        paper.withAlphaComponent(0.06), paper.withAlphaComponent(0),
    ])!.draw(
        in: NSRect(x: 0, y: 0, width: 220, height: 112), angle: 0)
    for (x, y, s) in [(151.0, 32.0, 0.89), (165.0, 26.0, 0.62), (165.0, 39.0, 0.48)] {
        let bird = linePath(x - 6 * s, y - 2 * s)
        curve(bird, x - 3 * s, y - 2 * s, x - 1 * s, y, x, y + 1 * s)
        curve(bird, x + 1 * s, y - s, x + 3 * s, y - 4 * s, x + 6 * s, y - 4 * s)
        paint(bird, tone(\.forest).withAlphaComponent(0.88 * time.sunlight), 1.3 * s)
    }
}
