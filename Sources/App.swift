import AppKit

final class AppController: NSObject, NSApplicationDelegate, NSWindowDelegate, NSTextFieldDelegate {
    var store: ListStore!
    var state: ListState { store.state }
    let panel = Panel(
        contentRect: NSRect(x: 0, y: 0, width: boardWidth, height: 320), styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered, defer: false)
    let board = Board()
    let input = Composer()
    let scroll = NSScrollView()
    let document = Canvas()
    var status: NSStatusItem!
    weak var editingRow: Row?
    var submit: ActionButton!
    var plus: ActionButton!
    var footer: ActionButton?
    var undoButton: ActionButton?
    var toast: Timer?
    var anchor = NSPoint.zero
    var isInteractive = false
    var positioning = false
    var rows = [Row]()
    var headerButtons = [ActionButton]()
    var screen: NSScreen { NSScreen.main ?? NSScreen.screens[0] }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let file = support.appendingPathComponent(Bundle.main.bundleIdentifier!).appendingPathComponent("tasks.json")
        do { try prepare(file: file, present: true) } catch {
            report(error, loading: true)
            NSApp.terminate(nil)
            return
        }
    }
    func prepare(file: URL, present: Bool) throws {
        isInteractive = present
        store = try ListStore(file: file)
        panel.title = "浮笺"
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.isReleasedWhenClosed = false
        panel.hasShadow = true
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = board
        panel.delegate = self
        panel.initialFirstResponder = nil
        panel.isRestorable = false
        board.wantsLayer = true
        board.layer?.masksToBounds = true
        board.layer?.cornerCurve = .continuous
        board.layer?.borderWidth = 0.7
        board.layer?.borderColor = color(0x829088, 0.23).cgColor
        board.toggleSize = { [weak self] in self?.toggleCompact() }
        board.menuHandler = { [weak self] in self?.openMenu() }
        panel.keys = { [weak self] key in
            guard let self else { return false }
            switch key {
            case "n": self.newEntry()
            case "q": NSApp.terminate(nil)
            case "w": self.hide()
            case "m": self.toggleCompact()
            case "p": self.togglePin()
            case "z": self.undo()
            default: return false
            }
            return true
        }
        panel.commandPaste = { [weak self] in
            guard let self, self.input.currentEditor() != nil, self.input.stringValue.isEmpty,
                let value = NSPasteboard.general.string(forType: .string),
                value.split(whereSeparator: { $0.isNewline }).count > 1
            else { return false }
            // Keep the pasted draft editable. Return confirms the whole group.
            self.input.stringValue = value
            self.input.currentEditor()?.selectedRange = NSRange(location: (value as NSString).length, length: 0)
            self.refreshInput()
            return true
        }
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.autohidesScrollers = true
        scroll.hasHorizontalScroller = false
        scroll.documentView = document
        board.addSubview(scroll)
        board.addSubview(input)
        input.delegate = self
        input.focusHandler = { [weak self] focus in
            self?.board.focused = focus
            self?.input.recolor()
        }
        plus = ActionButton(.add, "plus", "新建待办  ⌘N", .init(x: 20, y: 110, width: 31, height: 31), 15) { [weak self] in
            guard let self else { return }
            if self.input.stringValue.isEmpty {
                self.focusInput()
            } else {
                self.submitInput()
            }
        }
        submit = ActionButton(.submit, "return", "按回车保存", .init(x: 296, y: 111, width: 29, height: 29), 12) {
            [weak self] in self?.submitInput()
        }
        board.addSubview(plus)
        board.addSubview(submit)
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "left") != nil {
            anchor = .init(x: defaults.double(forKey: "left"), y: defaults.double(forKey: "top"))
        } else {
            let rect = screen.visibleFrame
            anchor = .init(x: rect.maxX - boardWidth - 24, y: rect.maxY - 24)
        }
        if present { setupStatus() }
        board.refreshDate()
        Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in self?.board.refreshDate() }
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification,
            object: nil)
        render()
        if present { panel.orderFrontRegardless() }
    }
    func report(_ error: Error, loading: Bool = false) {
        let a = NSAlert()
        a.alertStyle = .warning
        a.messageText = loading ? "无法读取清单，已保留原文件" : "无法保存清单，本次修改未生效"
        a.informativeText = error.localizedDescription
        a.addButton(withTitle: "好")
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if store != nil { show() }
        return true
    }
    func windowDidMove(_ notification: Notification) {
        guard !positioning && panel.isVisible else { return }
        let frame = panel.frame
        let dx = state.compact ? (boardWidth - miniWidth) : 0
        anchor = NSPoint(x: frame.minX - dx, y: frame.maxY)
        UserDefaults.standard.set(anchor.x, forKey: "left")
        UserDefaults.standard.set(anchor.y, forKey: "top")
    }
    @objc func screensChanged() { if store != nil { fit(panel.frame.size) } }
    func fit(_ size: NSSize) {
        positioning = true
        defer { positioning = false }
        let right = NSPoint(x: anchor.x + boardWidth - 2, y: anchor.y - 2)
        let useScreen =
            NSScreen.screens.first { $0.frame.contains(right) } ?? NSScreen.screens.first { $0.frame.contains(anchor) }
            ?? screen
        let visible = useScreen.visibleFrame
        let wanted = NSRect(
            x: anchor.x + boardWidth - size.width, y: anchor.y - size.height, width: size.width, height: size.height)
        let overlap = NSScreen.screens.map { $0.visibleFrame.intersection(wanted) }.filter { !$0.isNull }
        // Respect a position the user chose across two neighbouring displays.
        let spansDisplays =
            overlap.count > 1
            && overlap.reduce(CGFloat.zero) { $0 + $1.width * $1.height } >= size.width * size.height - 1
        let upperX = visible.maxX - size.width
        let x = max(visible.minX, min(upperX, anchor.x + boardWidth - size.width))
        let y = max(visible.minY, min(visible.maxY - size.height, anchor.y - size.height))
        let frame = spansDisplays ? wanted : NSRect(origin: .init(x: x, y: y), size: size)
        if frame != panel.frame {
            panel.setFrame(frame, display: true)
            panel.invalidateShadow()
        }
    }
    func show() {
        screensChanged()
        panel.orderFrontRegardless()
    }
    func hide() { if finishEdit() { panel.orderOut(nil) } }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        finishEdit() ? .terminateNow : .terminateCancel
    }
    func toggleCompact() {
        panel.makeFirstResponder(nil)
        change { $0.compact.toggle() }
    }
    func togglePin() { change { $0.pinned.toggle() } }
    @discardableResult func change(_ edit: (inout ListState) -> Void) -> Bool {
        guard finishEdit() else { return false }
        do { try store.change(edit) } catch {
            report(error)
            return false
        }
        clearToast()
        render()
        return true
    }
    func render() {
        panel.level = state.pinned ? .floating : .normal
        switch state.theme {
        case "light": panel.appearance = NSAppearance(named: .aqua)
        case "dark": panel.appearance = NSAppearance(named: .darkAqua)
        default: panel.appearance = nil
        }
        board.state = state
        let mini = state.compact
        board.layer?.cornerRadius = mini ? 24 : 22
        headerButtons.forEach { $0.removeFromSuperview() }
        headerButtons = []
        if mini {
            headerButtons.append(
                ActionButton(.bare, "plus", "添加待办", .init(x: 119, y: 9, width: 28, height: 30), 14) { [weak self] in
                    self?.newEntry()
                })
        } else {
            headerButtons.append(
                ActionButton(
                    state.pinned ? .pin : .header, state.pinned ? "pin.fill" : "pin",
                    state.pinned ? "取消置顶  ⌘P" : "悬浮置顶  ⌘P", .init(x: 234, y: 13, width: 29, height: 29), 12
                ) { [weak self] in self?.togglePin() })
        }
        headerButtons.append(
            ActionButton(
                mini ? .bare : .header, mini ? "arrow.up.left.and.arrow.down.right" : "minus",
                mini ? "展开清单  ⌘M" : "收成小条  ⌘M", .init(x: mini ? 147 : 269, y: mini ? 9 : 13, width: 29, height: 29),
                mini ? 12 : 14
            ) { [weak self] in self?.toggleCompact() })
        headerButtons.append(
            ActionButton(
                mini ? .bare : .header, "ellipsis", "更多选项",
                .init(x: mini ? 175 : 304, y: mini ? 9 : 13, width: 29, height: 29), 14
            ) { [weak self] in self?.openMenu() })
        headerButtons.forEach { board.addSubview($0) }
        input.isHidden = mini
        plus.isHidden = mini
        refreshInput()
        rows.removeAll()
        document.subviews.forEach { $0.removeFromSuperview() }
        let pending = state.pending
        let complete = state.completed
        var y: CGFloat = 0
        func insertRows(_ items: [Entry]) {
            for item in items {
                let row = Row(item, y)
                row.attach(to: self)
                rows.append(row)
                document.addSubview(row)
                y += row.frame.height
            }
        }
        insertRows(pending)
        if state.expanded && !complete.isEmpty {
            if !pending.isEmpty {
                document.addSubview(DividerView(frame: NSRect(x: 0, y: y, width: rowWidth, height: 28)))
                y += 28
            }
            insertRows(complete)
        }
        let empty = y == 0
        let h = empty ? 155 : min(293, y + 9)
        let foot = !state.entries.isEmpty || board.feedback != nil
        let height = mini ? 48 : topOfRows + h + (foot ? footerHeight : 0)
        scroll.isHidden = mini || empty
        let offset = scroll.contentView.bounds.minY
        document.frame = NSRect(x: 0, y: 0, width: rowWidth, height: max(h, y + 6))
        scroll.frame = NSRect(x: 10, y: topOfRows, width: rowWidth, height: h)
        scroll.contentView.scroll(to: .init(x: 0, y: max(0, min(offset, document.frame.height - h))))
        scroll.reflectScrolledClipView(scroll.contentView)
        footer?.removeFromSuperview()
        undoButton?.removeFromSuperview()
        footer = nil
        undoButton = nil
        if !mini && foot {
            if board.feedback != nil {
                undoButton = ActionButton(.undo, "", "撤销  ⌘Z", .init(x: 280, y: height - 38, width: 54, height: 30)) {
                    [weak self] in self?.undo()
                }
                board.addSubview(undoButton!)
            } else if !complete.isEmpty {
                let title = "已完成 \(complete.count)"
                let width = max(
                    92,
                    ceil((title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 12)]).width) + 34)
                footer = ActionButton(
                    .foot, state.expanded ? "chevron.up" : "chevron.down", state.expanded ? "隐藏已完成" : "显示已完成",
                    .init(x: boardWidth - 14 - width, y: height - 38, width: width, height: 30)
                ) { [weak self] in
                    guard let self else { return }
                    if self.change({ $0.expanded.toggle() }) {
                        if self.state.expanded { self.rows.first(where: { $0.item.isDone })?.scrollToVisible() }
                    }
                }
                footer?.footerTitle = title
                board.addSubview(footer!)
            }
        }
        fit(.init(width: mini ? miniWidth : boardWidth, height: height))
        board.needsDisplay = true
        status?.button?.toolTip = "浮笺 · 剩余 \(pending.count) 项\n点按显示或隐藏，右键打开菜单"
    }
}
extension Row {
    func scrollToVisible() { _ = scrollToVisible(bounds) }
}
