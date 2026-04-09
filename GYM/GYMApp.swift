import SwiftUI
import SwiftData

@main
struct FitSyncApp: App {
    let container: ModelContainer
    @State private var settings = UserSettings.shared

    init() {
        let schema = Schema([
            Exercise.self,
            ExerciseMedia.self,
            WorkoutTemplate.self,
            TemplateItem.self,
            WorkoutSession.self,
            SessionExercise.self,
            SetEntry.self,
            AttendanceRecord.self,
            PersonalRecord.self,
            WorkoutStats.self,
            WorkoutGoal.self,
            Achievement.self,
            WorkoutPlan.self,
            PlanWeek.self,
            PlanDay.self,
            PlanExerciseEntry.self
        ])

        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            allowsSave: true,
            cloudKitDatabase: .none
        )

        do {
            container = try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            // Schema migration failed — delete the old store and start fresh.
            // This only happens after adding new model properties during development.
            print("⚠️ SwiftData migration failed, recreating store: \(error)")  // captured by AppLogger in debug
            let storeURL = modelConfiguration.url
            try? FileManager.default.removeItem(at: storeURL)
            for ext in ["-wal", "-shm"] {
                let sidecar = storeURL.deletingPathExtension()
                    .appendingPathExtension(storeURL.pathExtension + ext)
                try? FileManager.default.removeItem(at: sidecar)
            }
            do {
                container = try ModelContainer(for: schema, configurations: [modelConfiguration])
            } catch {
                fatalError("Could not initialize ModelContainer even after store reset: \(error)")
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(container)
                .preferredColorScheme(settings.appTheme.colorScheme)
                .task {
                    await MainActor.run {
                        SeedData.insertIfNeeded(into: container.mainContext)
                    }
                    // Request notification permission and re-apply any saved reminders
                    await NotificationManager.shared.requestPermission()
                    NotificationManager.shared.reapplyReminderIfNeeded()
                    // Schedule inactivity reminder (fires if no workout logged in N days)
                    NotificationManager.shared.scheduleInactivityReminder(
                        afterDays: NotificationManager.shared.inactivityReminderDays
                    )
                }
        }
    }
}
