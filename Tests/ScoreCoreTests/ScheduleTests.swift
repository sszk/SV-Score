import XCTest
@testable import ScoreCore

final class ScheduleTests: XCTestCase {
    func testDayAndPreference() throws {
        func row(_ id: String, _ team: String, _ live: Bool) -> String {
            "<dt><b>Round</b></dt><dd><ul class='reset'><li><img src='/files/team/\(team)/emblem.png'><b>\(team)</b></li><li><b>B</b></li></ul><div class='time'><em>13:00</em></div><div class='field'><div class='\(live ? "live" : "")'><a href='/match/detail/\(id)/'>試合詳細</a></div></div></dd>"
        }
        let matches = try Parser.schedule(row("1","x",true) + row("2","himeji",false) + row("3","himeji",true), league: "women", date: Date())
        XCTAssertEqual(Selection.preferred(matches, favorites: ["himeji"], previous: "1")?.id, "3")
        XCTAssertEqual(Selection.preferred(Array(matches.prefix(2)), favorites: ["himeji"], previous: nil)?.id, "2")
        XCTAssertEqual(try Parser.schedule("", league: "men", date: Date()), [])
        XCTAssertThrowsError(try Parser.schedule("<html>error</html>", league: "men", date: Date()))
    }
}

extension ScheduleTests {
    func testOfficialSourcesWhenRequested() async throws {
        guard ProcessInfo.processInfo.environment["SV_VERIFY_OFFICIAL"] == "1" else { throw XCTSkip("Optional online integration check") }
        let client = LeagueClient()
        let match = try await client.match("37521")
        XCTAssertEqual(match.away.id, "himeji")
        XCTAssertFalse(match.plays.isEmpty)
        let matches = try await client.schedule(on: try XCTUnwrap(Site.date("2026.11.29 00:00")))
        XCTAssertTrue(matches.contains { $0.id == match.id && $0.home.id == match.home.id })
        let teams = try await client.teams()
        XCTAssertTrue(teams.contains { $0.id == "himeji" })
    }
}

extension ScheduleTests {
    func testUpcomingFavoriteAcrossNewYear() throws {
        let html = """
        <div class="overview"><section><div class="schedule">
          <div class="swiper-slide link"><a href="/match/sv/women/">日程結果</a></div>
          <div class="swiper-slide"><strong><em>12.31</em></strong></div>
          <div class="swiper-slide"><strong><em>01.03</em></strong></div>
          <div class="swiper-slide"><div class="field"><a href="/match/detail/42/"><p>12:05</p>
          <div class="match"><ul><li><b><img src="/files/team/himeji/emblem.png">姫路</b></li>
          <li><b>B</b></li></ul></div></a></div></div></div></section></div>
        """
        let date = try XCTUnwrap(Site.date("2026.12.31 23:59"))
        let match = try XCTUnwrap(Parser.upcoming(html, favorites: ["himeji"], now: date))
        XCTAssertEqual(match.start, Site.date("2027.01.03 12:05"))
        XCTAssertEqual(match.id, "42")
    }
}
