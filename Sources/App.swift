import AppKit

final class AppController: NSObject, NSApplicationDelegate, NSWindowDelegate, NSTextFieldDelegate {
    var store: ListStore!
    var state: ListState { store.state }
    let panel = Panel(
        contentRect: NSRect(x: 0, y: 0, width: defaultWidth, height: 320),
        styleMask: [.borderless, .nonactivatingPanel, .resizable],
        backing: .buffered, defer: false)
    let surface = TaskSurface()
    let effect = NSVisualEffectView()
    let board = Board()
    var preferences = WindowPreferences()
    var miniSelection: UUID?
    var days = DayLabels()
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
        prepareWindow()
        panel.delegate = self
        panel.initialFirstResponder = nil
        panel.isRestorable = false
        board.step = { [weak self] delta in self?.stepMini(delta) }
        panel.step = { [weak self] delta in
            guard let self, self.state.compact else { return false }
            self.stepMini(delta)
            return true
        }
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
        surface.trackTips(in: scroll.contentView)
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
        let defaults = preferences.defaults
        if defaults.object(forKey: "left") != nil {
            anchor = .init(x: defaults.double(forKey: "left"), y: defaults.double(forKey: "top"))
        } else {
            let rect = screen.visibleFrame
            anchor = .init(x: rect.maxX - preferences.width - 24, y: rect.maxY - 24)
        }
        if present { setupStatus() }
        refreshDates()
        Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in self?.refreshDates() }
        for event in [NSNotification.Name.NSCalendarDayChanged, NSNotification.Name.NSSystemTimeZoneDidChange] {
            NotificationCenter.default.addObserver(self, selector: #selector(clockChanged), name: event, object: nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(clockChanged), name: NSWorkspace.didWakeNotification, object: nil)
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
    @objc func clockChanged() { refreshDates() }
    func refreshDates(now: Date = Date()) {
        let updated = DayLabels(now: now)
        board.refreshDate(now)
        guard updated != days else { return }
        days = updated
        rows.forEach { $0.refreshDate(updated) }
    }
    func show() {
        screensChanged()
        panel.orderFrontRegardless()
    }
    func hide() {
        surface.dismissTip()
        if finishEdit() { panel.orderOut(nil) }
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        finishEdit() ? .terminateNow : .terminateCancel
    }
    func toggleCompact() {
        panel.makeFirstResponder(nil)
        miniSelection = nil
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
        surface.layer?.cornerRadius = mini ? 24 : 22
        headerButtons.forEach { $0.removeFromSuperview() }
        headerButtons.removeAll()
        board.page = nil
        input.isHidden = mini
        plus.isHidden = mini
        refreshInput()
        rows.removeAll()
        document.subviews.forEach { $0.removeFromSuperview() }
        footer?.removeFromSuperview()
        undoButton?.removeFromSuperview()
        footer = nil
        undoButton = nil
        scroll.isHidden = mini
        status?.button?.toolTip = "浮笺 · 剩余 \(state.remaining) 项\n点按显示或隐藏，右键打开菜单"
        if !mini {
            buildHeader()
            buildList()
        }
        layoutPanel()
    }

    private func buildHeader() {
        let rect = NSRect(x: 0, y: 13, width: 29, height: 29)
        headerButtons = [
            ActionButton(
                state.pinned ? .pin : .header, state.pinned ? "pin.fill" : "pin",
                state.pinned ? "取消置顶  ⌘P" : "悬浮置顶  ⌘P", rect, 12
            ) { [weak self] in self?.togglePin() },
            ActionButton(.header, "minus", "收成小条  ⌘M", rect, 14) { [weak self] in self?.toggleCompact() },
            ActionButton(.header, "ellipsis", "更多选项", rect, 14) { [weak self] in self?.openMenu() },
        ]
        headerButtons.forEach { board.addSubview($0) }
    }

    private func buildList() {
        let pending = state.pending
        let complete = state.completed
        let rowWidth = min(preferences.width, displayBounds.width) - 20
        func insertRows(_ items: [Entry]) {
            for item in items {
                let row = Row(item, width: rowWidth, days: days)
                row.attach(to: self)
                rows.append(row)
                document.addSubview(row)
            }
        }
        insertRows(pending)
        if state.expanded && !complete.isEmpty {
            if !pending.isEmpty { document.addSubview(DividerView()) }
            insertRows(complete)
        }
        if board.feedback != nil {
            let button = ActionButton(.undo, "", "撤销  ⌘Z", .init(x: 0, y: 0, width: 54, height: 30)) { [weak self] in
                self?.undo()
            }
            board.addSubview(button)
            undoButton = button
        } else if !complete.isEmpty {
            let title = "已完成 \(complete.count)"
            let width = max(
                92, ceil((title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 12)]).width) + 34)
            let button = ActionButton(
                .foot, state.expanded ? "chevron.up" : "chevron.down", state.expanded ? "隐藏已完成" : "显示已完成",
                .init(x: 0, y: 0, width: width, height: 30)
            ) { [weak self] in
                guard let self else { return }
                if self.change({ $0.expanded.toggle() }) && self.state.expanded {
                    self.rows.first(where: { $0.item.isDone })?.scrollToVisible()
                }
            }
            button.footerTitle = title
            board.addSubview(button)
            footer = button
        }
    }
}
extension Row {
    func scrollToVisible() { _ = scrollToVisible(bounds) }
}
