import Foundation
import SwiftSoup

extension Element {
    func field(_ css: String) throws -> String { try select(css).first()?.text() ?? "" }
    func values(_ css: String) throws -> [String] { try select(css).map { try $0.text() } }
}

public enum Parser {
    static func team(_ element: Element?) throws -> Team {
        guard let element else { throw SourceError.structure }
        let name = try element.field("b")
        guard !name.isEmpty else { throw SourceError.structure }
        let src = try element.select("img").first()?.attr("src") ?? ""
        let url = src.isEmpty ? nil : URL(string: src, relativeTo: Site.root)?.absoluteURL
        let logo = url?.host == Site.root.host && url?.scheme == "https" ? url : nil
        return Team(id: logo?.deletingLastPathComponent().lastPathComponent ?? name, name: name, logo: logo)
    }

    public static func detail(_ html: String, id: String) throws -> Match {
        let doc = try SwiftSoup.parse(html)
        guard let board = try doc.select("article > .heading .match").first() else { throw SourceError.structure }
        let sets = try Pair(board.values(".score > strong"))
        let time = try board.field(".date em:nth-of-type(2)")
        let preTime = try board.field(".date + b")
        let status = try Status.official(board.text(), live: board.hasClass("live"),
            scheduled: board.hasClass("pre") && !preTime.isEmpty, sets: sets)
        var match = try Match(id: id, home: team(board.select(".home").first()), away: team(board.select(".away").first()), status: status, sets: sets)
        match.points = try board.values(".score li").map { Pair($0.components(separatedBy: "-")) }
        match.round = try doc.select(".heading .info p").first()?.ownText() ?? ""
        match.league = try doc.field(".heading .info p em").components(separatedBy: " ").first ?? ""
        match.venue = try doc.field(".heading .venue")
        match.start = try Site.date(board.field(".date em") + " " + (time.isEmpty ? preTime : time))
        let path = match.home.logo?.pathComponents ?? []
        if let files = path.firstIndex(of: "files"), path.indices.contains(files + 1) { match.season = path[files + 1] }
        match.plays = try plays(in: doc)
        return match
    }
}
