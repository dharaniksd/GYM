import SwiftUI
import SwiftData

struct HistoryView: View {
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]

    private var groupedSessions: [(key: String, sessions: [WorkoutSession])] {
        let cal = Calendar.current
        let formatter = DateFormatter()
        formatter.dateStyle = .medium

        var groups: [String: [WorkoutSession]] = [:]
        for session in sessions.filter({ $0.isFinished }) {
            let key: String
            if cal.isDateInToday(session.date) {
                key = "Today"
            } else if cal.isDateInYesterday(session.date) {
                key = "Yesterday"
            } else {
                key = formatter.string(from: session.date)
            }
            groups[key, default: []].append(session)
        }

        // Sort by date descending
        let sorted = groups.sorted { lhs, rhs in
            let lhsDate = lhs.value.first?.date ?? Date.distantPast
            let rhsDate = rhs.value.first?.date ?? Date.distantPast
            return lhsDate > rhsDate
        }
        return sorted.map { (key: $0.key, sessions: $0.value) }
    }

    var body: some View {
        Group {
            if groupedSessions.isEmpty {
                ContentUnavailableView(
                    "No Workouts Yet",
                    systemImage: "calendar.badge.exclamationmark",
                    description: Text("Complete a workout to see it here.")
                )
            } else {
                List {
                    ForEach(groupedSessions, id: \.key) { group in
                        Section(group.key) {
                            ForEach(group.sessions) { session in
                                NavigationLink(value: session) {
                                    HistorySessionRow(session: session)
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("History")
        .navigationDestination(for: WorkoutSession.self) { session in
            SessionDetailView(session: session)
        }
    }
}

// MARK: – Row

private struct HistorySessionRow: View {
    let session: WorkoutSession

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(session.template?.title ?? "Quick Workout")
                    .font(.headline)
                HStack(spacing: 4) {
                    Text(Self.timeFormatter.string(from: session.date))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if session.isEditable {
                        Text("• Editable")
                            .font(.caption2)
                            .foregroundStyle(.blue)
                    }
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(session.sessionExercises.count) exercises")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if session.duration > 0 {
                    Text(durationString(session.duration))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func durationString(_ seconds: TimeInterval) -> String {
        let m = Int(seconds) / 60
        let s = Int(seconds) % 60
        return String(format: "%d:%02d", m, s)
    }
}
