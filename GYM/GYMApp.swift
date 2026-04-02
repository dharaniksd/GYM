import SwiftUI
import SwiftData

@main
struct GYMApp: App {
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(
                for: Exercise.self,
                     ExerciseMedia.self,
                     WorkoutTemplate.self,
                     TemplateItem.self,
                     WorkoutSession.self,
                     SessionExercise.self,
                     SetEntry.self
            )
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(container)
                .task {
                    await MainActor.run {
                        SeedData.insertIfNeeded(into: container.mainContext)
                    }
                }
        }
    }
}
