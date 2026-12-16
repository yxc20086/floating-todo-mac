import AppKit

func taskText(_ entry: Entry, _ p: Palette) -> NSAttributedString {
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineBreakMode = .byWordWrapping
    paragraph.lineSpacing = 1.5
    var detail: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 14), .paragraphStyle: paragraph,
        .foregroundColor: entry.isDone ? p.muted : p.ink,
    ]
    if entry.isDone { detail[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
    return NSAttributedString(string: entry.text, attributes: detail)
}

final class Row: Canvas {
    let item: Entry
    let textHeight: CGFloat
    let dateLine: String
    var edit: (() -> Void)?
    var menuHandler: (() -> Void)?
    var tracking: NSTrackingArea?
    var controls = [ActionButton]()
    var inside = false { didSet { updateControls() } }
    private(set) var editor: InlineTitle?
    private var editorHost: NSScrollView?
    private var editButtons = [ActionButton]()
    var titleRect: NSRect {
        NSRect(x: 44, y: floor((bounds.height - textHeight - 18) / 2), width: Self.available, height: textHeight + 1)
    }
    var dropLine = 0 { didSet { needsDisplay = true } }
    static var available: CGFloat { rowWidth - 107 }
    init(_ item: Entry, _ y: CGFloat) {
        self.item = item
        dateLine = item.dateLine
        let height = taskText(item, Palette(dark: false)).boundingRect(
            with: .init(width: Self.available, height: 1000),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        ).height
        textHeight = min(ceil(height), 62)
        super.init(frame: .init(x: 0, y: y, width: rowWidth, height: max(54, textHeight + 34)))
        if height > 62 { toolTip = item.text }
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(item.text + "，" + dateLine)
    }
    required init?(coder: NSCoder) { fatalError() }
    func attach(to app: AppController) {
        let id = item.id
        let y = floor((bounds.height - 18) / 2)
        let check = ActionButton(
            item.isDone ? .checked : .check, "", item.isDone ? "恢复待办" : "标记完成",
            .init(x: 7, y: y - 15, width: 30, height: 30)
        ) { [weak app] in app?.check(id) }
        addSubview(check)
        let more = ActionButton(.bare, "ellipsis", "更多操作", .init(x: 292, y: y - 13, width: 27, height: 26)) {
            [weak self] in self?.menuHandler?()
        }
        controls.append(more)
        if !item.isDone {
            let star = ActionButton(
                item.starred ? .starred : .star, item.starred ? "star.fill" : "star",
                item.starred ? "取消重要" : "标为重要", .init(x: 266, y: y - 13, width: 25, height: 26), 13
            ) {
                [weak app] in app?.star(id)
            }
            controls.append(star)
            let grip = ActionButton(.grip, "", "拖动排序", .init(x: 0, y: y - 15, width: 12, height: 30)) {}
            grip.dragBlock = { [weak self, weak app] event in if let self { app?.reorder(self, event) } }
            controls.append(grip)
        }
        edit = { [weak app, weak self] in if let self { app?.startEdit(self.item) } }
        menuHandler = { [weak app, weak self] in if let self { app?.openRowMenu(self) } }
        controls.forEach { addSubview($0) }
        updateControls()
    }
    func updateControls() {
        for button in controls { button.isHidden = editor != nil || (!inside && button.kind != .starred) }
        needsDisplay = true
    }
    func beginEditing(_ finish: @escaping (Bool) -> Void) -> InlineTitle {
        let rect = titleRect
        let host = NSScrollView(frame: rect)
        host.drawsBackground = false
        host.borderType = .noBorder
        host.hasVerticalScroller = false
        host.hasHorizontalScroller = false
        let field = InlineTitle(frame: host.bounds)
        field.drawsBackground = false
        field.isRichText = false
        field.importsGraphics = false
        field.isAutomaticQuoteSubstitutionEnabled = false
        field.isAutomaticDashSubstitutionEnabled = false
        field.isAutomaticTextReplacementEnabled = false
        field.isAutomaticSpellingCorrectionEnabled = false
        field.allowsUndo = true
        field.textContainerInset = .zero
        field.textContainer?.lineFragmentPadding = 0
        field.textContainer?.widthTracksTextView = true
        field.isHorizontallyResizable = false
        field.isVerticallyResizable = true
        field.minSize = host.bounds.size
        field.maxSize = NSSize(width: rect.width, height: CGFloat.greatestFiniteMagnitude)
        field.autoresizingMask = .width
        field.string = item.text
        field.font = .systemFont(ofSize: 14)
        field.textColor = theme.ink
        field.insertionPointColor = theme.mint
        field.setAccessibilityLabel("原位编辑待办")
        field.finish = finish
        host.documentView = field
        editor = field
        editorHost = host
        addSubview(host)
        let y = floor(rect.midY - 13)
        editButtons = [
            ActionButton(.bare, "xmark", "取消编辑  Esc", .init(x: 266, y: y, width: 25, height: 26), 11) { finish(false) },
            ActionButton(.submit, "checkmark", "保存修改  回车", .init(x: 293, y: y, width: 26, height: 26), 12) {
                finish(true)
            },
        ]
        editButtons.forEach { addSubview($0) }
        updateControls()
        return field
    }

    func endEditing() {
        editor?.finish = nil
        if let editor, window?.firstResponder === editor { window?.makeFirstResponder(nil) }
        editorHost?.removeFromSuperview()
        editorHost = nil
        editor = nil
        editButtons.forEach { $0.removeFromSuperview() }
        editButtons = []
        updateControls()
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        tracking = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(tracking!)
        if let w = window { inside = bounds.contains(convert(w.mouseLocationOutsideOfEventStream, from: nil)) }
    }
    override func mouseEntered(with event: NSEvent) { inside = true }
    override func mouseExited(with event: NSEvent) { inside = false }
    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { edit?() } else { window?.makeFirstResponder(nil) }
    }
    override func rightMouseDown(with event: NSEvent) { menuHandler?() }
    override func draw(_ dirtyRect: NSRect) {
        let p = theme
        if inside || editor != nil {
            roundBox(bounds.insetBy(dx: 0, dy: 1), 10, p.faint.withAlphaComponent(editor != nil ? 1 : 0.65))
        }
        let textRect = titleRect
        if editor == nil {
            taskText(item, p).draw(
                with: textRect, options: [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine])
        }
        label(
            dateLine, 11, .regular, p.detail,
            .init(x: 44, y: textRect.maxY + 1, width: Self.available, height: 16))
        if dropLine != 0 {
            roundBox(.init(x: 6, y: dropLine < 0 ? 0 : bounds.maxY - 2, width: bounds.width - 12, height: 2), 1, p.mint)
        }
    }
}
final class DividerView: Canvas {
    override func draw(_ dirtyRect: NSRect) {
        label("已完成", 11.5, .medium, theme.muted, .init(x: 14, y: 0, width: 58, height: 28))
        theme.hair.setFill()
        NSRect(x: 66, y: 14, width: 246, height: 0.6).fill()
    }
}
final class Composer: NSTextField {
    var placeholder = "添加待办…"
    var focusHandler: ((Bool) -> Void)?
    init() {
        super.init(frame: NSRect(x: 51, y: 115, width: 238, height: 22))
        isBezeled = false
        drawsBackground = false
        focusRingType = .none
        isEditable = true
        isSelectable = true
        font = .systemFont(ofSize: 14)
        usesSingleLineMode = true
        lineBreakMode = .byClipping
        (cell as? NSTextFieldCell)?.isScrollable = true
        setAccessibilityLabel("待办内容")
    }
    required init?(coder: NSCoder) { fatalError() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        if ok { focusHandler?(true) }
        return ok
    }
    func recolor() {
        let p = Palette(dark: night)
        textColor = p.ink
        placeholderAttributedString = .init(
            string: placeholder, attributes: [.foregroundColor: p.muted, .font: NSFont.systemFont(ofSize: 14)])
        (currentEditor() as? NSTextView)?.insertionPointColor = p.mint
    }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        recolor()
    }
}
