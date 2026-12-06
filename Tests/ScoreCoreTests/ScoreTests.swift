import XCTest
@testable import ScoreCore

final class ScoreTests: XCTestCase {
    func read(_ status: String, _ sets: [Int], _ points: [String], _ note: String = "") throws -> Match {
        let totals = sets.map { "<strong>\($0)</strong>" }
        let rows = points.map { "<li>\($0)</li>" }.joined()
        let score = "<div class='score'>\(totals.first ?? "")<ul>\(rows)</ul>\(totals.last ?? "")</div>"
        let html = "<article><div class='heading'><div class='match \(status)'><div class='home'><b>A</b></div><div class='date'><em>2026.11.29</em></div><b>12:00</b>\(score)\(note)<div class='away'><b>B</b></div></div></div></article>"
        return try Parser.detail(html, id: "1")
    }
    func testScoreStates() throws {
        XCTAssertEqual(try read("pre", [], []).status, .scheduled)
        XCTAssertEqual(try read("live", [0,0], ["1-0"]).activeSet, 1)
        XCTAssertEqual(try read("live", [0,0], ["25-25"]).activeSet, 1)
        XCTAssertNil(try read("live", [1,0], ["28-26"]).activeSet)
        XCTAssertEqual(try read("live", [2,2], ["25-20","20-25","20-25","25-20","15-15"]).activeSet, 5)
        for sets in [[3,0],[2,3]] {
            let match = try read("pre", sets, [])
            XCTAssertEqual(match.status, .finished)
            XCTAssertNil(RefreshPolicy.delay(match, minimum: 30))
        }
        XCTAssertEqual(try read("pre", [], [], "延期").status, .postponed)
        XCTAssertEqual(try read("pre", [], [], "中止").status, .cancelled)
        XCTAssertNil(try read("live", [], ["?-?"]).lastPoints)
    }
}

private final class FailureProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let id = Int(request.url!.lastPathComponent)!
        if id == 1 { client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet)); return }
        let response = HTTPURLResponse(url: request.url!, statusCode: id, httpVersion: nil, headerFields: ["Retry-After":"120"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

final class ClientTests: XCTestCase {
    func testErrorsAndRestrictionAcrossMatches() async {
        for id in [1,403,429] {
            let config = URLSessionConfiguration.ephemeral
            config.protocolClasses = [FailureProtocol.self]
            let client = LeagueClient(session: URLSession(configuration: config))
            for attempt in 0..<(id == 1 ? 1 : 2) {
                do {
                    _ = try await client.match(String(attempt == 0 ? id : 2))
                    XCTFail("Expected failure")
                } catch SourceError.http(let code, let until) {
                    XCTAssertEqual(code, id)
                    XCTAssertGreaterThan(until?.timeIntervalSinceNow ?? 0, 110)
                } catch { XCTAssertEqual((error as NSError).code, URLError.notConnectedToInternet.rawValue) }
            }
        }
    }
}

extension ScoreTests {
    func testNotifications() throws {
        var tracker = EventTracker()
        let pre = try read("pre", [], [])
        let live = try read("live",[0,0],["0-0"])
        let next = try read("live",[1,0],["27-25"])
        let final = try read("pre",[3,0],[])
        XCTAssertEqual(tracker.changes(from: nil, to: next), [])
        XCTAssertEqual(tracker.changes(from: pre, to: live), [.start])
        XCTAssertEqual(tracker.changes(from: live, to: next), [.set(1)])
        XCTAssertEqual(tracker.changes(from: live, to: next), [])
        XCTAssertEqual(tracker.changes(from: next, to: final), [.finish])
        XCTAssertEqual(tracker.changes(from: next, to: final), [])
    }
    @MainActor func testSwitchCancelsBeforeReplacement() async {
        let worker = MatchWorker()
        let started = expectation(description: "first match started")
        let done = expectation(description: "second match loaded")
        var cancelled = false
        worker.replace {
            started.fulfill()
            do { try await Task.sleep(for: .seconds(20)); XCTFail("Expected cancellation") }
            catch { cancelled = Task.isCancelled }
        }
        await fulfillment(of: [started], timeout: 2)
        worker.replace {
            XCTAssertTrue(cancelled)
            done.fulfill()
        }
        await fulfillment(of: [done], timeout: 2)
    }
}

extension ScoreTests {
    func testRalliesFollowScoreChangesWithinEachSet() throws {
        var match = try read("live", [1, 0], [])
        let scores = [(1, "1-0"), (1, "2-0"), (1, "2-0"), (1, "2-1"), (1, "2-2"),
                      (1, "3-2"), (2, "0-1"), (2, ""), (2, "1-2"), (2, "2-2")]
        match.plays = scores.enumerated().reversed().map { index, entry in
            Play(id: String(index), team: "", action: "", player: "",
                 points: Pair(entry.1.components(separatedBy: "-")), set: entry.0)
        }
        XCTAssertEqual(match.rallies(in: 1), [.home(1), .home(2), .away(1), .away(2), .home(3)])
        XCTAssertEqual(match.rallies(in: 2), [.away(1), .gap, .home(2)])
    }
}
