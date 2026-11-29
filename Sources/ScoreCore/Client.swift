import Foundation

public protocol MatchSource {
    func match(_ id: String) async throws -> Match
    func resumeAccess() async
    func schedule(on date: Date) async throws -> [Match]
    func nextFavorite(_ favorites: [String]) async throws -> Match?
    func teams() async throws -> [Team]
}

public actor LeagueClient: MatchSource {
    struct Entry {
        let html: String
        let etag, modified: String?
        let freshUntil: Date
    }
    let session: URLSession
    var entries: [URL: Entry] = [:]
    private var pending: [URL: [CheckedContinuation<Void, Never>]] = [:]
    var restriction: SourceError?
    var retryAfter: Date?
    public init(session: URLSession = .shared) { self.session = session }

    public func resumeAccess() {
        if (retryAfter ?? .distantPast) <= Date() { restriction = nil }
    }

    static func deadline(_ value: String?) -> Date? {
        guard let value else { return nil }
        if let seconds = TimeInterval(value) { return Date().addingTimeInterval(max(0, seconds)) }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(secondsFromGMT: 0)
        format.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return format.date(from: value)
    }

    func page(_ url: URL) async throws -> String {
        while pending[url] != nil {
            await withCheckedContinuation { pending[url, default: []].append($0) }
            try Task.checkCancellation()
        }
        pending[url] = []
        defer {
            let waiting = pending.removeValue(forKey: url) ?? []
            for continuation in waiting { continuation.resume() }
        }
        try Task.checkCancellation()
        if let restriction { throw restriction }
        if let retryAfter, retryAfter > Date() { throw SourceError.http(503, retryAfter) }
        let prior = entries[url]
        if let prior, prior.freshUntil > Date() { return prior.html }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
        request.setValue("SV Score/1.0 (personal macOS scoreboard)", forHTTPHeaderField: "User-Agent")
        request.setValue(prior?.etag, forHTTPHeaderField: "If-None-Match")
        request.setValue(prior?.modified, forHTTPHeaderField: "If-Modified-Since")
        let (data, response) = try await session.data(for: request)
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse else { throw SourceError.structure }
        let header = http.value(forHTTPHeaderField:)
        let html: String
        if http.statusCode == 304, let prior { html = prior.html }
        else if http.statusCode == 200, let decoded = String(data: data, encoding: .utf8) { html = decoded }
        else {
            let deadline = Self.deadline(header("Retry-After"))
            let error = SourceError.http(http.statusCode, deadline)
            retryAfter = deadline
            if [403, 429].contains(http.statusCode) { restriction = error }
            throw error
        }
        let directives = (header("Cache-Control") ?? "").lowercased().components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let age = directives.first { $0.hasPrefix("max-age=") }.flatMap { Double($0.dropFirst(8)) } ?? 0
        if entries.count >= 12, let oldest = entries.min(by: { $0.value.freshUntil < $1.value.freshUntil }) { entries.removeValue(forKey: oldest.key) }
        if directives.contains("no-store") { entries.removeValue(forKey: url) }
        else {
            let lifetime = directives.contains("no-cache") ? 0 : max(0, age - (Double(header("Age") ?? "") ?? 0))
            entries[url] = Entry(html: html, etag: header("ETag") ?? (http.statusCode == 304 ? prior?.etag : nil),
                modified: header("Last-Modified") ?? (http.statusCode == 304 ? prior?.modified : nil), freshUntil: Date().addingTimeInterval(lifetime))
        }
        return html
    }
    public func match(_ id: String) async throws -> Match {
        guard Site.matchID(id) == id else { throw SourceError.structure }
        return try await Parser.detail(page(Site.detail(id)), id: id)
    }
}

public enum RefreshPolicy {
    public static func delay(_ match: Match?, minimum: Double) -> Double? {
        switch match?.status {
        case .finished, .postponed, .cancelled: return nil
        case .scheduled: return max(minimum, (match?.start?.timeIntervalSinceNow ?? 0) > 1800 ? 300 : 60)
        case .live: return max(30, minimum)
        default: return max(60, minimum)
        }
    }
}
