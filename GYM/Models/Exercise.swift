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
        self.name = name
        self.primaryMuscle = primaryMuscle
        self.equipment = equipment
        self.instructions = instructions
        self.isUserCreated = isUserCreated
        self.createdAt = createdAt
        self.media = []
    }
}
