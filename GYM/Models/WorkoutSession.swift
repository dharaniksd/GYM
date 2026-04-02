import Foundation
import SwiftData

@Model
final class WorkoutSession {
    var id: UUID
    var date: Date
    var notes: String
    var duration: TimeInterval   // seconds
    var isFinished: Bool

    var template: WorkoutTemplate?
    @Relationship(deleteRule: .cascade) var sessionExercises: [SessionExercise]

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        notes: String = "",
        duration: TimeInterval = 0,
        isFinished: Bool = false
    ) {
        self.id = id
        self.date = date
        self.notes = notes
        self.duration = duration
        self.isFinished = isFinished
        self.sessionExercises = []
    }

    var sortedExercises: [SessionExercise] {
        sessionExercises.sorted { $0.order < $1.order }
    }
}
