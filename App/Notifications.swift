import SwiftUI
import UserNotifications
import AVFoundation

#if os(macOS)
@MainActor
struct UpdateSound {
    static let systemSounds = ["Basso", "Blow", "Bottle", "Frog", "Funk", "Glass", "Hero", "Morse", "Ping", "Pop", "Purr", "Sosumi", "Submarine", "Tink"]

    static func play(preview: Bool = false) {
        let name = UserDefaults.standard.string(forKey: "macUpdateSound") ?? "Glass"
        guard let sound = NSSound(named: name) else {
            NSLog("Unable to find system sound: %@", name)
            return
        }
        if !sound.play() {
            NSLog("Unable to play system sound: %@", name)
        }
    }
}
#else
enum UpdateSound {
    private static let worker = SoundWorker()
    private static let playbackThread: Thread = {
        let thread = Thread(target: worker, selector: #selector(SoundWorker.run), object: nil)
        thread.name = "UpdateSound.playback"
        thread.start()
        return thread
    }()

    static func play(preview: Bool = false) {
        let settings: [String: Any] = [
            "selection": UserDefaults.standard.integer(forKey: "updateSound"),
            "soundInSilentMode": preview || UserDefaults.standard.bool(forKey: "soundInSilentMode")
        ]
        worker.perform(#selector(SoundWorker.play(_:)), on: playbackThread, with: settings, waitUntilDone: false)
    }
}

private final class SoundWorker: NSObject {
    private var player: AVAudioPlayer?

    @objc func run() {
        let runLoop = RunLoop.current
        runLoop.add(Timer(timeInterval: 3600, repeats: true) { _ in }, forMode: .default)
        runLoop.run()
    }

    @objc func play(_ settings: [String: Any]) {
        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            if settings["soundInSilentMode"] as? Bool == true {
                try session.setCategory(.playback, options: .mixWithOthers)
            } else {
                try session.setCategory(.ambient)
            }
            try session.setActive(true)
        } catch {
            NSLog("Unable to activate update sound audio session: %@", error.localizedDescription)
            return
        }
        #endif
        playSound(settings["selection"] as? Int ?? 0)
    }

    private func playSound(_ selection: Int) {
        do {
            player = try AVAudioPlayer(data: Self.soundData(selection))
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
#endif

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
