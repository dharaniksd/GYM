import SwiftUI
import SwiftData

struct EditCompletedSessionView: View {
    @Bindable var session: WorkoutSession
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var allExercises: [Exercise]

    @State private var showingAddExercise = false
    @State private var showingSaveConfirm = false
    @State private var editedNotes: String = ""

    var body: some View {
        List {
            // Edit window info
            if let remaining = session.editTimeRemaining {
                Section {
                    HStack {
                        Image(systemName: "clock.badge.exclamationmark")
                            .foregroundStyle(.orange)
                        Text("Edit window: \(remaining)")
                            .font(.subheadline)
                            .foregroundStyle(.orange)
                    }
                }
            }

            // Session info
            Section("Session Info") {
                LabeledContent("Date", value: Self.dateFormatter.string(from: session.date))
                if let template = session.template {
                    LabeledContent("Template", value: template.title)
                }
                if session.duration > 0 {
                    LabeledContent("Duration", value: session.formattedDuration())
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Notes")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("Add notes...", text: $editedNotes, axis: .vertical)
                        .lineLimit(3...6)
                        .textFieldStyle(.roundedBorder)
                }
            }

            // Exercises
            ForEach(session.sortedExercises) { se in
                EditableExerciseSection(sessionExercise: se)
            }

            // Add exercise button
            Section {
                Button {
                    showingAddExercise = true
                } label: {
                    Label("Add Exercise", systemImage: "plus.circle.fill")
                        .foregroundStyle(Color.accentColor)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Edit Workout")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    saveChanges()
                }
                .fontWeight(.semibold)
            }
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }
        }
        .sheet(isPresented: $showingAddExercise) {
            EditSessionExercisePicker { exercise in
                addExercise(exercise)
                showingAddExercise = false
            }
        }
        .onAppear {
            editedNotes = session.notes
        }
    }

    // MARK: – Actions

    private func addExercise(_ exercise: Exercise) {
        let order = session.sessionExercises.count
        let se = SessionExercise(order: order)
        se.session = session
        se.exercise = exercise
        context.insert(se)
        // Add one default set
        let entry = SetEntry(setNumber: 1, reps: 10, weight: 0)
        entry.sessionExercise = se
        context.insert(entry)
        try? context.save()
    }

    private func saveChanges() {
        session.notes = editedNotes
        try? context.save()
        dismiss()
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .long
        f.timeStyle = .short
        return f
    }()
}

// MARK: – Editable exercise section

private struct EditableExerciseSection: View {
    @Bindable var sessionExercise: SessionExercise
    @Environment(\.modelContext) private var context

    var body: some View {
        Section {
            ForEach(sessionExercise.sortedSets) { setEntry in
                EditableSetRow(setEntry: setEntry)
            }
            .onDelete { indices in
                for i in indices {
                    let set = sessionExercise.sortedSets[i]
                    context.delete(set)
                }
                try? context.save()
            }

            Button {
                addSet()
            } label: {
                Label("Add Set", systemImage: "plus.circle")
                    .font(.subheadline)
            }
            .foregroundStyle(Color.accentColor)
        } header: {
            HStack {
                Text(sessionExercise.exercise?.name ?? "Exercise")
                    .textCase(.none)
                Spacer()
                Button(role: .destructive) {
                    context.delete(sessionExercise)
                    try? context.save()
                } label: {
                    Image(systemName: "trash")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func addSet() {
        let nextNumber = (sessionExercise.sets.map { $0.setNumber }.max() ?? 0) + 1
        let prevWeight = sessionExercise.sortedSets.last?.weight ?? 0
        let prevReps = sessionExercise.sortedSets.last?.reps ?? 10
        let entry = SetEntry(setNumber: nextNumber, reps: prevReps, weight: prevWeight)
        entry.sessionExercise = sessionExercise
        context.insert(entry)
        try? context.save()
    }
}

// MARK: – Editable set row

private struct EditableSetRow: View {
    @Bindable var setEntry: SetEntry
    @Environment(\.modelContext) private var context
    @State private var settings = UserSettings.shared

    var body: some View {
        HStack(spacing: 12) {
            Text("Set \(setEntry.setNumber)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .leading)

            // Weight
            HStack(spacing: 4) {
                TextField("0", value: $setEntry.weight, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                    .textFieldStyle(.roundedBorder)
                Text(settings.weightUnit.rawValue)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Reps
            HStack(spacing: 4) {
                TextField("0", value: $setEntry.reps, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 50)
                    .textFieldStyle(.roundedBorder)
                Text("reps")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .onChange(of: setEntry.weight) { _, _ in try? context.save() }
        .onChange(of: setEntry.reps) { _, _ in try? context.save() }
    }
}

// MARK: – Exercise picker for editing

private struct EditSessionExercisePicker: View {
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    let onSelect: (Exercise) -> Void
    @State private var search = ""
    @Environment(\.dismiss) private var dismiss

    private var filtered: [Exercise] {
        search.isEmpty ? exercises : exercises.filter {
            $0.name.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { ex in
                Button {
                    onSelect(ex)
                } label: {
                    ExerciseRowView(exercise: ex)
                }
                .buttonStyle(.plain)
            }
            .listStyle(.insetGrouped)
            .searchable(text: $search)
            .navigationTitle("Add Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
