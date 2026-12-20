import SwiftUI
import ScoreCore

struct History: View {
    let plays: [Play]
    let home: Team
    let away: Team
    var expands = false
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
                            row(play, team: team(for: play), latest: play.id == plays.first?.id)
                        }
                    }.scrollTargetLayout()
                }
                .frame(maxHeight: expands ? .infinity : 190)
                .scrollPosition(id: $visiblePlayID, anchor: .top)
            }
        }
        .frame(maxHeight: expands ? .infinity : nil, alignment: .top)
    }
    private func team(for play: Play) -> Team {
        let label = play.team.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
        func matches(_ team: Team) -> Bool {
            let name = team.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
                .filter { $0.isLetter || $0.isNumber }
            return label.count >= 2 && (name.contains(label) || label.contains(name))
        }
        if matches(home) { return home }
        if matches(away) { return away }

        guard let index = plays.firstIndex(where: { $0.id == play.id }),
              plays.indices.contains(index + 1),
              let current = play.points, let previous = plays[index + 1].points else { return home }
        if current.home > previous.home { return home }
        if current.away > previous.away { return away }
        return home
    }

    func row(_ play: Play, team: Team, latest: Bool) -> some View {
        let similarColors = home.hasSimilarBrandColor(to: away)
        let baseOpacity = similarColors ? (team.id == home.id ? 0.15 : 0.30) : 0.15
        return VStack(alignment: .leading, spacing: 2) {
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
        .background(team.brandColor.opacity(latest ? baseOpacity + 0.10 : baseOpacity),
                    in: RoundedRectangle(cornerRadius: 7))
        .id(play.id)
        .accessibilityElement(children: .combine)
    }
}

private extension Team {
    var brandRGB: (Double, Double, Double) {
        let key = (id + " " + name).lowercased()
        switch true {
        case key.contains("himeji") || name.contains("姫路"): return (0.88, 0.19, 0.48)
        case key.contains("aranmare") || name.contains("アランマーレ"): return (0.91, 0.38, 0.12)
        case key.contains("denso") || name.contains("デンソー"): return (0.78, 0.60, 0.08)
        case key.contains("astemo") || name.contains("Astemo"): return (0.13, 0.31, 0.55)
        case key.contains("gunma") || name.contains("群馬"): return (0.05, 0.40, 0.24)
        case key.contains("ageo") || name.contains("上尾"): return (0.10, 0.36, 0.63)
        case key.contains("nec") || name.contains("NEC"): return (0.80, 0.08, 0.16)
        case key.contains("kurobe") || name.contains("KUROBE"): return (0.00, 0.52, 0.67)
        case key.contains("pfu") || name.contains("PFU"): return (0.10, 0.30, 0.65)
        case key.contains("queenseis") || name.contains("刈谷"): return (0.67, 0.12, 0.18)
        case key.contains("saga") || name.contains("久光"): return (0.00, 0.47, 0.67)
        case key.contains("okayama") || name.contains("岡山"): return (0.10, 0.40, 0.25)
        case key.contains("marvelous") || name.contains("マーヴェラス"): return (0.70, 0.10, 0.20)
        case key.contains("toray") || name.contains("東レ"): return (0.12, 0.26, 0.50)
        case key.contains("sunbirds") || name.contains("サンバーズ"): return (0.75, 0.08, 0.14)
        case key.contains("bluteon") || name.contains("ブルテオン"): return (0.02, 0.31, 0.63)
        case key.contains("wolfdogs") || name.contains("ウルフドッグス"): return (0.08, 0.16, 0.30)
        case key.contains("stings") || name.contains("ジェイテクト"): return (0.76, 0.55, 0.05)
        case key.contains("blazers") || name.contains("ブレイザーズ"): return (0.74, 0.44, 0.08)
        case key.contains("greatbears") || name.contains("グレートベアーズ"): return (0.12, 0.18, 0.33)
        case key.contains("thunders") || name.contains("サンダーズ"): return (0.85, 0.42, 0.08)
        case key.contains("voreas") || name.contains("ヴォレアス"): return (0.72, 0.10, 0.16)
        case key.contains("nagano") || name.contains("長野"): return (0.12, 0.35, 0.62)
        case key.contains("fragolad") || name.contains("フラーゴラッド"): return (0.70, 0.12, 0.25)
        case key.contains("yellowstars") || name.contains("イエロースターズ"): return (0.73, 0.55, 0.06)
        case key.contains("tridents") || name.contains("トライデンツ"): return (0.08, 0.26, 0.48)
        default: return (0.30, 0.36, 0.43)
        }
    }

    var brandColor: Color { Color(red: brandRGB.0, green: brandRGB.1, blue: brandRGB.2) }

    func hasSimilarBrandColor(to other: Team) -> Bool {
        let a = brandRGB, b = other.brandRGB
        let red = a.0 - b.0, green = a.1 - b.1, blue = a.2 - b.2
        return red * red + green * green + blue * blue < 0.10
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
    let opacity: Double

    var body: some View {
        Text(number.map(String.init) ?? "")
            .font(.callout.bold().monospacedDigit())
            .frame(width: 32, height: 28)
            .background(number == nil ? Color.secondary.opacity(0.06) : color.opacity(opacity),
                        in: RoundedRectangle(cornerRadius: 5))
    }
}

struct RallyHistory: View {
    let match: Match
    @State private var selectedSet: Int?

    var body: some View {
        let sets = Set(match.plays.map(\.set)).sorted()
        let similarColors = match.home.hasSimilarBrandColor(to: match.away)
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
                            Text(match.home.name)
                                .frame(height: 28)
                                .background(match.home.brandColor.opacity(similarColors ? 0.14 : 0.18), in: RoundedRectangle(cornerRadius: 5))
                            Text(match.away.name)
                                .frame(height: 28)
                                .background(match.away.brandColor.opacity(similarColors ? 0.30 : 0.18), in: RoundedRectangle(cornerRadius: 5))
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
            let similarColors = match.home.hasSimilarBrandColor(to: match.away)
            VStack(spacing: 3) {
                RallyCell(number: home ? number : nil, color: match.home.brandColor,
                          opacity: similarColors ? 0.28 : 0.34)
                RallyCell(number: home ? nil : number, color: match.away.brandColor,
                          opacity: similarColors ? 0.48 : 0.34)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(home ? match.home.name : match.away.name), \(number)")
        }
    }
}
