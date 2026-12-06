import Foundation

public enum Status: String, Equatable {
    case scheduled = "Scheduled", live = "Live", finished = "Finished"
    case postponed = "Postponed", cancelled = "Cancelled", unknown = "Unknown"

    static func official(_ label: String, live: Bool, scheduled: Bool, sets: Pair?) -> Self {
        if label.contains("延期") { return .postponed }
        if label.contains("中止") { return .cancelled }
        if label.contains("試合終了") || sets.map({ max($0.home, $0.away) == 3 }) == true { return .finished }
        if live { return .live }
        return scheduled ? .scheduled : .unknown
    }
}

public struct Pair: Equatable {
    public let home, away: Int
    public var display: String { "\(home)–\(away)" }
    init?(_ values: [String]) {
        guard values.count == 2, let a = Int(values[0]), let b = Int(values[1]), a >= 0, b >= 0 else { return nil }
        home = a
        away = b
    }
}

public struct Team: Equatable, Hashable, Identifiable, Codable {
    public let id, name: String
    public let logo: URL?
}

public struct Match: Equatable, Identifiable {
    public let id: String
    public var home, away: Team
    public var status: Status
    public var sets: Pair?
    public var points: [Pair?] = []
    public var league = "", round = "", venue = "", season = ""
    public var start: Date?
    public var plays: [Play] = []
    public var officialURL: URL { Site.detail(id) }
    public var activeSet: Int? {
        guard status == .live, let sets, let index = points.lastIndex(where: { $0 != nil }),
              index == sets.home + sets.away else { return nil }
        return index + 1
    }
    public var lastPoints: Pair? { points.compactMap { $0 }.last }
}

public struct Play: Equatable, Identifiable {
    public let id, team, action, player: String
    public let points: Pair?
    public var score: String { points?.display ?? "" }
    public let set: Int
}

public enum Rally: Equatable {
    case home(Int), away(Int), gap
}

extension Match {
    public func rallies(in set: Int) -> [Rally] {
        var home = 0, away = 0
        var rallies: [Rally] = []
        for play in plays.reversed() where play.set == set {
            guard let points = play.points else { continue }
            let change = (points.home - home, points.away - away)
            switch change {
            case (0, 0): continue
            case (1, 0): rallies.append(.home(points.home))
            case (0, 1): rallies.append(.away(points.away))
            default: rallies.append(.gap)
            }
            home = points.home
            away = points.away
        }
        return rallies
    }
}

public enum Site {
    public static let root = URL(string: "https://www.svleague.jp/")!
    public static let zone = TimeZone(identifier: "Asia/Tokyo")!
    public static func detail(_ id: String) -> URL { root.appending(path: "match/detail/\(id)/").appending(queryItems: [.init(name: "tab", value: "live")]) }
    public static func matchID(_ input: String) -> String? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.range(of: #"^[0-9]{1,12}$"#, options: .regularExpression) != nil { return value }
        guard let url = URL(string: value), url.scheme == "https", url.host == root.host,
              url.path.range(of: #"^/match/detail/[0-9]{1,12}/?$"#, options: .regularExpression) != nil else { return nil }
        return url.lastPathComponent
    }
    static func date(_ value: String) -> Date? {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.timeZone = zone
        parser.dateFormat = "yyyy.MM.dd HH:mm"
        return parser.date(from: value)
    }
}

public enum SourceError: LocalizedError {
    case structure, http(Int, Date?)
    public var errorDescription: String? {
        switch self {
        case .structure: return "The official page has an unrecognized format."
        case let .http(code, _): return "Official website returned HTTP \(code)."
        }
    }
}
