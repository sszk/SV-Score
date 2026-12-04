import SwiftUI
import ScoreCore

struct History: View {
    let plays: [Play]
    @State var expanded = false
    var body: some View {
        if let latest = plays.first {
            VStack(alignment: .leading, spacing: 5) {
                Text("LAST PLAY").font(.caption.bold()).foregroundStyle(.secondary)
                row(latest)
                DisclosureGroup("Play History", isExpanded: $expanded) {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 7) {
                            ForEach(plays) { row($0) }
                        }
                    }.frame(maxHeight: 140)
                }.font(.caption)
            }
        }
    }
    func row(_ play: Play) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(["Set \(play.set)",play.score,play.team].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.caption).foregroundStyle(.secondary)
            Text([play.player,play.action].filter { !$0.isEmpty }.joined(separator: "  ")).font(.callout)
        }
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
