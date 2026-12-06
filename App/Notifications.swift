import SwiftUI
import UserNotifications
import AVFoundation

@MainActor
enum UpdateSound {
    private static var player: AVAudioPlayer?
    #if os(iOS)
    private static var playbackTask: Task<Void, Never>?
    #endif

    static func play() {
        #if os(iOS)
        playbackTask?.cancel()
        playbackTask = Task {
            await playOnIOS()
        }
        #else
        playSound()
        #endif
    }

    #if os(iOS)
    private static func playOnIOS() async {
        do {
            let session = AVAudioSession.sharedInstance()
            if UserDefaults.standard.bool(forKey: "soundInSilentMode") {
                try session.setCategory(.playback, options: .mixWithOthers)
            } else {
                try session.setCategory(.ambient)
            }
            if #available(iOS 27.0, *) {
                guard try await session.activate() else {
                    NSLog("Unable to activate audio session")
                    return
                }
            } else {
                try await Task.detached {
                    try AVAudioSession.sharedInstance().setActive(true)
                }.value
            }
        } catch {
            NSLog("Unable to activate audio session: %@", error.localizedDescription)
            return
        }
        guard !Task.isCancelled else { return }
        playSound()
    }
    #endif

    private static func playSound() {
        do {
            player = try AVAudioPlayer(data: soundData(UserDefaults.standard.integer(forKey: "updateSound")))
            if player?.play() != true {
                NSLog("Unable to play update sound")
            }
        } catch {
            NSLog("Unable to prepare update sound: %@", error.localizedDescription)
            player = nil
        }
    }

    private static func soundData(_ selection: Int) -> Data {
        let sampleRate = 22050
        let duration = 0.3
        let count = Int(Double(sampleRate) * duration)
        let frequencies: [Double] = [880, 660, 440]
        let frequency = frequencies.indices.contains(selection) ? frequencies[selection] : frequencies[0]
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            var value = value.littleEndian
            withUnsafeBytes(of: &value) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: "RIFF".utf8)
        append(UInt32(36 + count * 2))
        data.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(sampleRate)); append(UInt32(sampleRate * 2))
        append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: "data".utf8)
        append(UInt32(count * 2))
        for index in 0..<count {
            let time = Double(index) / Double(sampleRate)
            let envelope = min(1, time * 100) * exp(-time * (selection == 2 ? 20 : 8))
            let sample = sin(2 * .pi * frequency * time) * envelope * 0.3
            append(Int16(sample * Double(Int16.max)))
        }
        return data
    }
}

import ScoreCore

enum Alerts {
    static func key(_ event: MatchEvent) -> String {
        switch event {
        case .start: return "notifyStart"
        case .set: return "notifySet"
        case .finish: return "notifyFinish"
        }
    }
    static func send(_ events: [MatchEvent], for match: Match) {
        for event in events where UserDefaults.standard.bool(forKey: key(event)) {
            let content = UNMutableNotificationContent()
            content.title = event.title
            content.body = "\(match.home.name)  \(match.sets?.display ?? "–")  \(match.away.name)"
            let request = UNNotificationRequest(identifier: "\(match.id)-\(event.title)", content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request)
        }
    }
}

struct NotificationOptions: View {
    @AppStorage("notifyStart") var start = false
    @AppStorage("notifySet") var set = false
    @AppStorage("notifyFinish") var finish = false
    @State var message: String?
    var body: some View {
        Section("Favorite Team Notifications") {
            Toggle("Match Start", isOn: $start)
            Toggle("Set End", isOn: $set)
            Toggle("Match End", isOn: $finish)
            if let message { Text(message).font(.caption) }
        }.task(id: [start,set,finish]) {
            guard start || set || finish else { message = nil; return }
            do {
                let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])
                message = granted ? nil : "Allow SV Score alerts in System Settings → Notifications."
            } catch { message = error.localizedDescription }
        }
    }
}

#if os(iOS)
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }
}
#else
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !(UserDefaults.standard.object(forKey: "menuBar") as? Bool ?? true)
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
    }
}
#endif

extension AppDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }
}
