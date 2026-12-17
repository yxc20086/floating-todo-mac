import AppKit

final class MenuAction: NSMenuItem {
    var handler: (() -> Void)?
    init(_ name: String, _ image: String?, _ on: Bool, _ enabled: Bool, _ block: @escaping () -> Void) {
        super.init(title: name, action: #selector(run), keyEquivalent: "")
        handler = block
        target = self
        state = on ? .on : .off
        if let image { self.image = NSImage(systemSymbolName: image, accessibilityDescription: nil) }
        isEnabled = enabled
    }
    required init(coder: NSCoder) { fatalError() }
    @objc func run() { handler?() }
}
extension NSMenu {
    func add(
        _ name: String, _ image: String? = nil, on: Bool = false, enabled: Bool = true, _ handle: @escaping () -> Void
    ) {
        addItem(MenuAction(name, image, on, enabled, handle))
    }
    func divider() { addItem(.separator()) }
}
extension AppController {
    func setupStatus() {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let btn = status.button else { return }
        btn.image = NSImage(systemSymbolName: "checkmark.square", accessibilityDescription: "浮笺")?
            .withSymbolConfiguration(.init(pointSize: 15, weight: .medium))
        btn.image?.isTemplate = true
        btn.target = self
        btn.action = #selector(statusTapped)
        btn.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }
    @objc func statusTapped() {
        if NSApp.currentEvent?.type == .rightMouseUp || NSApp.currentEvent?.modifierFlags.contains(.control) == true {
            openMenu(status.button)
        } else if panel.isVisible && panel.occlusionState.contains(.visible) {
            hide()
        } else {
            show()
        }
    }
    func openMenu(_ source: NSView? = nil) {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.add("添加待办", "plus") { [weak self] in self?.newEntry() }
        menu.add("撤销上一步", "arrow.uturn.backward", enabled: !store.history.isEmpty) { [weak self] in self?.undo() }
        if !state.completed.isEmpty {
            menu.add("清除已完成（\(state.completed.count)）", "trash") { [weak self] in self?.clearCompleted() }
        }
        menu.divider()
        menu.add("悬浮置顶", on: state.pinned) { [weak self] in self?.togglePin() }
        LoginItem.addOption(to: menu)
        menu.add(state.compact ? "展开清单" : "收成小条", state.compact ? "rectangle.expand.vertical" : "minus") {
            [weak self] in self?.toggleCompact()
        }
        let sub = NSMenu()
        let parent = NSMenuItem(title: "外观", action: nil, keyEquivalent: "")
        parent.image = NSImage(systemSymbolName: "circle.lefthalf.filled", accessibilityDescription: nil)
        for (title, style) in [("跟随系统", "system"), ("浅色", "light"), ("深色", "dark")] {
            sub.add(title, on: state.theme == style) { [weak self] in self?.change { $0.theme = style } }
        }
        sub.divider()
        sub.add("磨砂玻璃", on: preferences.glass) { [weak self] in
            guard let self else { return }
            self.preferences.glass.toggle()
            self.applyAppearance()
        }
        parent.submenu = sub
        menu.addItem(parent)
        let alpha = NSMenuItem()
        alpha.view = OpacityControl(value: preferences.opacity) { [weak self] value in
            guard let self else { return }
            self.preferences.opacity = value
            self.applyAppearance()
        }
        menu.addItem(alpha)
        menu.add(
            "恢复默认大小", "arrow.counterclockwise", enabled: preferences.width != defaultWidth || preferences.height != nil
        ) {
            [weak self] in self?.resetSize()
        }
        menu.add("移到当前屏幕右上角", "arrow.up.right") { [weak self] in
            guard let self else { return }
            let view = (NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? self.screen).visibleFrame
            self.anchor = .init(x: view.maxX - self.preferences.width - 24, y: view.maxY - 24)
            self.show()
            self.windowDidMove(Notification(name: NSWindow.didMoveNotification))
        }
        menu.divider()
        let visible = panel.isVisible
        menu.add(visible ? "隐藏清单" : "显示清单", visible ? "eye.slash" : "eye") { [weak self] in
            if visible { self?.hide() } else { self?.show() }
        }
        menu.add("退出浮笺", "power") { NSApp.terminate(nil) }
        guard let from = source ?? headerButtons.last else { return }
        menu.popUp(
            positioning: nil, at: .init(x: source == nil ? -135 : 0, y: from.isFlipped ? from.bounds.height + 4 : -4),
            in: from)
    }
    func openRowMenu(_ row: Row) {
        let menu = NSMenu()
        let item = row.item
        menu.add("编辑", "pencil") { [weak self] in self?.startEdit(item) }
        menu.add(item.isDone ? "恢复待办" : "标记完成", "checkmark.circle") { [weak self] in self?.check(item.id) }
        if !item.isDone {
            menu.add(item.starred ? "取消重要" : "标为重要", item.starred ? "star.slash" : "star") { [weak self] in
                self?.star(item.id)
            }
        }
        menu.add("复制内容", "doc.on.doc") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(item.text, forType: .string)
        }
        menu.divider()
        menu.add("删除", "trash") { [weak self] in self?.remove(item.id) }
        menu.popUp(positioning: nil, at: .init(x: row.bounds.width - 133, y: row.bounds.midY + 8), in: row)
    }
}

final class OpacityControl: NSView {
    let slider: NSSlider
    let percent = NSTextField(labelWithString: "")
    let changed: (CGFloat) -> Void

    init(value: CGFloat, changed: @escaping (CGFloat) -> Void) {
        self.changed = changed
        slider = NSSlider(value: round(value * 100), minValue: 35, maxValue: 100, target: nil, action: nil)
        super.init(frame: .init(x: 0, y: 0, width: 225, height: 54))
        let title = NSTextField(labelWithString: "窗口不透明度")
        title.frame = .init(x: 18, y: 29, width: 130, height: 18)
        title.font = .systemFont(ofSize: 13)
        addSubview(title)
        percent.frame = .init(x: 153, y: 29, width: 54, height: 18)
        percent.alignment = .right
        percent.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        percent.textColor = .secondaryLabelColor
        addSubview(percent)
        slider.frame = .init(x: 16, y: 5, width: 193, height: 21)
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(slide)
        slider.setAccessibilityLabel("窗口不透明度")
        addSubview(slider)
        percent.stringValue = "\(slider.integerValue)%"
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc func slide() {
        let n = Int(slider.doubleValue.rounded())
        percent.stringValue = "\(n)%"
        changed(CGFloat(n) / 100)
    }
}
