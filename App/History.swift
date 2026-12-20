import SwiftUI
import ScoreCore

struct History: View {
    let plays: [Play]
    let home: Team
    let away: Team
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
        let team = play.team == home.name ? home : away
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
        .background(team.brandColor.opacity(latest ? 0.18 : 0.09),
                    in: RoundedRectangle(cornerRadius: 7))
        .id(play.id)
        .accessibilityElement(children: .combine)
    }
}

private extension Team {
    var brandColor: Color {
        let key = (id + " " + name).lowercased()
        let rgb: (Double, Double, Double)
        switch true {
        case key.contains("himeji") || name.contains("姫路"): rgb = (0.88, 0.19, 0.48)
        case key.contains("aranmare") || name.contains("アランマーレ"): rgb = (0.91, 0.38, 0.12)
        case key.contains("denso") || name.contains("デンソー"): rgb = (0.78, 0.60, 0.08)
        case key.contains("astemo") || name.contains("Astemo"): rgb = (0.13, 0.31, 0.55)
        case key.contains("gunma") || name.contains("群馬"): rgb = (0.05, 0.40, 0.24)
        case key.contains("ageo") || name.contains("上尾"): rgb = (0.10, 0.36, 0.63)
        case key.contains("nec") || name.contains("NEC"): rgb = (0.80, 0.08, 0.16)
        case key.contains("kurobe") || name.contains("KUROBE"): rgb = (0.00, 0.52, 0.67)
        case key.contains("pfu") || name.contains("PFU"): rgb = (0.10, 0.30, 0.65)
        case key.contains("queenseis") || name.contains("刈谷"): rgb = (0.67, 0.12, 0.18)
        case key.contains("saga") || name.contains("久光"): rgb = (0.00, 0.47, 0.67)
        case key.contains("okayama") || name.contains("岡山"): rgb = (0.10, 0.40, 0.25)
        case key.contains("marvelous") || name.contains("マーヴェラス"): rgb = (0.70, 0.10, 0.20)
        case key.contains("toray") || name.contains("東レ"): rgb = (0.12, 0.26, 0.50)
        case key.contains("sunbirds") || name.contains("サンバーズ"): rgb = (0.75, 0.08, 0.14)
        case key.contains("bluteon") || name.contains("ブルテオン"): rgb = (0.02, 0.31, 0.63)
        case key.contains("wolfdogs") || name.contains("ウルフドッグス"): rgb = (0.08, 0.16, 0.30)
        case key.contains("stings") || name.contains("ジェイテクト"): rgb = (0.76, 0.55, 0.05)
        case key.contains("blazers") || name.contains("ブレイザーズ"): rgb = (0.74, 0.44, 0.08)
        case key.contains("greatbears") || name.contains("グレートベアーズ"): rgb = (0.12, 0.18, 0.33)
        case key.contains("thunders") || name.contains("サンダーズ"): rgb = (0.85, 0.42, 0.08)
        case key.contains("voreas") || name.contains("ヴォレアス"): rgb = (0.72, 0.10, 0.16)
        case key.contains("nagano") || name.contains("長野"): rgb = (0.12, 0.35, 0.62)
        case key.contains("fragolad") || name.contains("フラーゴラッド"): rgb = (0.70, 0.12, 0.25)
        case key.contains("yellowstars") || name.contains("イエロースターズ"): rgb = (0.73, 0.55, 0.06)
        case key.contains("tridents") || name.contains("トライデンツ"): rgb = (0.08, 0.26, 0.48)
        default: rgb = (0.30, 0.36, 0.43)
        }
        return Color(red: rgb.0, green: rgb.1, blue: rgb.2)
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
                            Text(match.home.name)
                                .frame(height: 28)
                                .background(match.home.brandColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
                            Text(match.away.name)
                                .frame(height: 28)
                                .background(match.away.brandColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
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
                RallyCell(number: home ? number : nil, color: match.home.brandColor)
                RallyCell(number: home ? nil : number, color: match.away.brandColor)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(home ? match.home.name : match.away.name), \(number)")
        }
    }
}
