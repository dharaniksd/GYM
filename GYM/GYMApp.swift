import SwiftUI
import SwiftData

@main
struct GYMApp: App {
    let container: ModelContainer
    @State private var settings = UserSettings.shared

    init() {
        do {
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
                WorkoutStats.self
            ])
            let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            container = try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not initialize ModelContainer: \(error)")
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
                }
        }
    }
}
