import SwiftUI
import ScoreCore

extension Store {
    var favorites: [String] { favoriteList.split(separator: ",").map(String.init) }

    func sameDayMatches(around match: Match) -> [Match] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Site.zone
        let anchorDate = match.start ?? listingsDate
        var matches = listings.filter { listed in
            guard let anchorDate else { return false }
            if let date = listed.start { return calendar.isDate(date, inSameDayAs: anchorDate) }
            guard let listingsDate else { return false }
            return calendar.isDate(listingsDate, inSameDayAs: anchorDate)
        }
        guard !matches.contains(where: { $0.id == match.id }) else { return matches }
        if let start = match.start,
           let index = matches.firstIndex(where: { candidate in
               candidate.start.map { $0 > start } ?? false
           }) {
            matches.insert(match, at: index)
        } else {
            matches.append(match)
        }
        return matches
    }

    func setFavorites(_ ids: [String]) {
        objectWillChange.send()
        favoriteList = ids.joined(separator: ",")
    }
    func start() {
        guard !started else { return }
        started = true
        loadDay(Date(), startup: true)
    }
    func loadDay(_ day: Date, startup: Bool = false) {
        dayTask?.cancel()
        if startup { error = nil }
        pendingDay = (day, startup)
        loadingDay = true
        dayError = nil
        listings = []
        listingsDate = nil
        dayTask = Task {
            defer {
                if !Task.isCancelled {
                    loadingDay = false
                    pendingDay = nil
                }
            }
            do {
                let matches = try await client.schedule(on: day)
                try Task.checkCancellation()
                listings = matches
                listingsDate = day
                if startup && selected.isEmpty {
                    var preferred = Selection.preferred(matches, favorites: favorites, previous: UserDefaults.standard.string(forKey: "lastMatch"))
                    if preferred == nil { preferred = try await client.nextFavorite(favorites) }
                    try Task.checkCancellation()
                    if selected.isEmpty, let preferred { choose(preferred.id) }
                }
            } catch {
                guard !Task.isCancelled else { return }
                dayError = error.localizedDescription
                if startup && selected.isEmpty { self.error = dayError }
            }
        }
    }
}

struct Matches: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var day = Date()
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                DatePicker("Match date (JST)", selection: $day, displayedComponents: .date)
                    .environment(\.timeZone, Site.zone).onChange(of: day) { store.loadDay(day) }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            if store.loadingDay { ProgressView().controlSize(.small) }
            if let error = store.dayError {
                Text(error)
                Button("Retry") { Task { await store.client.resumeAccess(); store.loadDay(day) } }
            } else if store.listings.isEmpty && !store.loadingDay { Text("No matches on this date.").foregroundStyle(.secondary) }
            List(store.listings) { match in
                Button {
                    store.choose(match.id)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(match.home.name)  vs  \(match.away.name)").bold()
                        Text([match.league, match.start.map { $0.formatted(date: .omitted, time: .shortened) } ?? "", match.status.rawValue, match.sets?.display ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption)
                    }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }.padding()
        #if os(macOS)
        .frame(width: 390, height: 390)
        #endif
        .onAppear { store.loadDay(day) }
    }
}

struct Favorites: View {
    @EnvironmentObject var store: Store
    @State private var teams: [Team] = []
    @State private var error: String?
    @State private var attempt = 0
    var body: some View {
        VStack(alignment: .leading) {
            Text("Favorite Teams").font(.headline)
            ForEach(Array(store.favorites.enumerated()), id: \.element) { index, id in
                HStack {
                    Text(teams.first { $0.id == id }?.name ?? (id == "himeji" ? "ヴィクトリーナ姫路" : id))
                    Spacer()
                    Button { var ids = store.favorites; ids.swapAt(index, index - 1); store.setFavorites(ids) } label: { Image(systemName:"arrow.up") }.disabled(index == 0).help("Raise priority")
                    Button { store.setFavorites(store.favorites.filter { $0 != id }) } label: { Image(systemName:"minus") }.help("Remove favorite")
                }
            }
            Menu("Add Team") {
                ForEach(teams.filter { !store.favorites.contains($0.id) }) { team in
                    Button(team.name) { store.setFavorites(store.favorites + [team.id]) }
                }
            }.disabled(teams.isEmpty)
            if let error { Text(error).font(.caption); Button("Retry") { attempt += 1 } }
        }.buttonStyle(.borderless).task(id: attempt) {
            do {
                if attempt > 0 { await store.client.resumeAccess() }
                teams = try await store.client.teams()
                error = nil
            } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        }
    }
}
