import AppKit

/// Track the whole panel, including when another app has keyboard focus.
/// Resolve the actual view under the pointer so buttons and editors keep their own behavior.
final class TaskSurface: NSView {
    private var delay: Timer?
    private var target: String?
    private var bubble: TaskTip?

    func trackTips(in clip: NSClipView) {
        window?.acceptsMouseMovedEvents = true
        addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
                owner: self, userInfo: nil))
        clip.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self, selector: #selector(didScroll), name: NSView.boundsDidChangeNotification, object: clip)
    }

    func tip(at windowPoint: NSPoint) -> String? {
        guard let parent = superview, let hit = hitTest(parent.convert(windowPoint, from: nil)) else { return nil }
        let local = hit.convert(windowPoint, from: nil)
        if let row = hit as? Row { return row.tip(at: local) }
        if let board = hit as? Board, let page = board.page, page.clipped, page.titleRect.contains(local) {
            return page.item?.text
        }
        return nil
    }

    override func mouseEntered(with event: NSEvent) { updateTip() }
    override func mouseMoved(with event: NSEvent) { updateTip() }
    override func mouseExited(with event: NSEvent) { dismissTip() }

    @objc private func didScroll() {
        dismissTip()
        updateTip()
    }

    private func updateTip() {
        guard let window, window.isVisible, NSEvent.pressedMouseButtons == 0 else { return }
        let next = tip(at: window.mouseLocationOutsideOfEventStream)
        guard next != target else { return }
        dismissTip()
        guard let next else { return }
        target = next
        delay = Timer.scheduledTimer(
            timeInterval: 0.35, target: self, selector: #selector(presentTip), userInfo: nil, repeats: false)
    }

    @objc private func presentTip() {
        guard let window, window.isVisible, let target, NSEvent.pressedMouseButtons == 0,
            tip(at: window.mouseLocationOutsideOfEventStream) == target
        else {
            dismissTip()
            return
        }
        let point = window.convertPoint(toScreen: window.mouseLocationOutsideOfEventStream)
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? window.screen else { return }
        let tip = TaskTip(text: target, near: point, visible: screen.visibleFrame, dark: night)
        bubble = tip
        window.addChildWindow(tip, ordered: .above)
    }

    func dismissTip() {
        delay?.invalidate()
        delay = nil
        target = nil
        if let bubble {
            bubble.parent?.removeChildWindow(bubble)
            bubble.orderOut(nil)
            self.bubble = nil
        }
    }
}

final class TaskTip: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(text: String, near point: NSPoint, visible: NSRect, dark: Bool) {
        let area = visible.insetBy(dx: 6, dy: 6)
        let p = Palette(dark: dark)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 2
        paragraph.lineBreakMode = .byWordWrapping
        let title = NSAttributedString(
            string: text,
            attributes: [
                .font: NSFont.systemFont(ofSize: 13), .foregroundColor: p.ink, .paragraphStyle: paragraph,
            ])
        let options: NSString.DrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
        var width = min(360, area.width - 24, ceil(title.size().width) + 1)
        func height() -> CGFloat {
            ceil(
                title.boundingRect(with: NSSize(width: width, height: .greatestFiniteMagnitude), options: options)
                    .height) + 16
        }
        var h = height()
        let room = max(point.y - area.minY - 22, area.maxY - point.y - 12)
        while h > room && width < area.width - 24 {
            width = min(width * 1.5, area.width - 24)
            h = height()
        }
        h = min(h, area.height)
        let w = width + 24
        let x = min(max(point.x - 12, area.minX), area.maxX - w)
        let below = point.y - 22 - h
        let y = below >= area.minY ? below : min(point.y + 12, area.maxY - h)
        super.init(
            contentRect: NSRect(x: x, y: y, width: w, height: h),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        animationBehavior = .none
        collectionBehavior = [.ignoresCycle, .fullScreenAuxiliary]
        contentView = TipBody(frame: NSRect(x: 0, y: 0, width: w, height: h), text: title, palette: p)
    }

    private final class TipBody: Canvas {
        let text: NSAttributedString
        let palette: Palette
        init(frame: NSRect, text: NSAttributedString, palette: Palette) {
            self.text = text
            self.palette = palette
            super.init(frame: frame)
            setAccessibilityLabel(text.string)
        }
        required init?(coder: NSCoder) { fatalError() }
        override func draw(_ dirtyRect: NSRect) {
            roundBox(bounds.insetBy(dx: 0.5, dy: 0.5), 9, palette.paper, stroke: palette.hair)
            text.draw(with: bounds.insetBy(dx: 12, dy: 8), options: [.usesLineFragmentOrigin, .usesFontLeading])
        }
    }
}
