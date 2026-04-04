import Foundation
import SwiftData

// MARK: - Exercise Type

enum ExerciseType: String, CaseIterable, Codable {
    case strength = "strength"
    case cardio   = "cardio"

    var displayName: String {
        switch self {
        case .strength: return "Strength"
        case .cardio:   return "Cardio"
        }
    }

    var systemImage: String {
        switch self {
        case .strength: return "dumbbell.fill"
        case .cardio:   return "heart.fill"
        }
    }
}

@Model
final class Exercise {
    var id: UUID
    var name: String
    var primaryMuscle: String
    var equipment: String
    var instructions: String
    var isUserCreated: Bool
    var createdAt: Date
    @Attribute var exerciseTypeRaw: String = "strength"

    @Relationship(deleteRule: .cascade) var media: [ExerciseMedia]

    var exerciseType: ExerciseType {
        get { ExerciseType(rawValue: exerciseTypeRaw) ?? .strength }
        set { exerciseTypeRaw = newValue.rawValue }
    }

    var isCardio: Bool { exerciseType == .cardio }

    init(
        id: UUID = UUID(),
        name: String,
        primaryMuscle: String = "",
        equipment: String = "",
        instructions: String = "",
        isUserCreated: Bool = false,
        createdAt: Date = Date(),
        exerciseType: ExerciseType = .strength
    ) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespaces)
        self.primaryMuscle = primaryMuscle.trimmingCharacters(in: .whitespaces)
        self.equipment = equipment.trimmingCharacters(in: .whitespaces)
        self.instructions = instructions.trimmingCharacters(in: .whitespaces)
        self.isUserCreated = isUserCreated
        self.createdAt = createdAt
        self.exerciseTypeRaw = exerciseType.rawValue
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
