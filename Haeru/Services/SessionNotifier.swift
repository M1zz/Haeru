import Foundation
import UserNotifications

/// Schedules the exit alerts for an active foraging session.
enum SessionNotifier {
    private static let prefix = "haeru.session."

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        default:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        }
    }

    struct Alert {
        let id: String
        let date: Date
        let title: String
        let body: String
    }

    /// What to say and when, for one trip onto the flat. Moments already past are left out.
    static func alerts(for window: LowTideWindow, station: Station, now: Date) -> [Alert] {
        let time = Formatters.time
        let all: [(id: String, date: Date, title: String, body: String)] = [
            ("low", window.low.date, String(localized: "간조예요 · 지금부터 물이 들어와요"),
             String(localized: "\(station.displayName) 기준 철수 마감은 \(time.string(from: window.exitDeadline))이에요. 슬슬 돌아갈 방향을 확인하세요.")),
            ("minus30", window.exitDeadline.addingTimeInterval(-30 * 60), String(localized: "철수 30분 전"),
             String(localized: "\(time.string(from: window.exitDeadline))까지 밖으로 나와야 해요. 지금 철수를 시작하세요.")),
            ("minus15", window.exitDeadline.addingTimeInterval(-15 * 60), String(localized: "철수 15분 전"),
             String(localized: "물이 빠르게 차오르고 있어요. 갯골 쪽부터 피해서 나오세요.")),
            ("deadline", window.exitDeadline, String(localized: "철수 마감 · 지금 바로 나오세요"),
             String(localized: "더 머물면 고립될 수 있어요. 위급하면 \(station.country.emergencyNumber)에 신고하세요.")),
        ]
        return all.filter { $0.date > now }.map { Alert(id: $0.id, date: $0.date, title: $0.title, body: $0.body) }
    }

    static func schedule(for window: LowTideWindow, station: Station, now: Date = .now) async {
        cancelAll()
        let center = UNUserNotificationCenter.current()

        for alert in alerts(for: window, station: station, now: now) {
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = .default
            content.interruptionLevel = .timeSensitive
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: alert.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: prefix + alert.id, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    static func cancelAll() {
        let ids = ["low", "minus30", "minus15", "deadline"].map { prefix + $0 }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }
}
