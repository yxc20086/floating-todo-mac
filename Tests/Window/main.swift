import AppKit
import ServiceManagement

final class TestLogin: LoginService {
    var status: SMAppService.Status = .notRegistered
    func register() throws { status = .enabled }
    func unregister() throws { status = .notRegistered }
}
let login = TestLogin()
func loginOption() -> MenuAction {
    let menu = NSMenu()
    LoginItem.addOption(to: menu, service: login)
    return menu.items.first! as! MenuAction
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let d = AppController()
let suite = "FujianTests." + UUID().uuidString
let defaults = UserDefaults(suiteName: suite)!
defer { defaults.removePersistentDomain(forName: suite) }
d.preferences = WindowPreferences(defaults)
precondition(loginOption().state == .off)
loginOption().run()
precondition(login.status == .enabled && loginOption().state == .on)
loginOption().run()
precondition(login.status == .notRegistered && loginOption().state == .off)
login.status = .requiresApproval
precondition(loginOption().title.contains("待允许") && loginOption().state == .off)
login.status = .enabled
precondition(loginOption().state == .on)
print("PASS: login menu with simulated registration, unregister, approval and external setting changes")
let fm = FileManager.default
let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
defer { try? fm.removeItem(at: dir) }
let f = dir.appendingPathComponent("test.json")
try d.prepare(file: f, present: false)
func checkComposerAlignment() {
    let center = d.board.composeFrame.midY
    precondition(d.plus.frame.midY == center && d.submit.frame.midY == center)
    precondition(d.input.frame.midY == center && d.input.frame.height >= d.input.intrinsicContentSize.height)
    if let editor = d.input.currentEditor() {
        precondition(abs(editor.convert(editor.bounds, to: d.board).midY - center) <= 0.5)
    }
}
func capture(_ name: String) throws {
    d.board.layoutSubtreeIfNeeded()
    d.board.displayIfNeeded()
    if !d.state.compact { checkComposerAlignment() }
    guard CommandLine.arguments.count > 1 else { return }
    let v = d.surface
    let bitmap = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
    v.cacheDisplay(in: v.bounds, to: bitmap)
    try bitmap.representation(using: .png, properties: [:])!.write(
        to: URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(name + ".png"))
}
precondition(
    d.panel.level == .floating && !d.panel.hidesOnDeactivate && d.panel.collectionBehavior.contains(.canJoinAllSpaces))
precondition(d.board.frame.height == 310 && d.rows.isEmpty)
// Keep the same instant fixed across time zones and check one complete local day.
var utc = Calendar(identifier: .gregorian)
utc.timeZone = TimeZone(secondsFromGMT: 0)!
var east = utc
east.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
let midnight = Date(timeIntervalSince1970: 0)
precondition(LandscapeTime(midnight, calendar: utc).minuteOfDay == 0)
precondition(LandscapeTime(midnight, calendar: east).minuteOfDay == 480)
let scale = minimumBoard.width / defaultWidth
let pin = d.headerButtons[0].frame.offsetBy(dx: minimumBoard.width - d.board.bounds.width, dy: 0)
for minute in 0..<1440 {
    let t = LandscapeTime(midnight.addingTimeInterval(Double(minute * 60)), calendar: utc)
    precondition(t.minuteOfDay == minute)
    for level in [t.sunlight, t.starlight, t.lamps] { precondition((0...1).contains(level)) }
    for (point, strength) in [(t.sun, t.sunlight), (t.moon, t.starlight)] where strength > 0 {
        let distance = hypot(point.x * scale - pin.midX, point.y * scale - pin.midY)
        precondition(distance > pin.width / 2 + 15 * scale)
    }
}
func localTime(_ hour: Int, _ minute: Int = 0) -> Date {
    Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date())!
}
d.refreshDates(now: localTime(6, 45))
let sunrise = d.board.landscapeTime
let stamp = d.board.stamp
d.refreshDates(now: localTime(12, 30))
let noon = d.board.landscapeTime
precondition(noon.sun.y < sunrise.sun.y && noon.sunlight == 1 && noon.lamps == 0)
d.refreshDates(now: localTime(17, 45))
precondition(d.board.landscapeTime.sun.y > noon.sun.y && d.board.landscapeTime.lamps > 0)
d.refreshDates(now: localTime(21, 30))
let nightSky = d.board.landscapeTime
precondition(nightSky.starlight == 1 && nightSky.lamps == 1 && nightSky.sunlight == 0)
precondition(d.board.stamp == stamp && d.state.theme == "system")
d.refreshDates()
print("PASS: local time, time zones, same-day sky changes, night lighting and pin clearance for all 1440 minutes")
try capture("empty")
d.toggleCompact()
precondition(d.board.page?.item == nil && !d.headerButtons.contains { $0.kind == .check })
d.refreshDates(now: localTime(21, 30))
d.toggleCompact()
precondition(d.board.landscapeTime == nightSky)
d.refreshDates()
precondition(d.preferences.height == nil && d.panel.frame.height == 310)
d.togglePin()
precondition(d.panel.level == .normal && !d.state.pinned)
d.togglePin()
precondition(d.panel.makeFirstResponder(d.input))
try capture("composer-focus")
let composerEditor = d.input.currentEditor() as! NSTextView
composerEditor.insertText("整理明天的会议提纲", replacementRange: NSRange(location: 0, length: 0))
try capture("composer-input")
precondition(d.panel.makeFirstResponder(nil))
precondition(d.input.stringValue == "整理明天的会议提纲")
d.submitInput()
precondition(d.state.remaining == 1 && d.input.stringValue.isEmpty)
d.input.stringValue = "下班路上取快递\n看 20 分钟书\n晚饭后去散步"
d.submitInput()
precondition(d.state.remaining == 4)
d.input.stringValue = "未发送的草稿"
let beforeEdit = d.state.entries[2]
d.rows[2].edit?()
let inline = d.editingRow!.editor!
precondition(inline.string == beforeEdit.text && inline.isDescendant(of: d.rows[2]))
precondition(d.input.stringValue == "未发送的草稿" && d.input.placeholder == "添加待办…")
inline.string = "读书 20 分钟"
try capture("inline")
inline.insertNewline(nil)
precondition(d.editingRow == nil)
precondition(d.state.entries[2].text == "读书 20 分钟" && d.input.stringValue == "未发送的草稿")
precondition(d.state.entries[2].addedOn == beforeEdit.addedOn)
d.rows[1].edit?()
d.editingRow!.editor!.string = "取消的改动"
d.editingRow!.editor!.cancelOperation(nil)
precondition(d.state.entries[1].text == "下班路上取快递" && d.editingRow == nil)
d.rows[1].edit?()
d.editingRow!.editor!.string = "   "
d.editingRow!.editor!.insertNewline(nil)
precondition(d.state.entries[1].text == "下班路上取快递" && d.editingRow == nil)
d.rows[1].edit?()
let focusTest = d.editingRow!.editor!
precondition(d.panel.makeFirstResponder(focusTest))
focusTest.string = "测试点击别处保存"
precondition(d.panel.makeFirstResponder(nil))
RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
precondition(d.state.entries[1].text == "测试点击别处保存" && d.editingRow == nil)
d.undo()
precondition(d.input.stringValue == "未发送的草稿" && d.state.entries[1].text == "下班路上取快递")
d.rows[0].edit?()
d.editingRow!.editor!.string = "切换编辑时保存"
d.startEdit(d.state.entries[2])
precondition(d.state.entries[0].text == "切换编辑时保存" && d.editingRow?.item.id == beforeEdit.id)
d.editingRow!.editor!.cancelOperation(nil)
d.undo()
print("PASS: row-local editing, independent draft, Return, Escape, empty, focus loss, switch rows, undo")
d.input.stringValue = ""
let ids = d.state.entries.map(\.id)
d.star(ids[0])
d.check(ids[3])
precondition(d.rows.count == 3 && d.state.completed.count == 1)
try capture("light")
d.footer?.fired()
precondition(d.rows.count == 4 && d.state.expanded)
let finished = d.rows.first { $0.item.id == ids[3] }!
precondition(finished.dateLine.contains("完成") && finished.dateLine.contains("添加"))
precondition(
    d.rows.allSatisfy { row in
        (row.dateLine as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 11)]).width < row.available
    })
d.change { $0.theme = "light" }
d.refreshDates(now: localTime(8, 30))
try capture("dates")
d.change { $0.theme = "dark" }
precondition(d.board.landscapeTime.minuteOfDay == 510)
d.refreshDates(now: localTime(21, 30))
try capture("night")
d.refreshDates()
d.startEdit(finished.item)
d.editingRow!.editor!.string = "修改已完成的任务"
try capture("inline-night")
d.editingRow!.editor!.insertNewline(nil)
precondition(d.state.completed.first!.text == "修改已完成的任务" && d.state.completed.first!.doneAt == finished.item.doneAt)
d.undo()
precondition(d.state.completed.first == finished.item)
d.toggleCompact()
precondition(d.panel.frame.width == defaultWidth && d.panel.frame.height == 48)
precondition(d.input.isHidden && d.scroll.isHidden)
try capture("small")
precondition(d.board.page?.item?.id == ids[0] && d.board.page?.counter == "1/3")
d.stepMini(-1)
precondition(d.board.page?.item?.id == ids[2] && d.board.page?.counter == "3/3")
d.stepMini(1)
d.stepMini(1)
precondition(d.board.page?.item?.id == ids[1])
d.headerButtons.first(where: { $0.kind == .star })!.fired()
precondition(d.board.page?.item?.starred == true && d.board.page?.item?.id == ids[1])
d.undo()
precondition(d.board.page?.item?.starred == false && d.board.page?.item?.id == ids[1])
d.completeMini()
precondition(d.state.remaining == 2 && d.board.page?.item?.id == ids[2])
d.completeMini()
precondition(d.state.remaining == 1 && d.board.page?.item?.id == ids[0])
try capture("mini-single")
d.completeMini()
precondition(d.state.remaining == 0 && d.board.page?.item == nil)
try capture("mini-done")
d.undo()
d.undo()
d.undo()
precondition(d.state.remaining == 3)
d.change { $0.theme = "light" }
d.stepMini(-d.board.page!.index)
try capture("mini-light")
print("PASS: mini selection, priority, cycle, completion, next task, all done and undo")
d.toggleCompact()
d.check(ids[3])
precondition(d.state.remaining == 4)
precondition(d.rows.allSatisfy { $0.item.addedOn != nil && !$0.dateLine.contains("完成") })
d.undo()
precondition(d.rows.first(where: { $0.item.id == ids[3] })?.dateLine == finished.dateLine)
d.check(ids[3])
d.remove(ids[0])
precondition(d.state.entries.count == 3)
d.undoButton?.fired()
precondition(d.state.entries.count == 4 && d.state.entries[0].starred)
d.change {
    $0.theme = "light"
    $0.add("很长的中文待办需要正确换行，测试一下窗口能否完整地显示中文和英文 mixed content 🖌️")
}
d.rows[1].inside = true
try capture("long")
d.rows.last!.edit?()
try capture("inline-long")
d.editingRow!.editor!.cancelOperation(nil)
let wide = NSSize(width: 560, height: 480)
d.panel.setFrame(.init(origin: d.panel.frame.origin, size: wide), display: true)
precondition(d.preferences.width == 560 && d.preferences.height == 480)
precondition(d.rows.last!.frame.width == 540 && d.input.frame.width == 450)
precondition(d.rows[0].controls.first!.frame.maxX == 531)
precondition(d.rows.allSatisfy { $0.frame.maxX == d.document.bounds.maxX })
d.scroll.contentView.scroll(to: .zero)
precondition(d.scroll.frame.width == 540 && d.submit.frame.maxX == 537)
try capture("wide")
d.rows.last!.edit?()
let editField = d.editingRow!.editor!
editField.string = "保留这份编辑内容"
d.panel.setFrame(.init(origin: d.panel.frame.origin, size: minimumBoard), display: true)
precondition(d.editingRow?.editor?.string == "保留这份编辑内容")
d.editingRow!.editor!.cancelOperation(nil)
d.rows.last!.scrollToVisible()
try capture("narrow")
precondition(d.rows.last!.bounds.width == minimumBoard.width - 20)
precondition(d.panel.frame.size == minimumBoard)
precondition(d.rows.allSatisfy { $0.titleRect.maxX <= $0.bounds.width - 60 })
d.toggleCompact()
try capture("mini-narrow")
d.toggleCompact()
precondition(d.panel.frame.size == minimumBoard)
let alpha = OpacityControl(value: 1) { value in
    d.preferences.opacity = value
    d.applyAppearance()
}
alpha.slider.doubleValue = 72
alpha.slide()
precondition(abs(d.panel.alphaValue - 0.72) < 0.001)
let saved = WindowPreferences(defaults)
precondition(saved.width == 300 && saved.height == 260 && saved.opacity == 0.72)
d.preferences.glass = true
d.applyAppearance()
precondition(!d.effect.isHidden && d.board.glass)
try capture("glass")
d.preferences.glass = false
d.preferences.opacity = 1
d.applyAppearance()
d.resetSize()
precondition(d.panel.frame.width == defaultWidth && d.preferences.height == nil && d.effect.isHidden)
let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
d.input.stringValue = "跨日时的草稿"
d.startEdit(d.state.entries[0])
d.refreshDates(now: tomorrow)
precondition(d.rows[0].dateLine == "昨天添加" && d.input.stringValue == "跨日时的草稿" && d.editingRow != nil)
d.finishEdit(save: false)
d.input.stringValue = ""
d.refreshDates()
print("PASS: resize, long text, editing, persistence, mini restore, opacity, glass, reset and midnight refresh")
d.check(ids[1])
d.clearCompleted()
precondition(d.state.entries.count == 4 && d.state.completed.isEmpty)
d.undo()
precondition(d.state.entries.count == 5 && d.state.completed.count == 1)
d.change { s in for i in 0...40 { s.add("test \(i)") } }
precondition(d.panel.frame.height < 500 && d.document.frame.height > d.scroll.frame.height)
d.rows.last?.scrollToVisible()
precondition(d.scroll.contentView.bounds.minY > 0)
let restart = try ListStore(file: f)
precondition(d.state == restart.state)
print(
    "PASS: floating, pin, add, star, check, hide/show completed, appearance, mini, restore, delete, undo, clear, scrolling, reload"
)

func tip(_ view: NSView, x: CGFloat, y: CGFloat) -> String? {
    d.surface.tip(at: view.convert(NSPoint(x: x, y: y), to: nil))
}
func titleTip(_ row: Row) -> String? {
    tip(row, x: 50, y: row.titleRect.midY)
}
let longTitle = String(repeating: "确认发布前的检查清单，", count: 5) + "最后一项 ✅"
let completedTitle = String(repeating: "abcdefgh123456", count: 10) + "END"
d.change {
    $0.entries = []
    $0.add(longTitle)
    $0.add("收件")
    $0.add(completedTitle)
    $0.entries[2].doneAt = Date()
    $0.expanded = true
}
d.scroll.contentView.scroll(to: .zero)
let first = d.rows[0]
let second = d.rows[1]
let done = d.rows[2]
precondition(d.surface.trackingAreas.contains { $0.options.contains([.mouseMoved, .activeAlways]) })
precondition(titleTip(first) == longTitle)
precondition(titleTip(second) == nil)
precondition(tip(first, x: 20, y: first.titleRect.midY) == nil)
precondition(tip(second, x: 50, y: second.dateRect.midY) == second.item.fullDateLine)
precondition(titleTip(done) == completedTitle)
precondition(tip(done, x: 50, y: done.dateRect.midY) == done.item.fullDateLine)
try capture("tips")
d.startEdit(first.item)
precondition(titleTip(first) == nil)
d.finishEdit(save: false)
d.panel.setFrame(NSRect(origin: d.panel.frame.origin, size: NSSize(width: 560, height: 480)), display: true)
precondition(titleTip(first) == nil)
d.panel.setFrame(NSRect(origin: d.panel.frame.origin, size: minimumBoard), display: true)
d.scroll.contentView.scroll(to: NSPoint(x: 0, y: second.frame.minY + second.titleRect.minY + 4))
precondition(titleTip(second) == second.item.text)
d.toggleCompact()
precondition(tip(d.board, x: 56, y: 24) == longTitle)
precondition(tip(d.board, x: 24, y: 24) == nil)
precondition(tip(d.board, x: d.board.page!.titleRect.maxX + 10, y: 24) == nil)
d.stepMini(1)
precondition(tip(d.board, x: 56, y: 24) == nil)
d.stepMini(-1)
precondition(tip(d.board, x: 56, y: 24) == longTitle)
let screenArea = NSRect(x: -1440, y: -120, width: 1440, height: 860)
for point in [NSPoint(x: -1438, y: 735), NSPoint(x: -3, y: -115)] {
    let window = TaskTip(text: completedTitle, near: point, visible: screenArea, dark: point.x < -10)
    precondition(screenArea.contains(window.frame) && !window.frame.contains(point))
    precondition(window.ignoresMouseEvents && !window.canBecomeKey && !window.canBecomeMain)
    precondition(window.frame.height > 50 && window.contentView?.accessibilityLabel() == completedTitle)
}
print("PASS: mini and expanded hover, controls, editing, dates, completed, resize, scroll clipping and screen edges")
