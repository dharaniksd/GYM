import SwiftUI
import SwiftData

// MARK: - ActivePlanHomeCard
// Shown on the Today/Home screen when the user has an active plan.

struct ActivePlanHomeCard: View {
    @Query(filter: #Predicate<WorkoutPlan> { $0.isActive == true })
    private var activePlans: [WorkoutPlan]

    @State private var logDay: PlanDay? = nil

    var body: some View {
        if let plan = activePlans.first {
            VStack(spacing: 0) {
                NavigationLink(value: plan) {
                    cardContent(plan: plan)
                }
                .buttonStyle(.plain)

                // "Log Today's Workout" CTA — shown below the card when a training day is scheduled
                if let today = plan.todayScheduledDay, !today.isRestDay, !today.exercises.isEmpty {
                    Button {
                        logDay = today
                    } label: {
                        Label("Log Today's Workout", systemImage: "play.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .foregroundStyle(.white)
                            .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                }
            }
            .sheet(item: $logDay) { day in
                PlanWorkoutLogView(plan: plan, planDay: day)
            }
        }
    }

    @ViewBuilder
    private func cardContent(plan: WorkoutPlan) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header row
            HStack(spacing: 12) {
                Image(systemName: plan.goal.icon)
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 3) {
                    Text("Active Plan")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                    Text(plan.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("Week \((plan.currentWeekIndex ?? 0) + 1)")
                        .font(.subheadline.weight(.bold))
                    Text("of \(plan.duration.totalWeeks)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            // Progress bar
            VStack(alignment: .leading, spacing: 4) {
                ProgressView(value: plan.progressPercentage)
                    .tint(Color.accentColor)
                    .scaleEffect(x: 1, y: 1.2)
                HStack {
                    Text("\(plan.completedWeeks) weeks completed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(plan.progressPercentage * 100))%")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            // Today's session
            if let today = plan.todayScheduledDay {
                HStack(spacing: 10) {
                    Image(systemName: today.isRestDay ? "moon.zzz.fill" : "dumbbell.fill")
                        .foregroundStyle(today.isRestDay ? .secondary : Color.accentColor)
                        .font(.subheadline)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Today")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(today.label)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(today.isRestDay ? .secondary : .primary)
                    }
                    Spacer()
                    if !today.isRestDay && !today.exercises.isEmpty {
                        Text("\(today.exercises.count) exercises")
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.accentColor.opacity(0.12), in: Capsule())
                            .foregroundStyle(Color.accentColor)
                    }
                }
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "calendar")
                        .foregroundStyle(.secondary)
                    Text("No session scheduled today")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [Color.accentColor.opacity(0.08), Color(.secondarySystemGroupedBackground)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(0.2), lineWidth: 1)
        )
    }
}
