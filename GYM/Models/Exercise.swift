import Foundation
import SwiftData

@Model
final class Exercise {
    var id: UUID
    var name: String
    var primaryMuscle: String
    var equipment: String
    var instructions: String
    var isUserCreated: Bool
    var createdAt: Date

    @Relationship(deleteRule: .cascade) var media: [ExerciseMedia]

    init(
        id: UUID = UUID(),
        name: String,
        primaryMuscle: String = "",
        equipment: String = "",
        instructions: String = "",
        isUserCreated: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespaces)
        self.primaryMuscle = primaryMuscle.trimmingCharacters(in: .whitespaces)
        self.equipment = equipment.trimmingCharacters(in: .whitespaces)
        self.instructions = instructions.trimmingCharacters(in: .whitespaces)
        self.isUserCreated = isUserCreated
        self.createdAt = createdAt
        self.media = []
    }

    /// Validates that the exercise has required fields
    func isValid() -> Bool {
        !name.isEmpty
    }

    /// Returns validation errors if any
    func validationErrors() -> [String] {
        var errors: [String] = []
        if name.isEmpty {
            errors.append("Exercise name is required")
        }
        return errors
    }
}
