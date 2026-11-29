import SwiftUI
import ScoreCore

@main
struct SVScoreApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        Window("SV Score", id: "board") {
            Board().environmentObject(store)
        }.defaultSize(width: 420, height: 470)
    }
}
