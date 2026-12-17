import Foundation

let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
defer { try? FileManager.default.removeItem(at: dir) }
let f = dir.appendingPathComponent("store.json")
let store = try ListStore(file: f)
try store.change { $0.add("   \n  买花  \r\n  \t\nreview 📝\n第三条") }
let ids = store.state.entries.map(\.id)
precondition(store.state.entries.map(\.text) == ["买花", "review 📝", "第三条"])
try store.change { $0.move(ids[2], before: ids[0]) }
precondition(store.state.pending.map(\.id) == [ids[2], ids[0], ids[1]])
try store.change { $0.update(ids[1]) { $0.starred = true } }
precondition(store.state.pending.map(\.id) == [ids[1], ids[2], ids[0]])
try store.change { $0.update(ids[1]) { $0.doneAt = Date() } }
try store.change { $0.update(ids[2]) { $0.doneAt = Date(timeIntervalSinceNow: 1) } }
precondition(store.state.remaining == 1 && store.state.completed.map(\.id) == [ids[2], ids[1]])
try store.change { $0.entries.removeAll(where: \.isDone) }
precondition(store.state.entries.count == 1)
try store.change {
    $0.pinned = false
    $0.theme = "dark"
    $0.compact = true
    $0.expanded = true
}
try store.undo()
let reload = try ListStore(file: f)
precondition(reload.state == store.state && !reload.state.pinned && reload.state.completed.count == 2)
try store.change {
    $0.update(ids[1]) {
        $0.doneAt = nil
        $0.text = "updated"
    }
}
precondition(store.state.pending.first?.text == "updated")
try store.change { $0.entries.removeAll { $0.id == ids[1] } }
try store.undo()
precondition(store.state.pending.first?.text == "updated")
let bad = Data("bad-data".utf8)
try bad.write(to: f)
precondition((try? ListStore(file: f)) == nil)
let preserved = try Data(contentsOf: f)
precondition(preserved == bad)
try FileManager.default.removeItem(at: f)
try FileManager.default.createDirectory(at: f, withIntermediateDirectories: false)
let snapshot = store.state
do {
    try store.change { $0.add("failed") }
    fatalError()
} catch {}
precondition(store.state == snapshot)
print(
    "PASS: add, multiline, reorder, star, complete, clear, undo, restore, edit, persistence, corrupt file, failed write"
)

// Backward compatibility: old completions have a timestamp but no creation date.
let legacy = Data(#"{"id":"AB01AF7B-66A9-4022-A677-04F75D9DA7DC","text":"旧条目","starred":false,"doneAt":1234567}"#.utf8)
let oldItem = try JSONDecoder().decode(Entry.self, from: legacy)
precondition(oldItem.addedOn == nil && oldItem.isDone && oldItem.fullDateLine.contains("完成 "))
let midnight = ISO8601DateFormatter().date(from: "2026-12-31T16:02:00Z")!
precondition(Entry.day(midnight, in: TimeZone(secondsFromGMT: 8 * 3600)!) == "2027-01-01")
precondition(Entry.day(midnight, in: TimeZone(secondsFromGMT: 0)!) == "2026-12-31")
var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = .current
let added = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 23, minute: 59))!
var list = ListState()
list.add("甲\n乙", at: added)
precondition(list.entries.allSatisfy { $0.addedOn == "2026-12-31" && $0.fullDateLine == "添加 2026.12.31" })
list.entries[0].doneAt = added.addingTimeInterval(120)
let completedLine = "添加 2026.12.31   ·   完成 2027.01.01"
precondition(list.entries[0].fullDateLine == completedLine)
let roundTrip = try JSONDecoder().decode(ListState.self, from: JSONEncoder().encode(list))
precondition(roundTrip.entries[0].fullDateLine == completedLine)
list.entries[0].doneAt = nil
precondition(list.entries[0].fullDateLine == "添加 2026.12.31")
print("PASS: legacy entry, local day, bulk add, year rollover, completed date, storage, reopening")

let newYear = DayLabels(now: added.addingTimeInterval(120))
precondition(newYear.short("2026-12-31") == "昨天" && newYear.short("2027-01-01") == "今天")
precondition(newYear.line(for: roundTrip.entries[0]) == "昨天添加   ·   今天完成")
precondition(newYear.line(for: oldItem).hasPrefix("添加日期未记录"))
precondition(newYear.short("2026-12-30") == "2026.12.30")
let march = DayLabels(now: calendar.date(from: DateComponents(year: 2024, month: 3, day: 1))!)
precondition(march.short("2024-02-29") == "昨天" && march.short("2024-01-06") == "1月6日")
let pacific = TimeZone(identifier: "America/Los_Angeles")!
let dst = DayLabels(now: ISO8601DateFormatter().date(from: "2026-03-09T07:01:00Z")!, zone: pacific)
precondition(dst.yesterday == "2026-03-08")
print("PASS: relative dates, leap day, New Year, daylight saving")
