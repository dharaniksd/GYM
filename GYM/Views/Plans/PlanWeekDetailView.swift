import SwiftUI

// MARK: - PlanWeekDetailView

struct PlanWeekDetailView: View {
    let plan: WorkoutPlan
    let week: PlanWeek

    @State private var logDay: PlanDay? = nil

    var body: some View {
        List {
            // Week header
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(week.focus)
                            .font(.headline)
                        if !week.weekNotes.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: "info.circle.fill")
                                    .foregroundStyle(.orange)
                                    .font(.caption)
                                Text(week.weekNotes)
                                    .font(.subheadline)
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(week.days.filter { !$0.isRestDay }.count)")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Color.accentColor)
                        Text("training days")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            // Each day
            ForEach(week.days.sorted { $0.weekday < $1.weekday }) { day in
                Section {
                    if day.isRestDay {
                        HStack(spacing: 10) {
                            Image(systemName: "moon.zzz.fill")
                                .foregroundStyle(.secondary)
                                .frame(width: 28)
                            Text("Rest & Recovery Day")
                                .foregroundStyle(.secondary)
                                .font(.subheadline)
                        }
                        .padding(.vertical, 2)
                    } else if day.exercises.isEmpty {
                        Text("No exercises scheduled")
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                    } else {
                        ForEach(day.exercises.sorted { $0.order < $1.order }) { ex in
                            ExerciseEntryRow(entry: ex)
                        }
                        // Log button
                        Button {
                            logDay = day
                        } label: {
                            Label("Log This Workout", systemImage: "play.circle.fill")
                                .frame(maxWidth: .infinity)
                                .foregroundStyle(.white)
                        }
                        .listRowBackground(Color.accentColor)
                    }
                } header: {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(day.isRestDay ? Color.secondary.opacity(0.3) : Color.accentColor)
                            .frame(width: 8, height: 8)
                        Text(day.weekdayName + "  ·  " + day.label)
                            .textCase(.none)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(day.isRestDay ? .secondary : .primary)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Week \(week.weekNumber)")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $logDay) { day in
            PlanWorkoutLogView(plan: plan, planDay: day)
        }
    }
}

// MARK: - ExerciseEntryRow

struct ExerciseEntryRow: View {
    let entry: PlanExerciseEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("\(entry.order). \(entry.exerciseName)")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text("\(entry.sets) × \(entry.reps)")
                    .font(.subheadline)
                    .foregroundStyle(Color.accentColor)
            }

            HStack(spacing: 12) {
                if entry.restSeconds > 0 {
                    Label(restLabel(entry.restSeconds), systemImage: "timer")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if !entry.entryNotes.isEmpty {
                    Label(entry.entryNotes, systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.blue)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 3)
    }

    private func restLabel(_ seconds: Int) -> String {
        if seconds >= 60 {
            let m = seconds / 60
            let s = seconds % 60
            return s == 0 ? "\(m) min rest" : "\(m):\(String(format: "%02d", s)) rest"
        }
        return "\(seconds)s rest"
    }
}
