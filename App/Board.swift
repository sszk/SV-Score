import SwiftUI
import ScoreCore

struct Board: View {
    @EnvironmentObject var store: Store
    @AppStorage("updateSoundEnabled") private var updateSoundEnabled = false
    @State private var picking = false
    @State private var input = ""
    @FocusState private var enteringMatch: Bool

    private var displayMatch: Match? {
        #if os(iOS)
        store.match ?? store.listings.first { $0.id == store.selected }
        #else
        store.match
        #endif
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
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Site.zone
        let anchorDate = match.start ?? store.listingsDate
        var matches = store.listings.filter { listed in
            guard let anchorDate else { return false }
            if let date = listed.start { return calendar.isDate(date, inSameDayAs: anchorDate) }
            guard let listingsDate = store.listingsDate else { return false }
            return calendar.isDate(listingsDate, inSameDayAs: anchorDate)
        }
        if !matches.contains(where: { $0.id == match.id }) { matches.append(match) }
        return matches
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
