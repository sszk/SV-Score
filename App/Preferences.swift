import SwiftUI

struct Preferences: View {
    @EnvironmentObject var store: Store
    @AppStorage("compact") var compact = false
    @AppStorage("pinned") var pinned = false
    @AppStorage("logos") var logos = true
    @AppStorage("lastPlay") var lastPlay = true
    @AppStorage("menuBar") var menuBar = true
    @AppStorage("updateSound") private var updateSound = 0
    #if os(iOS)
    @AppStorage("soundInSilentMode") private var soundInSilentMode = false
    #endif
    var body: some View {
        Form {
            Section("Scoreboard") {
                #if os(macOS)
                Toggle("Always on Top", isOn: $pinned)
                Toggle("Compact Mode", isOn: $compact)
                Toggle("Show in Menu Bar", isOn: $menuBar)
                #endif
                Toggle("Show Team Logos", isOn: $logos)
                Toggle("Show Last Play", isOn: $lastPlay)
            }
            Section("Updates") {
                Toggle("Auto Refresh", isOn: $store.automatic).onChange(of: store.automatic) { store.settingsChanged() }
                Picker("Minimum Refresh Interval", selection: $store.minimum) {
                    ForEach([30,60,120,300], id: \.self) { Text("\($0) seconds").tag(Double($0)) }
                }.onChange(of: store.minimum) { store.settingsChanged() }
            }
            Section("Update Sound") {
                Picker("Sound", selection: $updateSound) {
                    Text("Chime").tag(0)
                    Text("Bell").tag(1)
                    Text("Pop").tag(2)
                }
                Button("Preview Sound") { UpdateSound.play() }
                #if os(iOS)
                Toggle("Play in Silent Mode", isOn: $soundInSilentMode)
                #endif
            }
            Section { Favorites() }
            NotificationOptions()
        }.formStyle(.grouped)
        #if os(macOS)
        .frame(width: 400, height: 500)
        #endif
    }
}
