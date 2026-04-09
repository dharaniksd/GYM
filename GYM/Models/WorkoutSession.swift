import Foundation
import SwiftData

@Model
final class WorkoutSession {
    var id: UUID
    var date: Date
    var notes: String
    var duration: TimeInterval   // seconds
    var isFinished: Bool
    var completedAt: Date?
    @Attribute var estimatedCaloriesBurned: Double = 0.0

    var template: WorkoutTemplate?
    /// ID of the WorkoutPlan this session was started from (nil for free workouts)
    var sourcePlanId: UUID?
    /// ID of the PlanDay this session was started from (nil for free workouts)
    var sourcePlanDayId: UUID?
    @Relationship(deleteRule: .cascade) var sessionExercises: [SessionExercise]

    /// The edit window in hours after completing a workout (48 hours).
    static let editWindowHours: Int = 48

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        notes: String = "",
        duration: TimeInterval = 0,
        isFinished: Bool = false,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.date = date
        self.notes = notes
        self.duration = duration
        self.isFinished = isFinished
        self.completedAt = completedAt
        self.sessionExercises = []
    }

    /// Whether the session can still be edited (within 48 hours of completion).
    var isEditable: Bool {
        guard isFinished else { return false }
        guard let completedAt else {
            // Legacy sessions without completedAt – allow edit based on date
            let deadline = Calendar.current.date(byAdding: .hour, value: Self.editWindowHours, to: date) ?? date
            return Date() < deadline
        }
        let deadline = Calendar.current.date(byAdding: .hour, value: Self.editWindowHours, to: completedAt) ?? completedAt
        return Date() < deadline
    }

    /// Human-readable remaining edit time.
    var editTimeRemaining: String? {
        guard isEditable else { return nil }
        let reference = completedAt ?? date
        let deadline = Calendar.current.date(byAdding: .hour, value: Self.editWindowHours, to: reference) ?? reference
        let remaining = deadline.timeIntervalSince(Date())
        if remaining <= 0 { return nil }
        let hours = Int(remaining) / 3600
        let minutes = (Int(remaining) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m remaining"
        }
        return "\(minutes)m remaining"
    }

    var sortedExercises: [SessionExercise] {
        sessionExercises.sorted { $0.order < $1.order }
    }

    /// Returns human-readable duration string
    func formattedDuration() -> String {
        let h = Int(duration) / 3600
        let m = (Int(duration) % 3600) / 60
        let s = Int(duration) % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
    }

    /// Calculates total volume (weight × reps) for all exercises
    func totalVolume() -> Double {
        sessionExercises.reduce(0) { $0 + $1.totalVolume() }
    }
}
