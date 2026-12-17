import AppKit

/// One pending task at a time. Reuse the order and completion action of the expanded list.
struct MiniPage {
    static let titleSize: CGFloat = 13.5
    let item: Entry?
    let index: Int
    let count: Int
    let counter: String
    let counterWidth: CGFloat
    let titleRect: NSRect
    let clipped: Bool
    init(pending: [Entry], selected: UUID?, width: CGFloat) {
        let i = pending.firstIndex(where: { $0.id == selected }) ?? 0
        index = i
        item = pending.isEmpty ? nil : pending[i]
        count = pending.count
        counter = pending.isEmpty ? "" : "\(i + 1)/\(pending.count)"
        let sample = "\(pending.count)/\(pending.count)"
        counterWidth = max(
            32,
            ceil(
                (sample as NSString).size(withAttributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
                ]).width) + 6)
        let arrows: CGFloat = count > 1 ? 48 : 0
        let starX = width - 69 - counterWidth - arrows - 27
        titleRect = NSRect(x: 44, y: 0, width: max(20, starX - 44), height: miniHeight)
        let font = NSFont.systemFont(ofSize: Self.titleSize, weight: .medium)
        clipped = ((item?.text ?? "") as NSString).size(withAttributes: [.font: font]).width > titleRect.width
    }
}

extension AppController {
    func stepMini(_ step: Int) {
        let pending = state.pending
        guard state.compact, pending.count > 1, let page = board.page else { return }
        miniSelection = pending[(page.index + step + pending.count) % pending.count].id
        layoutMini(width: panel.frame.width)
    }

    func completeMini() {
        guard state.compact, let page = board.page, let item = page.item else { return }
        let pending = state.pending
        guard pending.indices.contains(page.index), pending[page.index].id == item.id else { return }
        miniSelection = pending.count > 1 ? pending[(page.index + 1) % pending.count].id : nil
        if !change({ $0.update(item.id) { $0.doneAt = Date() } }) { miniSelection = item.id }
    }

    func layoutMini(width: CGFloat) {
        surface.dismissTip()
        headerButtons.forEach { $0.removeFromSuperview() }
        headerButtons.removeAll()
        let page = MiniPage(pending: state.pending, selected: miniSelection, width: width)
        board.page = page
        miniSelection = page.item?.id
        func add(
            _ type: ActionButton.Kind, _ symbol: String, _ hint: String, _ x: CGFloat, _ w: CGFloat, _ size: CGFloat,
            _ block: @escaping () -> Void
        ) {
            let button = ActionButton(type, symbol, hint, .init(x: x, y: 9, width: w, height: 30), size, block)
            headerButtons.append(button)
            board.addSubview(button)
        }
        if let item = page.item {
            add(.check, "", "完成「\(item.text)」", 9, 30, 12) { [weak self] in self?.completeMini() }
            let edge = width - 69
            if page.count > 1 {
                add(.bare, "chevron.left", "上一条待办", edge - page.counterWidth - 48, 24, 10.5) { [weak self] in
                    self?.stepMini(-1)
                }
                add(.bare, "chevron.right", "下一条待办", edge - 24, 24, 10.5) { [weak self] in self?.stepMini(1) }
            }
            add(
                item.starred ? .starred : .star, item.starred ? "star.fill" : "star",
                item.starred ? "取消重要" : "标为重要", page.titleRect.maxX, 25, 12
            ) { [weak self] in self?.star(item.id) }
        } else {
            add(.bare, "plus", "添加待办", width - 98, 28, 14) { [weak self] in self?.newEntry() }
        }
        add(.bare, "arrow.up.left.and.arrow.down.right", "展开清单  ⌘M", width - 65, 28, 12) { [weak self] in
            self?.toggleCompact()
        }
        add(.bare, "ellipsis", "更多选项", width - 37, 28, 14) { [weak self] in self?.openMenu() }
        board.needsDisplay = true
    }
}

extension Board {
    func paintMini(_ p: Palette) {
        guard let page, let item = page.item else {
            let n = state.entries.count
            ring(.init(x: 15, y: 13, width: 22, height: 22), n, 0, p)
            label(
                n == 0 ? "待办清单" : "全部完成", 14, .semibold, p.ink,
                .init(x: 46, y: 0, width: bounds.width - 154, height: 48))
            return
        }
        let edge = bounds.width - 69
        let step: CGFloat = page.count > 1 ? 24 : 0
        let counterX = edge - step - page.counterWidth
        label(item.text, MiniPage.titleSize, .medium, p.ink, page.titleRect)
        label(
            page.counter, 11.5, .medium, p.detail, .init(x: counterX, y: 0, width: page.counterWidth, height: 48),
            align: .center)
        p.hair.setFill()
        NSRect(x: edge + 1, y: 15, width: 1, height: 18).fill()
    }
}
