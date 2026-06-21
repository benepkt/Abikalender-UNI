import Foundation
import UserNotifications

enum NotificationManager {

    // MARK: - Authorization

    static func requestAuthorizationIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            // Handle error if needed
        }
    }

    // MARK: - Exams

    static func rescheduleExamNotifications(for exams: [Exam]) async {
        // Entferne bestehende "exam-" Requests und plane neu
        await removePendingRequests(withPrefix: "exam-")
        for exam in exams {
            await scheduleExamReminders(for: exam)
        }
    }

    private static func scheduleExamReminders(for exam: Exam) async {
        let center = UNUserNotificationCenter.current()
        let calendar = Calendar.current
        let examDate = exam.date

        func schedule(title: String, body: String, date: Date, idSuffix: String) async {
            guard date > Date() else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default

            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(
                identifier: "exam-\(exam.id.uuidString)-\(idSuffix)",
                content: content,
                trigger: trigger
            )
            do {
                try await center.add(request)
            } catch {
                // Handle error if needed
            }
        }

        // 14 Tage vorher 18:00
        if let d14 = calendar.date(byAdding: .day, value: -14, to: examDate),
           let d14t = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: d14) {
            await schedule(
                title: "Noch 14 Tage – \(exam.subject.name)",
                body: "Plane deine Woche. Kleine Schritte bringen dich ans Ziel.",
                date: d14t, idSuffix: "d14"
            )
        }
        // 7 Tage vorher 18:00
        if let d7 = calendar.date(byAdding: .day, value: -7, to: examDate),
           let d7t = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: d7) {
            await schedule(
                title: "Noch 7 Tage – \(exam.subject.name)",
                body: "Kurze Wiederholung heute? Ein Blick in deine Notizen lohnt sich.",
                date: d7t, idSuffix: "d7"
            )
        }
        // 1 Tag vorher 18:00
        if let d1 = calendar.date(byAdding: .day, value: -1, to: examDate),
           let d1t = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: d1) {
            await schedule(
                title: "Morgen ist \(exam.subject.name)",
                body: "Checkliste prüfen und früh schlafen – du schaffst das!",
                date: d1t, idSuffix: "d1"
            )
        }
        // Am Tag 07:30
        if let morning = calendar.date(bySettingHour: 7, minute: 30, second: 0, of: examDate) {
            await schedule(
                title: "Heute: \(exam.subject.name)",
                body: "Viel Erfolg! Kurz wiederholen – dann durchatmen.",
                date: morning, idSuffix: "day"
            )
        }
    }

    // MARK: - Learning Events

    static func scheduleLearningEventReminder(for event: LearningEvent, minutesBefore: Int = 30) async {
        let center = UNUserNotificationCenter.current()
        let fireDate = event.date.addingTimeInterval(TimeInterval(-minutesBefore * 60))
        guard fireDate > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "In \(minutesBefore) Min: \(event.type.displayName)"
        content.body = "\(event.subject.name) – \(title(for: event))"
        content.sound = .default

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(
            identifier: "event-\(event.id.uuidString)-m\(minutesBefore)",
            content: content,
            trigger: trigger
        )
        do {
            try await center.add(request)
        } catch {
            // Handle error if needed
        }
    }

    private static func title(for event: LearningEvent) -> String {
        if let t = event.curriculumTopics.first, !t.isEmpty { return t }
        return "\(event.subject.name)"
    }

    // MARK: - Daily Focus Reminder

    static func scheduleDailyFocusReminder(hour: Int, minute: Int) async {
        // Entferne alte Focus-Reminder und plane neu
        await removePendingRequests(withPrefix: "focus-daily-")

        let content = UNMutableNotificationContent()
        content.title = "Fokus‑Session starten?"
        content.body = "25 Minuten reichen! Starte jetzt deine Lern‑Session."
        content.sound = .default

        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(
            identifier: "focus-daily-\(hour)-\(minute)",
            content: content,
            trigger: trigger
        )
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            // Handle error if needed
        }
    }

    static func cancelDailyFocusReminder() async {
        await removePendingRequests(withPrefix: "focus-daily-")
    }

    // MARK: - Helpers

    private static func removePendingRequests(withPrefix prefix: String) async {
        let center = UNUserNotificationCenter.current()
        let requests = await center.pendingNotificationRequests()
        let ids = requests
            .filter { $0.identifier.hasPrefix(prefix) }
            .map { $0.identifier }
        await center.removePendingNotificationRequests(withIdentifiers: ids)
    }
}
