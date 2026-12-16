import Foundation

struct Entry: Codable, Equatable, Identifiable {
    var id = UUID()
    var text: String
    var starred = false
    // Store the local calendar day. Old files without this key remain readable.
    let addedOn: String?
    var doneAt: Date?
    var isDone: Bool { doneAt != nil }

    static func day(_ date: Date, in zone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    var dateLine: String {
        let added = addedOn.map { "添加 " + $0.replacingOccurrences(of: "-", with: ".") } ?? "添加日期未记录"
        guard let doneAt else { return added }
        return added + "   ·   完成 " + Self.day(doneAt).replacingOccurrences(of: "-", with: ".")
    }
}
struct ListState: Codable, Equatable {
    var entries: [Entry] = []
    var pinned = true
    var expanded = false
    var compact = false
    var theme = "system"
    var pending: [Entry] { entries.filter { !$0.isDone && $0.starred } + entries.filter { !$0.isDone && !$0.starred } }
    var completed: [Entry] { entries.filter(\.isDone).sorted { $0.doneAt! > $1.doneAt! } }
    var remaining: Int { entries.lazy.filter { !$0.isDone }.count }
    mutating func add(_ raw: String, at date: Date = Date()) {
        let day = Entry.day(date)
        for line in raw.split(whereSeparator: { $0.isNewline }) {
            let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { entries.append(Entry(text: text, addedOn: day)) }
        }
    }
    mutating func update(_ id: UUID, _ edit: (inout Entry) -> Void) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        edit(&entries[i])
    }
    mutating func move(_ id: UUID, before anchor: UUID?) {
        guard id != anchor, let i = entries.firstIndex(where: { $0.id == id && !$0.isDone }) else { return }
        let item = entries.remove(at: i)
        let insertion = entries.firstIndex(where: { $0.id == anchor }) ?? entries.endIndex
        entries.insert(item, at: insertion)
    }
}

final class ListStore {
    private(set) var state = ListState()
    private(set) var history = [[Entry]]()
    let file: URL
    init(file: URL) throws {
        self.file = file
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: file.path) {
            state = try JSONDecoder().decode(ListState.self, from: Data(contentsOf: file))
        }
    }
    func change(_ edit: (inout ListState) -> Void) throws {
        var next = state
        edit(&next)
        guard state != next else { return }
        try write(next)
        if state.entries != next.entries {
            history.append(state.entries)
            if history.count > 40 { history.removeFirst() }
        }
        state = next
    }
    func undo() throws {
        guard let old = history.last else { return }
        var next = state
        next.entries = old
        try write(next)
        state = next
        history.removeLast()
    }
    private func write(_ value: ListState) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(value).write(to: file, options: .atomic)
    }
}
