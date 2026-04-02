import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.date, order: .reverse) private var allSessions: [WorkoutSession]
    @Query private var templates: [WorkoutTemplate]

    @State private var showingTemplatePicker = false
    @State private var activeSession: WorkoutSession?
    @State private var navigateToSession = false

    private var todaySessions: [WorkoutSession] {
        let cal = Calendar.current
        return allSessions.filter { cal.isDateInToday($0.date) }
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .full
        return f
    }()

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(Self.dateFormatter.string(from: Date()))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("Ready to train?")
                        .font(.title2.bold())
                }
                .padding(.vertical, 4)
            }

            Section("Start a Workout") {
                Button {
                    startQuickWorkout()
                } label: {
                    Label("Quick Start", systemImage: "bolt.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)

                Button {
                    showingTemplatePicker = true
                } label: {
                    Label("From Template", systemImage: "square.grid.2x2.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
            }

            if !todaySessions.isEmpty {
                Section("Today's Sessions") {
                    ForEach(todaySessions) { session in
                        NavigationLink(value: session) {
                            SessionRowView(session: session)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Today")
        .navigationDestination(for: WorkoutSession.self) { session in
            if session.isFinished {
                SessionDetailView(session: session)
            } else {
                ActiveSessionView(session: session)
            }
        }
        .sheet(isPresented: $showingTemplatePicker) {
            TemplatePickerSheet { template in
                startWorkout(from: template)
                showingTemplatePicker = false
            }
        }
        .navigationDestination(isPresented: $navigateToSession) {
            if let s = activeSession {
                ActiveSessionView(session: s)
            }
        }
    }

    private func startQuickWorkout() {
        let session = WorkoutSession()
        context.insert(session)
        try? context.save()
        activeSession = session
        navigateToSession = true
    }

    private func startWorkout(from template: WorkoutTemplate) {
        let session = WorkoutSession()
        session.template = template
        context.insert(session)

        for item in template.sortedItems {
            guard let exercise = item.exercise else { continue }
            let se = SessionExercise(order: item.order)
            se.session = session
            se.exercise = exercise
            context.insert(se)
            guard item.defaultSets > 0 else { continue }
                for i in 1...item.defaultSets {
                let entry = SetEntry(setNumber: i, reps: item.defaultReps, weight: 0)
                entry.sessionExercise = se
                context.insert(entry)
            }
        }

        try? context.save()
        activeSession = session
        navigateToSession = true
    }
}

// MARK: – Template picker sheet

private struct TemplatePickerSheet: View {
    @Query private var templates: [WorkoutTemplate]
    let onSelect: (WorkoutTemplate) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(templates) { template in
                Button {
                    onSelect(template)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(template.title).font(.headline)
                        if !template.notes.isEmpty {
                            Text(template.notes).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Choose Template")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

// MARK: – Session row

struct SessionRowView: View {
    let session: WorkoutSession

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if let tpl = session.template {
                        Text(tpl.title).font(.headline)
                    } else {
                        Text("Quick Workout").font(.headline)
                    }
                    if !session.isFinished {
                        Text("Active")
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor, in: Capsule())
                    }
                }
                Text(Self.timeFormatter.string(from: session.date))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(session.sessionExercises.count) exercises")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
