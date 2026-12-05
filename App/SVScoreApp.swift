import SwiftUI
import ScoreCore

@main
struct SVScoreApp: App {
    @StateObject private var store = Store()
    #if os(iOS)
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.scenePhase) private var phase
    @AppStorage("keepScreenAwake") private var keepScreenAwake = false

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                Board()
                    .navigationTitle("SV Score")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        Button {
                            keepScreenAwake.toggle()
                        } label: {
                            Label("Keep Screen Awake", systemImage: keepScreenAwake ? "moon.zzz.fill" : "moon.zzz")
                        }
                        .accessibilityValue(keepScreenAwake ? "On" : "Off")
                        NavigationLink {
                            Preferences().navigationTitle("Settings")
                        } label: {
                            Label("Settings", systemImage: "gearshape")
                        }
                    }
            }.environmentObject(store)
                .onChange(of: keepScreenAwake, initial: true) {
                    UIApplication.shared.isIdleTimerDisabled = keepScreenAwake
                }
        }.onChange(of: phase) {
            if phase == .background { store.sleep() }
            if phase == .active { store.wake() }
        }
    }
    #else
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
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
    #endif
}
