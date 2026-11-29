import Foundation
import SwiftSoup

public extension Site {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }
}

public enum Selection {
    public static func rank(_ match: Match, favorites: [String]) -> Int? {
        favorites.firstIndex { $0 == match.home.id || $0 == match.away.id }
    }
    public static func preferred(_ matches: [Match], favorites: [String], previous: String?) -> Match? {
        func key(_ m: Match) -> (Int, Int, Int, Date) {
            let rank = rank(m, favorites: favorites)
            let group: Int
            switch (rank != nil, m.status) {
            case (true,.live): group = 0
            case (true,.scheduled): group = 1
            case (true,.finished): group = 2
            case (false,.live): group = 3
            default: group = 4
            }
            return (group, rank ?? Int.max, m.id == previous ? 0 : 1, m.start ?? .distantFuture)
        }
        return matches.min { key($0) < key($1) }
    }
}

extension Parser {
    static func schedule(_ html: String, league: String, date: Date) throws -> [Match] {
        if html.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return [] }
        let doc = try SwiftSoup.parseBodyFragment("<dl id='day'>\(html)</dl>")
        let rows = try doc.select("#day > dd")
        guard !rows.isEmpty() else { throw SourceError.structure }
        let parts = Site.calendar.dateComponents([.year,.month,.day], from: date)
        return try rows.map { row in
            let teams = try row.select("ul.reset > li").array()
            guard teams.count >= 2, let a = try row.select("a[href^=/match/detail/]").first(),
                  let url = try URL(string: a.attr("href"), relativeTo: Site.root),
                  let id = Site.matchID(url.absoluteString) else { throw SourceError.structure }
            let games = try teams.prefix(2).map { try $0.values(".game span") }
            let sets = Pair(games.compactMap { $0.last })
            let time = try row.field(".time em")
            let status = try Status.official(row.text(), live: !row.select(".field .live").isEmpty(), scheduled: !time.isEmpty, sets: sets)
            var match = try Match(id: id, home: team(teams[0]), away: team(teams[1]), status: status, sets: sets)
            match.league = league.uppercased()
            match.start = Site.date("\(parts.year!).\(parts.month!).\(parts.day!) " + time)
            match.round = try row.previousElementSibling()?.field("b") ?? ""
            match.venue = try row.previousElementSibling()?.field("p a") ?? ""
            return match
        }
    }

    static func upcoming(_ html: String, favorites: [String], now: Date) throws -> Match? {
        let doc = try SwiftSoup.parse(html)
        var matches: [Match] = []
        for section in try doc.select(".overview section") {
            guard let link = try section.select(".schedule .link > a[href^=/match/sv/]").first() else { continue }
            let league = try link.attr("href").split(separator: "/").last.map(String.init) ?? ""
            var day: Date?
            var year = Site.calendar.component(.year, from: now)
            var previousMonth: Int?
            for slide in try section.select(".schedule .swiper-slide") {
                let label = try slide.field("strong > em")
                if !label.isEmpty {
                    let month = Int(label.components(separatedBy: ".")[0])
                    if previousMonth == 12 && month == 1 { year += 1 }
                    if previousMonth == nil && Site.calendar.component(.month, from: now) == 12 && month == 1 { year += 1 }
                    if previousMonth == nil && Site.calendar.component(.month, from: now) == 1 && month == 12 { year -= 1 }
                    previousMonth = month
                    day = Site.date("\(year).\(label) 00:00")
                }
                guard let day, let anchor = try slide.select(".field > a[href^=/match/detail/]").first(),
                      let url = try URL(string: anchor.attr("href"), relativeTo: Site.root),
                      let id = Site.matchID(url.absoluteString) else { continue }
                let time = try anchor.field("p")
                guard let start = Site.date("\(year).\(Site.calendar.component(.month, from: day)).\(Site.calendar.component(.day, from: day)) " + time), start > now else { continue }
                let sides = try anchor.select(".match li").array()
                guard sides.count == 2 else { continue }
                var m = try Match(id: id, home: team(sides[0]), away: team(sides[1]), status: .scheduled)
                m.start = start
                m.league = league.uppercased()
                if Selection.rank(m, favorites: favorites) != nil { matches.append(m) }
            }
        }
        return matches.min { ($0.start!, Selection.rank($0, favorites: favorites)!) < ($1.start!, Selection.rank($1, favorites: favorites)!) }
    }
}

public extension LeagueClient {
    func schedule(on date: Date) async throws -> [Match] {
        let parts = Site.calendar.dateComponents([.year,.month,.day], from: date)
        let year = parts.year!, month = parts.month!, day = parts.day!
        let season = month >= 7 ? year : year - 1
        var results: [Match] = []
        for league in ["women","men"] {
            let url = Site.root.appending(path: "match/sv/\(league)/").appending(queryItems: [
                .init(name:"s", value:String(season)), .init(name:"y", value:String(year)),
                .init(name:"m", value:String(month)), .init(name:"d", value:String(day)), .init(name:"mode", value:"ajax")])
            results += try await Parser.schedule(page(url), league: league, date: date)
        }
        return results
    }
    func nextFavorite(_ favorites: [String]) async throws -> Match? {
        guard !favorites.isEmpty else { return nil }
        return try await Parser.upcoming(page(Site.root), favorites: favorites, now: Date())
    }
    func teams() async throws -> [Team] {
        var result: [Team] = []
        for league in ["women","men"] {
            let html = try await page(Site.root.appending(path: "team/sv/\(league)/"))
            let rows = try SwiftSoup.parse(html).select("li.col:has(.heading img):has(b)")
            guard !rows.isEmpty() else { throw SourceError.structure }
            result += try rows.map(Parser.team)
        }
        return result
    }
}
