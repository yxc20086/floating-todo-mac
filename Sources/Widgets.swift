import AppKit

let topOfRows: CGFloat = 155
let footerHeight: CGFloat = 44

class Canvas: NSView {
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
    var theme: Palette { Palette(dark: night) }
}
func label(
    _ string: String, _ size: CGFloat, _ weight: NSFont.Weight, _ tint: NSColor, _ rect: NSRect,
    align: NSTextAlignment = .left, crossed: Bool = false
) {
    let style = NSMutableParagraphStyle()
    style.alignment = align
    style.lineBreakMode = .byTruncatingTail
    var attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: tint, .paragraphStyle: style,
    ]
    if crossed { attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
    let value = NSAttributedString(string: string, attributes: attrs)
    value.draw(
        in: NSRect(
            x: rect.minX, y: round(rect.midY - value.size().height / 2), width: rect.width,
            height: ceil(value.size().height) + 1))
}
func icon(_ name: String, _ size: CGFloat, _ weight: NSFont.Weight, _ tint: NSColor, _ box: NSRect) {
    let config = NSImage.SymbolConfiguration(pointSize: size, weight: weight).applying(.init(paletteColors: [tint]))
    guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config)
    else { return }
    let s = symbol.size
    symbol.draw(
        in: .init(
            x: round(box.midX - s.width / 2), y: round(box.midY - s.height / 2), width: s.width, height: s.height),
        from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
}
func ring(_ box: NSRect, _ total: Int, _ pending: Int, _ p: Palette) {
    let r = box.width / 2 - 1.5
    let center = NSPoint(x: box.midX, y: box.midY)
    let rim = NSBezierPath(ovalIn: box.insetBy(dx: 1.5, dy: 1.5))
    paint(rim, p.mix(0xCFE0D7, 0x425952), 2.5)
    if total > 0 && pending < total {
        let arc = NSBezierPath()
        arc.appendArc(
            withCenter: center, radius: r, startAngle: -90,
            endAngle: 360 * CGFloat(total - pending) / CGFloat(total) - 90, clockwise: false)
        paint(arc, p.mint, 2.5)
        if pending == 0 { icon("checkmark", 9, .bold, p.mint, box) }
    }
}
final class ActionButton: NSButton {
    enum Kind { case header, pin, bare, add, submit, check, checked, star, starred, grip, undo, foot }
    var kind: Kind
    var symbol: String
    var point: CGFloat
    var actionBlock: (() -> Void)?
    var dragBlock: ((NSEvent) -> Void)?
    var over = false { didSet { needsDisplay = true } }
    var tracking: NSTrackingArea?
    var footerTitle = ""
    init(
        _ type: Kind, _ name: String, _ description: String, _ rect: NSRect, _ size: CGFloat = 13,
        _ handler: @escaping () -> Void
    ) {
        kind = type
        symbol = name
        point = size
        actionBlock = handler
        super.init(frame: rect)
        title = ""
        setButtonType(.momentaryChange)
        isBordered = false
        focusRingType = .none
        toolTip = description
        setAccessibilityLabel(description)
        target = self
        action = #selector(fired)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc func fired() { actionBlock?() }
    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        tracking = NSTrackingArea(
            rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited], owner: self, userInfo: nil)
        addTrackingArea(tracking!)
        if let w = window { over = bounds.contains(convert(w.mouseLocationOutsideOfEventStream, from: nil)) }
    }
    override func mouseEntered(with event: NSEvent) { over = true }
    override func mouseExited(with event: NSEvent) { over = false }
    override func mouseDown(with event: NSEvent) {
        if let dragBlock { dragBlock(event) } else { super.mouseDown(with: event) }
    }
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: kind == .grip ? .openHand : .pointingHand)
    }
    override func draw(_ dirtyRect: NSRect) {
        let p = Palette(dark: night)
        let hot = over || isHighlighted
        var fg = hot ? p.ink : p.detail
        var weight: NSFont.Weight = .medium
        let area = bounds.insetBy(dx: 1, dy: 1)
        switch kind {
        case .pin:
            roundBox(area, area.height / 2, hot ? p.mix(0x17604D, 0xA1E4C5) : p.mix(0x2C8269, 0x85D7B7))
            fg = p.mix(0xFFFFFF, 0x143C31)
        case .header:
            roundBox(area, area.height / 2, p.mix(0xFFFFFF, 0x112420, hot ? 0.92 : 0.62))
            fg = p.ink
        case .add:
            let x = bounds.midX
            let y = bounds.midY
            let arm = point * 0.35
            let cross = linePath(x - arm, y)
            cross.line(to: NSPoint(x: x + arm, y: y))
            cross.move(to: NSPoint(x: x, y: y - arm))
            cross.line(to: NSPoint(x: x, y: y + arm))
            paint(cross, p.mint, 1.9)
            return
        case .submit:
            roundBox(area, 8, p.mint.withAlphaComponent(hot ? 1 : 0.90))
            fg = p.paper
            weight = .bold
        case .check, .checked:
            let checked = kind == .checked
            let circle = NSRect(x: bounds.midX - 8.5, y: bounds.midY - 8.5, width: 17, height: 17)
            let path = NSBezierPath(ovalIn: circle)
            if checked { paint(path, p.mint) } else { paint(path, hot ? p.mint : p.mix(0x9CADAA, 0x869B93), 1.45) }
            if checked || hot { icon("checkmark", 10, .bold, checked ? p.paper : p.mint, bounds) }
            return
        case .star, .starred:
            fg = kind == .starred || hot ? p.gold : p.muted
        case .grip:
            for i in 0...1 {
                for j in 0...2 { dot(bounds.midX - 2 + CGFloat(4 * i), bounds.midY - 4 + CGFloat(4 * j), 1, fg) }
            }
            return
        case .undo:
            label("撤销", 12, .medium, hot ? p.ink : p.mint, bounds, align: .center)
            return
        case .foot:
            if hot { roundBox(area, 8, p.faint) }
            label(footerTitle, 12, .regular, fg, .init(x: 7, y: 0, width: bounds.width - 22, height: bounds.height))
            icon(symbol, 9, .semibold, fg, .init(x: bounds.width - 19, y: 0, width: 14, height: bounds.height))
            return
        case .bare:
            if hot { roundBox(area, 8, p.hair) }
        }
        icon(symbol, point, weight, fg, bounds)
    }
}

final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown:
            (contentView as? TaskSurface)?.dismissTip()
        default: break
        }
        super.sendEvent(event)
    }
    var keys: ((String) -> Bool)?
    var step: ((Int) -> Bool)?
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 123 || event.keyCode == 124, step?(event.keyCode == 123 ? -1 : 1) == true { return }
        super.keyDown(with: event)
    }
    var commandPaste: (() -> Bool)?
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let cmd = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        if cmd == .command {
            if key == "v", commandPaste?() == true { return true }
            if let text = firstResponder as? NSTextView {
                switch key {
                case "a":
                    text.selectAll(nil)
                    return true
                case "x":
                    text.cut(nil)
                    return true
                case "c":
                    text.copy(nil)
                    return true
                case "v":
                    text.paste(nil)
                    return true
                case "z" where text.undoManager?.canUndo == true || text is InlineTitle:
                    if text.undoManager?.canUndo == true { text.undoManager?.undo() }
                    return true
                default: break
                }
            }
            if keys?(key) == true { return true }
        }
        if cmd == [.command, .shift] && key == "z", let text = firstResponder as? NSTextView {
            text.undoManager?.redo()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

class DragSurface: Canvas {
    var toggleSize: (() -> Void)?
    var menuHandler: (() -> Void)?
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(nil)
        if event.clickCount == 2 { toggleSize?() } else { window?.performDrag(with: event) }
    }
    override func rightMouseDown(with event: NSEvent) { menuHandler?() }
}

final class Board: DragSurface {
    var state = ListState()
    var focused = false { didSet { needsDisplay = true } }
    var feedback: String? { didSet { needsDisplay = true } }
    var glass = false
    var page: MiniPage?
    var step: ((Int) -> Void)?
    var composeFrame: NSRect { .init(x: 16, y: 105, width: bounds.width - 32, height: 41) }
    private var horizontalDelta: CGFloat = 0
    private var swiped = false
    override func scrollWheel(with event: NSEvent) {
        guard state.compact, let page, page.count > 1 else {
            super.scrollWheel(with: event)
            return
        }
        if event.phase.contains(.began) {
            horizontalDelta = 0
            swiped = false
        }
        guard event.momentumPhase.isEmpty, abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) else { return }
        if event.phase.isEmpty && !event.hasPreciseScrollingDeltas {
            step?(event.scrollingDeltaX < 0 ? 1 : -1)
            return
        }
        guard !swiped else { return }
        horizontalDelta += event.scrollingDeltaX
        if abs(horizontalDelta) > 34 {
            swiped = !event.phase.isEmpty
            step?(horizontalDelta < 0 ? 1 : -1)
            horizontalDelta = 0
        }
    }
    var stamp = ""
    private(set) var landscapeTime = LandscapeTime(Date())
    func refreshDate(_ date: Date) {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.dateFormat = "M月d日  EEEE"
        let now = fmt.string(from: date)
        let time = LandscapeTime(date)
        if stamp != now || time != landscapeTime {
            stamp = now
            landscapeTime = time
            if !state.compact { setNeedsDisplay(NSRect(x: 0, y: 0, width: bounds.width, height: 102)) }
        }
    }
    override func draw(_ dirtyRect: NSRect) {
        let p = theme
        let total = state.entries.count
        let remaining = state.remaining
        p.paper.withAlphaComponent(glass ? 0.46 : 1).setFill()
        bounds.fill(using: .copy)
        if state.compact {
            paintMini(p)
            return
        }
        NSGraphicsContext.saveGraphicsState()
        let transform = NSAffineTransform()
        if bounds.width < defaultWidth {
            transform.scale(by: bounds.width / defaultWidth)
        } else {
            transform.translateX(by: bounds.width - defaultWidth, yBy: 0)
        }
        transform.concat()
        let sky = NSRect(x: 0, y: 0, width: defaultWidth, height: 102)
        sky.clip()
        if glass, let ctx = NSGraphicsContext.current?.cgContext {
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            landscape(time: landscapeTime, dark: night, paper: p.paper)
            ctx.setBlendMode(.destinationOut)
            let gradient = NSGradient(starting: .black, ending: .clear)!
            gradient.draw(in: NSRect(x: 0, y: 0, width: 186, height: 102), angle: 0)
            gradient.draw(in: NSRect(x: 0, y: 90, width: defaultWidth, height: 12), angle: 270)
            ctx.endTransparencyLayer()
        } else {
            landscape(time: landscapeTime, dark: night, paper: p.paper)
        }
        NSGraphicsContext.restoreGraphicsState()
        label("待办清单", 23, .semibold, p.ink, .init(x: 21, y: 16, width: 145, height: 35))
        label(stamp, 12.5, .medium, p.detail, .init(x: 22, y: 51, width: 145, height: 22))
        roundBox(
            composeFrame, 12, focused ? p.mix(0xFFFFFF, 0x2D3F39) : p.mix(0xEFF4EF, 0x2B3935),
            stroke: focused ? p.mint.withAlphaComponent(0.64) : p.hair, width: focused ? 1.3 : 0.7)
        if total == 0 || (remaining == 0 && !state.expanded) {
            let all = total != 0
            let mid = (topOfRows + bounds.height - (all || feedback != nil ? footerHeight : 0)) / 2
            let drawPlane = mid - topOfRows > 59
            if drawPlane {
                NSGraphicsContext.saveGraphicsState()
                let t = NSAffineTransform()
                t.translateX(by: round(bounds.midX - 71), yBy: round(mid - 58))
                t.concat()
                planeArt(done: all, dark: night)
                NSGraphicsContext.restoreGraphicsState()
            }
            let shift: CGFloat = drawPlane ? 0 : -24
            label(
                all ? "全部完成了" : "还没有待办", 14, .medium, p.ink,
                .init(x: 0, y: mid + shift + 2, width: bounds.width, height: 22), align: .center)
            label(
                all ? "给自己一点休息时间吧" : "在上方输入，按回车添加", 12, .regular, p.muted,
                .init(x: 0, y: mid + shift + 26, width: bounds.width, height: 18), align: .center)
        }
        if total > 0 || feedback != nil {
            let y = bounds.height - footerHeight
            p.hair.setFill()
            NSRect(x: 18, y: y, width: bounds.width - 36, height: 0.7).fill()
            if let feedback {
                label(feedback, 12.5, .medium, p.ink, .init(x: 21, y: y, width: bounds.width - 100, height: 42))
            } else {
                if total == remaining {
                    label(
                        "已完成 0", 12, .regular, p.detail, .init(x: bounds.width - 146, y: y, width: 119, height: 42),
                        align: .right)
                }
                ring(.init(x: 21, y: y + 12, width: 18, height: 18), total, remaining, p)
                label(
                    remaining == 0 ? "全部完成" : "剩余 \(remaining) 项", 12, .medium, p.detail,
                    .init(x: 47, y: y, width: 154, height: 42))
            }
        }
    }
    override func mouseDown(with event: NSEvent) {
        if !state.compact && composeFrame.contains(convert(event.locationInWindow, from: nil)) {
            window?.makeFirstResponder(subviews.compactMap { $0 as? NSTextField }.first)
        } else {
            super.mouseDown(with: event)
        }
    }
}
