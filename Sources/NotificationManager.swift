import Foundation
import UserNotifications

public final class NotificationManager {
    // UNUserNotificationCenter crashes in a bare binary (no app bundle), as in `swift run`
    private let center: UNUserNotificationCenter? = Bundle.main.bundleIdentifier == nil ? nil : .current()

    public init() {}

    func requestAuthorization() {
        center?.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func showChime(at date: Date) {
        let time = Calendar.current.dateComponents([.hour, .minute], from: date)
        let content = UNMutableNotificationContent()
        content.title = "🔔 Hourly Chime"
        content.body = "It's \(ChimeSchedule.spokenTime(hour: time.hour ?? 0, minute: time.minute ?? 0))"
        content.sound = .default
        post(content, identifier: "hourly-chime-\(Date().timeIntervalSince1970)")
    }

    func showPomodoro(message: String) {
        let content = UNMutableNotificationContent()
        content.title = "🍅 Pomodoro"
        content.body = message
        content.sound = .default
        post(content, identifier: "pomodoro-\(Date().timeIntervalSince1970)")
    }

    func showEndOfDay() {
        let content = UNMutableNotificationContent()
        content.title = "Work day complete"
        content.body = "Time to wrap up. Great work today!"
        content.sound = .default
        post(content, identifier: "end-of-day-\(Date().timeIntervalSince1970)")
    }

    func showBedtime() {
        let content = UNMutableNotificationContent()
        content.title = "Time to sleep 🌙"
        content.body = "It's 12:20 AM. Close the laptop."
        content.sound = .default
        post(content, identifier: "bedtime-nudge-\(Date().timeIntervalSince1970)")
    }

    func showDailyStats(summary: String) {
        let content = UNMutableNotificationContent()
        content.title = "Today's Summary"
        content.body = "Today: \(summary)"
        content.sound = .default
        post(content, identifier: "daily-stats-\(Date().timeIntervalSince1970)")
    }

    private func post(_ content: UNNotificationContent, identifier: String) {
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        center?.add(request)
    }
}
