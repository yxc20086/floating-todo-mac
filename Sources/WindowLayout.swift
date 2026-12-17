import AppKit

let minimumBoard = NSSize(width: 300, height: 260)
let defaultWidth: CGFloat = 348
let miniHeight: CGFloat = 48

/// Size/appearance settings belong to this Mac and stay separate from the user's task file.
struct WindowPreferences {
    let defaults: UserDefaults
    init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }

    var width: CGFloat {
        get { max(minimumBoard.width, (defaults.object(forKey: "boardWidth") as? CGFloat) ?? defaultWidth) }
        nonmutating set { defaults.set(max(newValue, minimumBoard.width), forKey: "boardWidth") }
    }
    var height: CGFloat? {
        get { (defaults.object(forKey: "boardHeight") as? CGFloat).map { max($0, minimumBoard.height) } }
        nonmutating set { defaults.set(newValue, forKey: "boardHeight") }
    }
    var opacity: CGFloat {
        get { min(1, max(0.35, (defaults.object(forKey: "opacity") as? CGFloat) ?? 1)) }
        nonmutating set { defaults.set(min(1, max(0.35, newValue)), forKey: "opacity") }
    }
    var glass: Bool {
        get { defaults.bool(forKey: "frostedGlass") }
        nonmutating set { defaults.set(newValue, forKey: "frostedGlass") }
    }
}

extension AppController {
    func prepareWindow() {
        panel.contentView = surface
        surface.wantsLayer = true
        surface.layer?.masksToBounds = true
        surface.layer?.cornerCurve = .continuous
        surface.layer?.borderWidth = 0.7
        surface.layer?.borderColor = color(0x829088, 0.23).cgColor
        effect.material = .underWindowBackground
        effect.blendingMode = .behindWindow
        effect.state = .active
        for view in [effect, board] as [NSView] {
            view.frame = surface.bounds
            view.autoresizingMask = [.width, .height]
            surface.addSubview(view)
        }
        board.wantsLayer = true
        board.layerContentsRedrawPolicy = .onSetNeedsDisplay
        let handle = ResizeHandle(
            frame: .init(x: board.bounds.maxX - 23, y: board.bounds.maxY - 23, width: 21, height: 21))
        handle.autoresizingMask = [.minXMargin, .minYMargin]
        handle.toolTip = "拖动调整窗口大小，双击恢复默认"
        handle.reset = { [weak self] in self?.resetSize() }
        board.addSubview(handle)
        applyAppearance()
    }

    func applyAppearance() {
        panel.alphaValue = preferences.opacity
        effect.isHidden = !preferences.glass
        board.glass = preferences.glass
        board.needsDisplay = true
    }

    var displayBounds: NSRect {
        let right = NSPoint(x: anchor.x + preferences.width - 2, y: anchor.y - 2)
        return
            (NSScreen.screens.first { $0.frame.contains(right) }
            ?? NSScreen.screens.first { $0.frame.contains(anchor) } ?? screen).visibleFrame
    }

    func updateAnchor() {
        let frame = panel.frame
        anchor = .init(x: frame.maxX - preferences.width, y: frame.maxY)
        preferences.defaults.set(anchor.x, forKey: "left")
        preferences.defaults.set(anchor.y, forKey: "top")
    }
    func windowDidMove(_ notification: Notification) {
        if !positioning && panel.isVisible && !panel.inLiveResize { updateAnchor() }
    }
    func windowDidResize(_ notification: Notification) {
        guard !positioning, store != nil, !state.compact, panel.frame.width >= minimumBoard.width else { return }
        layoutList(width: panel.frame.width, height: panel.frame.height)
        if !panel.inLiveResize { rememberSize() }
    }
    func windowDidEndLiveResize(_ notification: Notification) {
        if !positioning && !state.compact { rememberSize() }
    }
    func rememberSize() {
        preferences.width = panel.frame.width
        preferences.height = panel.frame.height
        updateAnchor()
    }
    func resetSize() {
        let right = anchor.x + preferences.width
        preferences.width = defaultWidth
        preferences.height = nil
        anchor.x = right - defaultWidth
        layoutPanel()
        updateAnchor()
    }

    @objc func screensChanged() { if store != nil { layoutPanel() } }

    func layoutPanel() {
        let screenArea = displayBounds
        let expandedWidth = min(preferences.width, screenArea.width)
        let size: NSSize
        positioning = true
        defer { positioning = false }
        board.subviews.first(where: { $0 is ResizeHandle })?.isHidden = state.compact
        if state.compact {
            size = .init(width: min(expandedWidth, 460), height: miniHeight)
            panel.minSize = size
            panel.maxSize = size
            layoutMini(width: size.width)
        } else {
            panel.maxSize = NSSize(width: 100000, height: 100000)
            panel.minSize = minimumBoard
            let height = layoutList(width: expandedWidth, height: preferences.height.map { min($0, screenArea.height) })
            size = .init(width: expandedWidth, height: height)
        }
        let wanted = NSRect(
            x: anchor.x + preferences.width - size.width, y: anchor.y - size.height,
            width: size.width, height: size.height)
        let overlap = NSScreen.screens.map { $0.visibleFrame.intersection(wanted) }.filter { !$0.isNull }
        let spansDisplays =
            overlap.count > 1
            && overlap.reduce(CGFloat.zero) { $0 + $1.width * $1.height } >= size.width * size.height - 1
        let x = max(screenArea.minX, min(screenArea.maxX - size.width, wanted.minX))
        let y = max(screenArea.minY, min(screenArea.maxY - size.height, wanted.minY))
        let frame = spansDisplays ? wanted : NSRect(origin: .init(x: x, y: y), size: size)
        if frame != panel.frame {
            panel.setFrame(frame, display: true)
            panel.invalidateShadow()
        }
        board.needsDisplay = true
    }

    /// Reflow existing views during a native resize without replacing the active text editor.
    @discardableResult func layoutList(width: CGFloat, height: CGFloat?) -> CGFloat {
        surface.dismissTip()
        let rowWidth = width - 20
        let centerY = board.composeFrame.midY
        plus.frame = NSRect(x: 20, y: centerY - 15.5, width: 31, height: 31)
        // A borderless field top-aligns text. Center the 14 pt font's single line, including CJK glyphs.
        let lineHeight = max(18, input.intrinsicContentSize.height)
        input.frame = NSRect(x: plus.frame.maxX, y: centerY - lineHeight / 2, width: width - 110, height: lineHeight)
        submit.frame = NSRect(x: width - 52, y: centerY - 14.5, width: 29, height: 29)
        for (index, button) in headerButtons.enumerated() {
            button.frame.origin.x = width - 114 + CGFloat(index * 35)
        }
        var y: CGFloat = 0
        for view in document.subviews {
            if let row = view as? Row {
                row.place(width: rowWidth, y: y)
            } else if view is DividerView {
                view.frame = .init(x: 0, y: y, width: rowWidth, height: 28)
                view.needsDisplay = true
            }
            y += view.frame.height
        }
        let bottom: CGFloat = !state.entries.isEmpty || board.feedback != nil ? footerHeight : 0
        let natural = topOfRows + (y == 0 ? 155 : min(293, y + 9)) + bottom
        let total = max(minimumBoard.height, height ?? natural)
        let h = total - topOfRows - bottom
        let offset = scroll.contentView.bounds.minY
        scroll.isHidden = rows.isEmpty
        scroll.frame = NSRect(x: 10, y: topOfRows, width: rowWidth, height: h)
        document.frame = NSRect(x: 0, y: 0, width: rowWidth, height: max(h, y + 6))
        scroll.contentView.scroll(to: .init(x: 0, y: max(0, min(offset, document.frame.height - h))))
        scroll.reflectScrolledClipView(scroll.contentView)
        for button in [footer, undoButton].compactMap({ $0 }) {
            button.setFrameOrigin(.init(x: width - button.frame.width - 20, y: total - 38))
        }
        board.needsDisplay = true
        return total
    }
}

/// The system handles the outer edges. This larger target sits inside the rounded corner.
final class ResizeHandle: Canvas {
    var reset: (() -> Void)?
    override func draw(_ dirtyRect: NSRect) {
        for offset: CGFloat in [0, 4] {
            let line = linePath(5 + offset, 15)
            line.line(to: .init(x: 15, y: 5 + offset))
            paint(line, theme.detail.withAlphaComponent(0.42), 1.2)
        }
    }
    override func resetCursorRects() {
        if #available(macOS 15.0, *) {
            addCursorRect(bounds, cursor: .frameResize(position: .bottomRight, directions: .all))
        } else {
            addCursorRect(bounds, cursor: .crosshair)
        }
    }
    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            reset?()
            return
        }
        guard let window else { return }
        let original = window.frame
        let start = window.convertPoint(toScreen: event.locationInWindow)
        let visible = window.screen?.visibleFrame ?? original
        let maxWidth = max(original.width, visible.maxX - original.minX)
        let maxHeight = max(original.height, original.maxY - visible.minY)
        while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if next.type == .leftMouseUp { break }
            let now = window.convertPoint(toScreen: next.locationInWindow)
            let w = min(maxWidth, max(minimumBoard.width, original.width + now.x - start.x))
            let h = min(maxHeight, max(minimumBoard.height, original.height - now.y + start.y))
            window.setFrame(NSRect(x: original.minX, y: original.maxY - h, width: w, height: h), display: true)
        }
    }
}
