import Foundation
import SwiftSoup

extension Parser {
    static func plays(in doc: Document) throws -> [Play] {
        guard let root = try doc.select("#live-score-v2").first() else { return [] }
        let tabs = try root.values("ul.tab > li")
        var result: [Play] = []
        for (index, panel) in try root.select("div.tab-content").enumerated().reversed() {
            guard tabs.indices.contains(index), let number = Int(tabs[index].filter(\.isNumber)) else { continue }
            for (rowIndex, row) in try panel.select("dl > dd:has(.heading .team p)").enumerated() {
                let team = try row.select(".heading .team p").first()
                let name = team?.ownText() ?? ""
                let kind = try team?.field("span") ?? ""
                let score = try Pair(row.values(".heading .score .field > *"))?.display ?? ""
                let player = try row.select(".info .player span").first()
                var action = try player?.field("em") ?? ""
                var person = player?.ownText() ?? ""
                if action.isEmpty { action = kind }
                if person.isEmpty && row.hasClass("change") {
                    person = try row.values(".body li span").joined(separator: " / ")
                }
                if !action.isEmpty {
                    result.append(Play(id: "\(number)-\(rowIndex)", team: name, action: action, player: person, score: score, set: number))
                }
            }
        }
        return result
    }
}

public enum MatchEvent: Hashable {
    case start, set(Int), finish
    public var title: String {
        switch self {
        case .start: return "Match started"
        case .set(let number): return "Set \(number) finished"
        case .finish: return "Match finished"
        }
    }
}

public struct EventTracker {
    private var seen: [String: Set<MatchEvent>] = [:]
    public init() {}
    public mutating func changes(from previous: Match?, to current: Match) -> [MatchEvent] {
        guard let previous, previous.id == current.id else { return [] }
        var events: [MatchEvent] = []
        if previous.status == .scheduled && current.status == .live { events.append(.start) }
        if let after = current.sets, let before = previous.sets {
            let count = after.home + after.away
            if count == before.home + before.away + 1 { events.append(.set(count)) }
        }
        if current.status == .finished && [.scheduled,.live].contains(previous.status) { events.append(.finish) }
        return events.filter { seen[current.id, default: []].insert($0).inserted }
    }
}

/// A replacement cannot publish results or start a new transfer until the cancelled task unwinds.
@MainActor public final class MatchWorker {
    private var task: Task<Void, Never>?
    public init() {}
    public func cancel() { task?.cancel() }
    public func replace(with operation: @escaping @MainActor () async -> Void) {
        let previous = task
        previous?.cancel()
        task = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            await operation()
        }
    }
}
