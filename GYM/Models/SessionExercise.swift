import Foundation
import SwiftData

@Model
final class SessionExercise {
    var id: UUID
    var order: Int

    var session: WorkoutSession?
    var exercise: Exercise?
    @Relationship(deleteRule: .cascade) var sets: [SetEntry]

    init(
        id: UUID = UUID(),
        order: Int = 0
    ) {
        self.id = id
        self.order = order
        self.sets = []
    }

    var sortedSets: [SetEntry] {
        sets.sorted { $0.setNumber < $1.setNumber }
    }

    /// Calculates total volume (weight × reps) for this exercise
    func totalVolume() -> Double {
        sets.reduce(0) { acc, set in
            acc + (Double(set.weight) * Double(set.reps))
        }
    }

    /// Returns max weight for this exercise
    func maxWeight() -> Double {
        sets.map { Double($0.weight) }.max() ?? 0
    }
}
