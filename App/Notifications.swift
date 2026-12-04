import SwiftUI
import UserNotifications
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
