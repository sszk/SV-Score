#if os(macOS)
import AppKit
#endif
import SwiftUI
import ScoreCore

@MainActor
final class Store: ObservableObject {
    @AppStorage("favorites") var favoriteList = "himeji"
    @Published var listings: [Match] = []
    @Published var listingsDate: Date?
    @Published var loadingDay = false
    @Published var dayError: String?
    var started = false
    var dayTask: Task<Void,Never>?
    let client: any MatchSource
    @Published var match: Match?
    @Published var error: String?
    @Published var updated: Date?
    @Published var busy = false
    @Published private(set) var selected = ""
    private let worker = MatchWorker()
    private var tracker = EventTracker()
    private var generation = UUID()
    private var earliest = Date.distantPast
    private var sleeping = false
    private var stopped = false
    private var baselineAfterSleep = false
    private var failures = 0
    var pendingDay: (date: Date, startup: Bool)?
    #if os(macOS)
    private var observers: [NSObjectProtocol] = []
    #endif
    @AppStorage("autoRefresh") var automatic = true
    @AppStorage("minimumInterval") var minimum = 30.0

    init(client: any MatchSource = LeagueClient()) {
        self.client = client
        #if os(macOS)
        let center = NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.sleep() }
        })
        observers.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.wake() }
        })
        #endif
    }
    func sleep() {
        dayTask?.cancel()
        baselineAfterSleep = true
        sleeping = true
        worker.cancel()
        busy = false
    }
    func wake() {
        guard sleeping else { return }
        sleeping = false
        if let pendingDay { loadDay(pendingDay.date, startup: pendingDay.startup) }
        if automatic && !stopped && RefreshPolicy.delay(match, minimum: minimum) != nil { restart() }
    }
    func choose(_ input: String) {
        guard let id = Site.matchID(input) else { error = "Enter a match ID or an official match URL."; return }
        if id == selected { refresh(); return }
        selected = id
        UserDefaults.standard.set(id, forKey: "lastMatch")
        match = nil
        updated = nil
        error = nil
        earliest = .distantPast
        failures = 0
        restart()
    }
    func refresh() {
        guard !busy, !sleeping else { return }
        if selected.isEmpty {
            Task { await client.resumeAccess(); loadDay(Date(), startup: true) }
            return
        }
        stopped = false
        restart(manual: true)
    }
    func settingsChanged() {
        if !automatic { if !busy { worker.cancel() }; return }
        if !busy && !stopped && RefreshPolicy.delay(match, minimum: minimum) != nil { restart() }
    }
    private func restart(manual: Bool = false) {
        worker.cancel()
        let token = UUID()
        generation = token
        busy = false
        guard !selected.isEmpty, !sleeping else { return }
        worker.replace { [self] in
            guard !Task.isCancelled else { return }
            var resumeRequested = manual
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(max(0, earliest.timeIntervalSinceNow)))
                    try Task.checkCancellation()
                    if resumeRequested {
                        await client.resumeAccess()
                        resumeRequested = false
                    }
                    busy = true
                    let result = try await client.match(selected)
                    guard generation == token, !Task.isCancelled else { return }
                    if result != match {
                        if match != nil && !baselineAfterSleep && UserDefaults.standard.bool(forKey: "updateSoundEnabled") {
                            UpdateSound.play()
                        }
                        let events = tracker.changes(from: baselineAfterSleep ? nil : match, to: result)
                        if Selection.rank(result, favorites: favorites) != nil { Alerts.send(events, for: result) }
                        match = result
                    }
                    baselineAfterSleep = false
                    updated = Date()
                    error = nil
                    failures = 0
                } catch {
                    guard generation == token, !Task.isCancelled else { return }
                    self.error = error.localizedDescription
                    failures = min(failures + 1, 7)
                    if case let SourceError.http(code, date) = error {
                        if let date { earliest = max(earliest, date) }
                        stopped = [403,429].contains(code)
                    }
                }
                busy = false
                earliest = max(earliest, Date().addingTimeInterval(failures == 0 ? 10 : 15 * pow(2, Double(failures))))
                guard automatic, !stopped, let interval = RefreshPolicy.delay(match, minimum: minimum) else { return }
                do { try await Task.sleep(for: .seconds(interval)) } catch { return }
            }
        }
    }
}
