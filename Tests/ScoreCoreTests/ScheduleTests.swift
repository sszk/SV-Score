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
