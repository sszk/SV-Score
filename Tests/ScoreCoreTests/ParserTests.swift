import XCTest
@testable import ScoreCore

final class ParserTests: XCTestCase {
    func testMissingBoard() { XCTAssertThrowsError(try Parser.detail("<html></html>", id: "1")) }
    func testOfficialInput() {
        XCTAssertEqual(Site.matchID("https://www.svleague.jp/match/detail/37521/?tab=live"), "37521")
        XCTAssertNil(Site.matchID("https://example.org/match/detail/37521/"))
    }
    func testDownloadedSampleWhenProvided() throws {
        guard let path = ProcessInfo.processInfo.environment["SV_SAMPLE"] else { throw XCTSkip("Optional official response check") }
        let match = try Parser.detail(String(contentsOfFile: path, encoding: .utf8), id: "37521")
        XCTAssertEqual(match.home.name, "A愛知")
        XCTAssertEqual(match.away.name, "姫路")
        XCTAssertNotNil(match.sets)
        XCTAssertNotNil(match.lastPoints)
    }
}
