import Foundation
import SwiftData

// MARK: - Codable Export Models

struct ExportedSetEntry: Codable {
    let setNumber: Int
    let weight: Double
    let reps: Int
    let notes: String
    let completedAt: Date
}

struct ExportedSessionExercise: Codable {
    let exerciseName: String
    let primaryMuscle: String
    let equipment: String
    let order: Int
    let sets: [ExportedSetEntry]
}

struct ExportedWorkoutSession: Codable {
    let name: String
    let date: Date
    let durationSeconds: TimeInterval
    let notes: String
    let isFinished: Bool
    let exercises: [ExportedSessionExercise]
}

struct ExportedData: Codable {
    let exportDate: Date
    let appVersion: String
    let weightUnit: String
    let totalWorkouts: Int
    let workouts: [ExportedWorkoutSession]
}

// MARK: - Exporter

enum ExportFormat {
    case json, csv
}

final class WorkoutDataExporter {

    // MARK: JSON

    static func exportJSON(context: ModelContext) throws -> URL {
        let data = try buildExportData(context: context)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        let jsonData = try encoder.encode(data)
        let url = tempFileURL(extension: "json")
        try jsonData.write(to: url)
        return url
    }

    // MARK: CSV

    static func exportCSV(context: ModelContext) throws -> URL {
        let descriptor = FetchDescriptor<WorkoutSession>(
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        let sessions = try context.fetch(descriptor)

        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm"

        var csv = "Date,Workout,Exercise,Muscle,Equipment,Set,Weight,Reps,Notes,Duration (min)\n"

        for session in sessions {
            let exercises = session.sortedExercises
            let durationMin = Int(session.duration / 60)

            if exercises.isEmpty {
                csv += "\(dateFormatter.string(from: session.date)),\(esc(session.notes)),,,,,,,,\(durationMin)\n"
                continue
            }

            for exercise in exercises {
                let sets = exercise.sortedSets
                if sets.isEmpty {
                    csv += "\(dateFormatter.string(from: session.date)),\(esc(session.notes)),\(esc(exercise.exercise?.name ?? "")),\(esc(exercise.exercise?.primaryMuscle ?? "")),\(esc(exercise.exercise?.equipment ?? "")),,,,, \(durationMin)\n"
                } else {
                    for set in sets {
                        csv += "\(dateFormatter.string(from: session.date)),\(esc(session.notes)),\(esc(exercise.exercise?.name ?? "")),\(esc(exercise.exercise?.primaryMuscle ?? "")),\(esc(exercise.exercise?.equipment ?? "")),\(set.setNumber),\(set.weight),\(set.reps),\(esc(set.notes)),\(durationMin)\n"
                    }
                }
            }
        }

        let url = tempFileURL(extension: "csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: Helpers

    private static func buildExportData(context: ModelContext) throws -> ExportedData {
        let descriptor = FetchDescriptor<WorkoutSession>(
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        let sessions = try context.fetch(descriptor)

        let workouts: [ExportedWorkoutSession] = sessions.map { session in
            let exercises: [ExportedSessionExercise] = session.sortedExercises.map { se in
                let sets: [ExportedSetEntry] = se.sortedSets.map { s in
                    ExportedSetEntry(
                        setNumber: s.setNumber,
                        weight: s.weight,
                        reps: s.reps,
                        notes: s.notes,
                        completedAt: s.completedAt
                    )
                }
                return ExportedSessionExercise(
                    exerciseName: se.exercise?.name ?? "Unknown",
                    primaryMuscle: se.exercise?.primaryMuscle ?? "",
                    equipment: se.exercise?.equipment ?? "",
                    order: se.order,
                    sets: sets
                )
            }

            return ExportedWorkoutSession(
                name: session.template?.title ?? "Untitled",
                date: session.date,
                durationSeconds: session.duration,
                notes: session.notes,
                isFinished: session.isFinished,
                exercises: exercises
            )
        }

        let settings = UserSettings.shared
        return ExportedData(
            exportDate: Date(),
            appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0",
            weightUnit: settings.weightUnit.rawValue,
            totalWorkouts: workouts.count,
            workouts: workouts
        )
    }

    private static func tempFileURL(extension ext: String) -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HHmmss"
        let name = "FitSync_Export_\(formatter.string(from: Date())).\(ext)"
        return FileManager.default.temporaryDirectory.appendingPathComponent(name)
    }

    private static func esc(_ string: String) -> String {
        if string.contains(",") || string.contains("\"") || string.contains("\n") {
            return "\"\(string.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return string
    }
}
