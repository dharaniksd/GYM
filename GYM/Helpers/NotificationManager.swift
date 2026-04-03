import Foundation
import UserNotifications

/// Manages all local notifications for the GYM app
@Observable
final class NotificationManager {
    static let shared = NotificationManager()

    var isAuthorized = false

    private init() {
        Task { await checkAuthorizationStatus() }
    }

    // MARK: - Permission

    func requestPermission() async {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            await MainActor.run { isAuthorized = granted }
        } catch {
            print("Notification permission error: \(error.localizedDescription)")
        }
    }

    func checkAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        await MainActor.run {
            isAuthorized = settings.authorizationStatus == .authorized
        }
    }

    // MARK: - Rest Timer Notification

    /// Schedule a notification to fire after `seconds` when app is backgrounded
    func scheduleRestTimerNotification(afterSeconds seconds: Int, exerciseName: String, nextSetNumber: Int) {
        guard isAuthorized, seconds > 0 else { return }

        // Cancel any existing rest timer notification first
        cancelRestTimerNotification()

        let content = UNMutableNotificationContent()
        content.title = "Rest Complete 💪"
        content.body = "Time to start Set \(nextSetNumber) of \(exerciseName)!"
        content.sound = .default
        if #available(iOS 15.0, *) {
            content.interruptionLevel = .timeSensitive
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
        let request = UNNotificationRequest(identifier: "rest_timer", content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Failed to schedule rest timer notification: \(error.localizedDescription)")
            }
        }
    }

    func cancelRestTimerNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["rest_timer"])
    }

    // MARK: - Workout Reminder Notification

    /// Schedule a repeating daily workout reminder for specified weekdays (1=Sun … 7=Sat)
    func scheduleWorkoutReminder(hour: Int, minute: Int, weekdays: [Int]) {
        cancelWorkoutReminder()
        guard isAuthorized else { return }

        for day in weekdays {
            var components = DateComponents()
            components.hour = hour
            components.minute = minute
            components.weekday = day

            let content = UNMutableNotificationContent()
            content.title = "Gym Time! 🏋️"
            content.body = "Time for your workout. Let's crush it today!"
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            let request = UNNotificationRequest(
                identifier: "workout_reminder_day_\(day)",
                content: content,
                trigger: trigger
            )
            UNUserNotificationCenter.current().add(request) { error in
                if let error = error {
                    print("Failed to schedule workout reminder for day \(day): \(error.localizedDescription)")
                }
            }
        }
    }

    func cancelWorkoutReminder() {
        let ids = (1...7).map { "workout_reminder_day_\($0)" }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    // MARK: - UserDefaults keys for reminder prefs

    static let reminderEnabledKey = "workoutReminderEnabled"
    static let reminderHourKey    = "workoutReminderHour"
    static let reminderMinuteKey  = "workoutReminderMinute"
    static let reminderDaysKey    = "workoutReminderDays"

    var reminderEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Self.reminderEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.reminderEnabledKey) }
    }

    var reminderHour: Int {
        get {
            let v = UserDefaults.standard.integer(forKey: Self.reminderHourKey)
            return v > 0 ? v : 7
        }
        set { UserDefaults.standard.set(newValue, forKey: Self.reminderHourKey) }
    }

    var reminderMinute: Int {
        get { UserDefaults.standard.integer(forKey: Self.reminderMinuteKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.reminderMinuteKey) }
    }

    /// Weekdays as [Int] where 1=Sun, 2=Mon … 7=Sat
    var reminderWeekdays: [Int] {
        get {
            let saved = UserDefaults.standard.array(forKey: Self.reminderDaysKey) as? [Int]
            return saved ?? [2, 4, 6] // Mon, Wed, Fri
        }
        set { UserDefaults.standard.set(newValue, forKey: Self.reminderDaysKey) }
    }

    /// Re-applies the saved reminder schedule (call on app launch if enabled)
    func reapplyReminderIfNeeded() {
        guard reminderEnabled else { return }
        scheduleWorkoutReminder(hour: reminderHour, minute: reminderMinute, weekdays: reminderWeekdays)
    }
}
