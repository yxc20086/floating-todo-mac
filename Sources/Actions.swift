import AppKit

extension AppController {
    func newEntry() {
        guard finishEdit() else { return }
        if state.compact { toggleCompact() }
        if isInteractive { show() }
        focusInput()
    }
    func focusInput() {
        guard isInteractive else { return }
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(input)
        input.recolor()
        board.focused = true
    }
    func refreshInput() {
        input.recolor()
        submit.isHidden = state.compact || input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    func controlTextDidChange(_ obj: Notification) { refreshInput() }
    func controlTextDidEndEditing(_ obj: Notification) { board.focused = false }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        switch commandSelector {
        case #selector(NSResponder.insertNewline(_:)):
            submitInput()
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            input.stringValue = ""
            refreshInput()
            panel.makeFirstResponder(nil)
            return true
        default: return false
        }
    }
    func startEdit(_ item: Entry) {
        guard !state.compact, finishEdit() else { return }
        if board.feedback != nil {
            clearToast()
            render()
        }
        guard let row = rows.first(where: { $0.item.id == item.id }) else { return }
        editingRow = row
        row.scrollToVisible()
        let editor = row.beginEditing { [weak self, weak row] save in
            guard let self, let row, self.editingRow === row else { return }
            self.finishEdit(save: save)
        }
        if isInteractive {
            panel.makeKeyAndOrderFront(nil)
            panel.makeFirstResponder(editor)
        }
        editor.selectAll(nil)
    }

    @discardableResult func finishEdit(save: Bool = true) -> Bool {
        guard let row = editingRow, let editor = row.editor else { return true }
        let value = editor.string.components(separatedBy: .newlines).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let changed = save && !value.isEmpty && value != row.item.text
        if changed {
            do {
                try store.change { $0.update(row.item.id) { $0.text = value } }
            } catch {
                report(error)
                return false
            }
        }
        editingRow = nil
        row.endEditing()
        if changed {
            render()
            rows.first(where: { $0.item.id == row.item.id })?.scrollToVisible()
        }
        return true
    }

    func submitInput() {
        let value = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            focusInput()
            return
        }
        guard change({ $0.add(value) }) else { return }
        input.stringValue = ""
        refreshInput()
        rows.last(where: { !$0.item.isDone })?.scrollToVisible()
        focusInput()
    }
    func check(_ id: UUID) {
        if change({ $0.update(id) { $0.doneAt = $0.isDone ? nil : Date() } }) {
            if let row = rows.first(where: { $0.item.id == id && !$0.item.isDone }) { row.scrollToVisible() }
        }
    }
    func star(_ id: UUID) {
        if change({ $0.update(id) { $0.starred.toggle() } }) {
            rows.first(where: { $0.item.id == id })?.scrollToVisible()
        }
    }
    func remove(_ id: UUID) {
        if change({ $0.entries.removeAll { $0.id == id } }) { feedback("已删除 1 项待办") }
    }
    func clearCompleted() {
        let n = state.completed.count
        guard n > 0 else { return }
        if change({ $0.entries.removeAll(where: \.isDone) }) { feedback("已清除 \(n) 项已完成待办") }
    }
    func feedback(_ message: String) {
        board.feedback = message
        toast = Timer.scheduledTimer(withTimeInterval: 5, repeats: false) { [weak self] _ in
            self?.clearToast()
            self?.render()
        }
        render()
    }
    func clearToast() {
        toast?.invalidate()
        toast = nil
        board.feedback = nil
    }
    func undo() {
        guard finishEdit() else { return }
        guard !store.history.isEmpty else {
            NSSound.beep()
            return
        }
        do {
            try store.undo()
            clearToast()
            render()
        } catch { report(error) }
    }
    func reorder(_ row: Row, _ start: NSEvent) {
        let group = rows.filter { !$0.item.isDone && $0.item.starred == row.item.starred }
        guard group.count > 1 else { return }
        let candidates = group.filter { $0 !== row }
        var marker: Row?
        var target: UUID?
        var moved = false
        NSCursor.closedHand.push()
        defer { NSCursor.pop() }
        while let event = panel.nextEvent(matching: [.leftMouseDragged, .leftMouseUp, .keyDown]) {
            if event.type == .keyDown {
                if event.keyCode == 53 {
                    moved = false
                    break
                }
                continue
            }
            if event.type == .leftMouseUp { break }
            if !moved && abs(event.locationInWindow.y - start.locationInWindow.y) < 3 { continue }
            moved = true
            _ = document.autoscroll(with: event)
            let pos = document.convert(event.locationInWindow, from: nil).y
            marker?.dropLine = 0
            let next = candidates.first { pos < $0.frame.midY }
            target = next?.item.id
            marker = next ?? candidates.last
            marker?.dropLine = next == nil ? 1 : -1
        }
        marker?.dropLine = 0
        if moved { change { $0.move(row.item.id, before: target) } }
    }
}
