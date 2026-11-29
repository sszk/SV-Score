import Foundation

public protocol MatchSource {
    func match(_ id: String) async throws -> Match
}

public actor LeagueClient: MatchSource {
    let session: URLSession
    public init(session: URLSession = .shared) { self.session = session }
    func page(_ url: URL) async throws -> String {
        var request = URLRequest(url: url)
        request.setValue("SV Score/1.0 (personal macOS scoreboard)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw SourceError.structure }
        guard http.statusCode == 200 else { throw SourceError.http(http.statusCode, nil) }
        guard let html = String(data: data, encoding: .utf8) else { throw SourceError.structure }
        return html
    }
    public func match(_ id: String) async throws -> Match {
        guard Site.matchID(id) == id else { throw SourceError.structure }
        return try await Parser.detail(page(Site.detail(id)), id: id)
    }
}
