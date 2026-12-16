import AppKit

/// A row-local editor with an independent undo stack. The composer never receives the edited title.
final class InlineTitle: NSTextView {
    var finish: ((Bool) -> Void)?
    private let textUndo = UndoManager()
    override var undoManager: UndoManager? { textUndo }
    override var needsPanelToBecomeKey: Bool { true }
    override func insertNewline(_ sender: Any?) { finish?(true) }
    override func insertTab(_ sender: Any?) { finish?(true) }
    override func cancelOperation(_ sender: Any?) { finish?(false) }
    override func resignFirstResponder() -> Bool {
        let result = super.resignFirstResponder()
        if result && finish != nil {
            // Wait until AppKit has transferred focus before the row may be rebuilt.
            DispatchQueue.main.async { [weak self] in
                guard let self, self.window?.firstResponder !== self else { return }
                self.finish?(true)
            }
        }
        return result
    }
}
