import AppKit
import SwiftUI
import ScoreCore

struct WindowOptions: NSViewRepresentable {
    let pinned, compact: Bool
    final class Host: NSView {
        var pinned = false
        var compact = false
        var lastMode: Bool?
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); configure() }
        func configure() {
            guard let window else { return }
            window.level = pinned ? .floating : .normal
            guard compact != lastMode else { return }
            let previous = lastMode
            lastMode = compact
            let key = compact ? "SVScoreCompact" : "SVScoreStandard"
            if let previous {
                window.saveFrame(usingName: previous ? "SVScoreCompact" : "SVScoreStandard")
            }
            window.setFrameAutosaveName("")
            if !window.setFrameUsingName(key), compact || previous != nil {
                window.setContentSize(compact ? NSSize(width: 280, height: 120) : NSSize(width: 420, height: 470))
            }
            window.setFrameAutosaveName(key)
        }
    }
    func makeNSView(context: Context) -> Host { Host() }
    func updateNSView(_ view: Host, context: Context) {
        view.pinned = pinned
        view.compact = compact
        DispatchQueue.main.async { view.configure() }
    }
}

struct CompactScore: View {
    @EnvironmentObject var store: Store
    var body: some View {
        VStack(spacing: 4) {
            if let m = store.match {
                Text([m.status.rawValue.uppercased(), m.activeSet.map { "SET \($0)" } ?? ""].filter { !$0.isEmpty }.joined(separator: " / ")).font(.caption.bold())
                HStack {
                    Text(m.home.name).frame(maxWidth: .infinity)
                    Text(m.lastPoints?.display ?? "–").font(.title.bold())
                    Text(m.away.name).frame(maxWidth: .infinity)
                }
                Text("Sets  \(m.sets?.display ?? "–")").font(.caption)
            } else { Text(store.busy ? "Loading match…" : "No match selected") }
            if let error = store.error { Text(error).font(.caption2).foregroundStyle(.orange).lineLimit(2) }
        }.monospacedDigit().padding(8).frame(minWidth: 265, minHeight: 74)
    }
}

struct DesktopBoard: View {
    @EnvironmentObject var store: Store
    @AppStorage("compact") private var compact = false
    @AppStorage("pinned") private var pinned = false
    var body: some View {
        Group {
            if compact { CompactScore() } else { Board() }
        }.toolbar {
            Button { compact.toggle() } label: { Image(systemName: compact ? "rectangle.expand.vertical" : "rectangle.compress.vertical") }
                .help(compact ? "Full scoreboard" : "Compact mode")
            Button { pinned.toggle() } label: { Image(systemName: pinned ? "pin.fill" : "pin") }.help("Always on Top")
            SettingsLink { Image(systemName: "gearshape") }.help("Settings")
        }.background(WindowOptions(pinned: pinned, compact: compact)).onAppear { store.start() }
    }
}

extension Store {
    var menuScore: String? {
        guard let m = match else { return nil }
        let reverse = favorites.first { $0 == m.home.id || $0 == m.away.id } == m.away.id
        func value(_ pair: Pair?) -> String {
            guard let pair else { return "–" }
            return reverse ? "\(pair.away)–\(pair.home)" : pair.display
        }
        return "\(reverse ? m.away.name : m.home.name) \(value(m.lastPoints)) \(reverse ? m.home.name : m.away.name) (\(value(m.sets)))"
    }
}

struct ScoreMenu: View {
    @EnvironmentObject var store: Store
    @Environment(\.openWindow) var openWindow
    @AppStorage("pinned") var pinned = false
    var body: some View {
        Text(store.menuScore ?? "No match selected")
        if store.error != nil { Text("Score unavailable or out of date") }
        Divider()
        Button("Open Scoreboard") {
            openWindow(id: "board")
            NSApp.activate(ignoringOtherApps: true)
        }
        Button("Refresh") { store.refresh() }.disabled(store.busy || store.loadingDay)
        Toggle("Always on Top", isOn: $pinned)
        Link("Open Official Website", destination: store.match?.officialURL ?? Site.root)
        SettingsLink { Text("Settings…") }
        Divider()
        Button("Quit SV Score") { NSApp.terminate(nil) }
    }
}

struct Preferences: View {
    @EnvironmentObject var store: Store
    @AppStorage("compact") var compact = false
    @AppStorage("pinned") var pinned = false
    @AppStorage("logos") var logos = true
    @AppStorage("lastPlay") var lastPlay = true
    @AppStorage("menuBar") var menuBar = true
    var body: some View {
        Form {
            Section("Scoreboard") {
                Toggle("Always on Top", isOn: $pinned)
                Toggle("Compact Mode", isOn: $compact)
                Toggle("Show in Menu Bar", isOn: $menuBar)
                Toggle("Show Team Logos", isOn: $logos)
                Toggle("Show Last Play", isOn: $lastPlay)
            }
            Section("Updates") {
                Toggle("Auto Refresh", isOn: $store.automatic).onChange(of: store.automatic) { store.settingsChanged() }
                Picker("Minimum Refresh Interval", selection: $store.minimum) {
                    ForEach([30,60,120,300], id: \.self) { Text("\($0) seconds").tag(Double($0)) }
                }.onChange(of: store.minimum) { store.settingsChanged() }
            }
            Section { Favorites() }
            NotificationOptions()
        }.formStyle(.grouped).frame(width: 400, height: 500)
    }
}
