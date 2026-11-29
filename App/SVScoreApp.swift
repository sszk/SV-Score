import SwiftUI
import ScoreCore

@main
struct SVScoreApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        Window("SV Score", id: "board") {
            Board().environmentObject(store)
        }.defaultSize(width: 420, height: 470)
        Settings { ScrollView { Favorites().padding() }.frame(width: 360, height: 320).environmentObject(store) }
    }
}
