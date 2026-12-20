import SwiftUI
import ScoreCore

struct History: View {
    let plays: [Play]
    @State private var visiblePlayID: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("PLAY HISTORY").font(.caption.bold()).foregroundStyle(.secondary)
            if plays.isEmpty {
                Text("No plays recorded").font(.caption).foregroundStyle(.secondary)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 7) {
                        ForEach(plays) { play in
                            row(play, latest: play.id == plays.first?.id)
                        }
                    }.scrollTargetLayout()
                }
                .frame(maxHeight: 190)
                .scrollPosition(id: $visiblePlayID, anchor: .top)
            }
        }
    }
    func row(_ play: Play, latest: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(["Set \(play.set)",play.score,play.team].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(latest ? .primary : .secondary)
                if latest {
                    Text("LATEST").font(.system(size: 9, weight: .bold)).foregroundStyle(.tint)
                }
            }
            Text([play.player,play.action].filter { !$0.isEmpty }.joined(separator: "  "))
                .font(latest ? .headline : .callout)
        }
        .padding(.horizontal, latest ? 9 : 0)
        .padding(.vertical, latest ? 7 : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(latest ? Color.accentColor.opacity(0.12) : .clear,
                    in: RoundedRectangle(cornerRadius: 7))
        .id(play.id)
        .accessibilityElement(children: .combine)
    }
}

struct TeamLogo: View {
    let url: URL?
    @State private var logo: Image?
    var body: some View {
        Group {
            if let logo { logo.resizable().scaledToFit() }
            else { Color.clear }
        }.frame(width: 36, height: 36).accessibilityHidden(true).task(id: url) {
            logo = nil
            guard let url else { return }
            var request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad)
            request.setValue("SV Score/1.0 (team logo)", forHTTPHeaderField: "User-Agent")
            if let (data,response) = try? await URLSession.shared.data(for: request),
               (response as? HTTPURLResponse)?.statusCode == 200, !Task.isCancelled {
                #if os(iOS)
                logo = UIImage(data: data).map { Image(uiImage: $0) }
                #else
                logo = NSImage(data: data).map { Image(nsImage: $0) }
                #endif
            }
        }
    }
}

private struct RallyCell: View {
    let number: Int?
    let color: Color

    var body: some View {
        Text(number.map(String.init) ?? "")
            .font(.callout.bold().monospacedDigit())
            .frame(width: 32, height: 28)
            .background(number == nil ? Color.secondary.opacity(0.06) : color.opacity(0.23),
                        in: RoundedRectangle(cornerRadius: 5))
    }
}

struct RallyHistory: View {
    let match: Match
    @State private var selectedSet: Int?

    var body: some View {
        let sets = Set(match.plays.map(\.set)).sorted()
        if let latest = sets.last {
            let set = selectedSet.flatMap { sets.contains($0) ? $0 : nil } ?? latest
            let rallies = match.rallies(in: set)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("SCORING ORDER").font(.caption.bold()).foregroundStyle(.secondary)
                    Spacer()
                    Picker("Set", selection: Binding(get: { set }, set: { selectedSet = $0 == latest ? nil : $0 })) {
                        ForEach(sets, id: \.self) { Text("Set \($0)").tag($0) }
                    }.labelsHidden().pickerStyle(.menu)
                }
                if rallies.isEmpty {
                    Text("No points recorded").font(.caption).foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 6) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(match.home.name).frame(height: 28)
                            Text(match.away.name).frame(height: 28)
                        }.font(.caption.bold()).lineLimit(1).frame(maxWidth: 90, alignment: .leading)
                        ScrollView(.horizontal) {
                            HStack(spacing: 3) {
                                ForEach(rallies.indices, id: \.self) { index in
                                    column(rallies[index])
                                }
                            }
                        }.defaultScrollAnchor(.trailing).id(set)
                    }
                }
            }
        }
    }

    @ViewBuilder private func column(_ rally: Rally) -> some View {
        switch rally {
        case .gap:
            Text("…").frame(width: 32, height: 59).accessibilityLabel("Scoring order unavailable")
        case .home(let number), .away(let number):
            let home = rally == .home(number)
            VStack(spacing: 3) {
                RallyCell(number: home ? number : nil, color: .blue)
                RallyCell(number: home ? nil : number, color: .orange)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(home ? match.home.name : match.away.name), \(number)")
        }
    }
}
