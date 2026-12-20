import SwiftUI
import ScoreCore

struct Board: View {
    @EnvironmentObject var store: Store
    @AppStorage("updateSoundEnabled") private var updateSoundEnabled = false
    @State private var picking = false
    @State private var input = ""
    @FocusState private var enteringMatch: Bool

    private var displayMatch: Match? {
        store.match ?? store.listings.first { $0.id == store.selected }
    }

    private func openMatch() {
        enteringMatch = false
        store.choose(input)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Button { picking = true } label: {
                    Label("Choose match", systemImage: "calendar")
                        .labelStyle(.iconOnly)
                        #if os(iOS)
                        .frame(minWidth: 44, minHeight: 44)
                        #endif
                }.help("Choose match")
                TextField("Match ID or official URL", text: $input)
                    #if os(iOS)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    #endif
                    .focused($enteringMatch).onSubmit(openMatch)
                Button("Open", action: openMatch).disabled(input.isEmpty)
                MatchNavigationButtons()
            }
            if let match = displayMatch {
                #if os(iOS)
                MatchCarousel(match: match)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                #else
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Score(match: match)
                        RallyHistory(match: match).id(match.id)
                        History(plays: match.plays, home: match.home, away: match.away).id(match.id)
                    }.frame(maxWidth: .infinity)
                }
                #endif
            } else {
                ContentUnavailableView(store.busy || store.loadingDay ? "Loading match…" : "Select a match", systemImage: "volleyball")
            }
            if displayMatch == nil { Spacer(minLength: 0) }
            if let error = store.error {
                Text((store.match == nil ? "" : "Showing last score. ") + error).foregroundStyle(.orange).font(.caption).textSelection(.enabled)
            }
            HStack {
                Link("Source: SV.LEAGUE", destination: store.match?.officialURL ?? Site.root)
                Spacer()
                if let date = store.updated { Text("Updated \(date.formatted(date: .omitted, time: .standard))") }
                Button { updateSoundEnabled.toggle() } label: {
                    Label(updateSoundEnabled ? "Mute update sounds" : "Enable update sounds", systemImage: updateSoundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .labelStyle(.iconOnly)
                        #if os(iOS)
                        .frame(minWidth: 44, minHeight: 44)
                        #endif
                }.help(updateSoundEnabled ? "Mute update sounds" : "Enable update sounds")
                Button { store.refresh() } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .labelStyle(.iconOnly)
                        #if os(iOS)
                        .frame(minWidth: 44, minHeight: 44)
                        #endif
                }
                    .help("Refresh").disabled(store.busy || store.loadingDay)
            }.font(.caption)
        }.padding()
        #if os(macOS)
        .frame(minWidth: 350, minHeight: 360)
        #endif
        .sheet(isPresented: $picking) { Matches().environmentObject(store) }.onAppear { store.start() }
    }
}

#if os(iOS)
private struct MatchCarousel: View {
    @EnvironmentObject private var store: Store
    let match: Match

    private var pages: [Match] {
        store.sameDayMatches(around: match)
    }

    var body: some View {
        TabView(selection: Binding(
            get: { store.selected },
            set: { id in if id != store.selected { store.choose(id) } }
        )) {
            ForEach(pages) { page in
                let displayedMatch = page.id == store.match?.id ? match : page
                VStack(alignment: .leading, spacing: 14) {
                    Score(match: displayedMatch)
                    RallyHistory(match: displayedMatch).id(page.id)
                    History(plays: displayedMatch.plays, home: displayedMatch.home,
                            away: displayedMatch.away, expands: true)
                        .id(page.id)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .tag(page.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
#endif

private struct MatchNavigationButtons: View {
    @EnvironmentObject private var store: Store

    private var state: (matches: [Match], index: Int)? {
        guard let match = store.match ?? store.listings.first(where: { $0.id == store.selected }) else { return nil }
        let matches = store.sameDayMatches(around: match)
        guard let index = matches.firstIndex(where: { $0.id == store.selected }) else { return nil }
        return (matches, index)
    }

    var body: some View {
        HStack(spacing: 2) {
            button(direction: -1)
            button(direction: 1)
        }
    }

    @ViewBuilder private func button(direction: Int) -> some View {
        let current = state
        let destination = current.map { $0.index + direction }
        let enabled = current.map { $0.matches.indices.contains($0.index + direction) } ?? false
        Button {
            guard let current, let destination, current.matches.indices.contains(destination) else { return }
            store.choose(current.matches[destination].id)
        } label: {
            Image(systemName: "triangle.fill")
                .font(.system(size: 9, weight: .bold))
                .rotationEffect(.degrees(direction < 0 ? -90 : 90))
                .frame(width: 30, height: 30)
                #if os(iOS)
                .frame(width: 44, height: 44)
                #endif
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .help(direction < 0 ? "Previous match" : "Next match")
        .accessibilityLabel(direction < 0 ? "Previous match" : "Next match")
        .disabled(!enabled)
    }
}

struct Score: View {
    @AppStorage("logos") var logos = true
    let match: Match
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text([match.league, match.round].filter { !$0.isEmpty }.joined(separator: " / "))
                Spacer()
                Text(match.status.rawValue.uppercased()).foregroundStyle(match.status == .live ? Color.red : .secondary)
            }.font(.caption.bold())
            if let start = match.start { Text(start.formatted(date: .abbreviated, time: .shortened) + " · " + match.venue).font(.caption).foregroundStyle(.secondary) }
            HStack {
                side(match.home, match.lastPoints?.home)
                VStack {
                    Text(match.activeSet.map { "SET \($0)" } ?? "SETS").font(.caption)
                    Text(match.sets?.display ?? "–").font(.title3.bold())
                }.frame(width: 70)
                side(match.away, match.lastPoints?.away)
            }
            Divider()
            Grid(horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    Text("TEAM")
                    ForEach(1...5, id: \.self) { Text("\($0)") }
                    Text("SET")
                }.font(.caption.bold()).foregroundStyle(.secondary)
                ForEach([true,false], id: \.self) { home in
                    GridRow {
                        Text(home ? match.home.name : match.away.name).gridColumnAlignment(.leading)
                        ForEach(0..<5) { index in
                            let pair = match.points.indices.contains(index) ? match.points[index] : nil
                            Text(pair.map { String(home ? $0.home : $0.away) } ?? "–")
                                .foregroundStyle(match.activeSet == index + 1 ? Color.accentColor : .primary)
                        }
                        Text(match.sets.map { String(home ? $0.home : $0.away) } ?? "–").bold()
                    }
                }
            }.font(.callout)
        }.monospacedDigit()
    }
    func side(_ team: Team, _ points: Int?) -> some View {
        VStack {
            if logos { TeamLogo(url: team.logo) }
            Text(team.name).font(.headline).lineLimit(1)
            Text(points.map(String.init) ?? "–").font(.system(size: 48, weight: .bold, design: .rounded))
                .contentTransition(.numericText()).animation(.easeOut(duration: 0.18), value: points)
        }.frame(maxWidth: .infinity)
    }
}
