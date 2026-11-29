import SwiftUI
import ScoreCore

@main
struct SVScoreApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var store = Store()
    @AppStorage("menuBar") private var menuBar = true
    var body: some Scene {
        Window("SV Score", id: "board") {
            DesktopBoard().environmentObject(store)
        }.defaultSize(width: 420, height: 470)
        Settings { Preferences().environmentObject(store) }
        MenuBarExtra(isInserted: $menuBar) {
            ScoreMenu().environmentObject(store)
        } label: {
            if let score = store.menuScore { Text(score) }
            else { Image(systemName: "volleyball") }
        }
    }
}
