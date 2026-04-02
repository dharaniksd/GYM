import Foundation
import SwiftData

@Model
final class SetEntry {
    var id: UUID
    var setNumber: Int
    var reps: Int
    var weight: Double   // kg
    var notes: String
    var completedAt: Date

    var sessionExercise: SessionExercise?

    init(
        id: UUID = UUID(),
        setNumber: Int = 1,
        reps: Int = 0,
        weight: Double = 0,
        notes: String = "",
        completedAt: Date = Date()
    ) {
        self.id = id
        self.setNumber = setNumber
        self.reps = reps
        self.weight = weight
        self.notes = notes
        self.completedAt = completedAt
    }
}
