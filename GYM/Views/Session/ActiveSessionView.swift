import SwiftUI
import SwiftData

struct ActiveSessionView: View {
    @Bindable var session: WorkoutSession
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var allExercises: [Exercise]

    @State private var showingAddExercise = false
    @State private var elapsedSeconds = 0
    @State private var timer: Timer?
    @State private var showingFinishConfirm = false

    private var timeString: String {
        let h = elapsedSeconds / 3600
        let m = (elapsedSeconds % 3600) / 60
        let s = elapsedSeconds % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
    }

    var body: some View {
        List {
            // Timer header
            Section {
                HStack {
                    Label("Duration", systemImage: "timer")
                    Spacer()
                    Text(timeString)
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.accent)
                }
                if let template = session.template {
                    LabeledContent("Template", value: template.title)
                }
            }

            // Exercises
            ForEach(session.sortedExercises) { se in
                SessionExerciseSection(sessionExercise: se)
            }

            // Add exercise
            Section {
                Button {
                    showingAddExercise = true
                } label: {
                    Label("Add Exercise", systemImage: "plus")
                }
            }

            // Finish
            Section {
                Button {
                    showingFinishConfirm = true
                } label: {
                    Label("Finish Workout", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(.white)
                }
                .listRowBackground(Color.accentColor)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Active Workout")
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { cancelSession() }
                    .foregroundStyle(.red)
            }
        }
        .sheet(isPresented: $showingAddExercise) {
            ExercisePickerForSession { exercise in
                addExercise(exercise)
                showingAddExercise = false
            }
        }
        .confirmationDialog("Finish Workout?", isPresented: $showingFinishConfirm, titleVisibility: .visible) {
            Button("Finish") { finishSession() }
            Button("Cancel", role: .cancel) {}
        }
        .onAppear { startTimer() }
        .onDisappear { stopTimer() }
    }

    // MARK: – Timer

    private func startTimer() {
        elapsedSeconds = Int(session.duration)
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            elapsedSeconds += 1
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        session.duration = TimeInterval(elapsedSeconds)
        try? context.save()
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

    private func finishSession() {
        stopTimer()
        session.isFinished = true
        session.duration = TimeInterval(elapsedSeconds)
        try? context.save()
        dismiss()
    }

    private func cancelSession() {
        stopTimer()
        // Delete unfinished session
        context.delete(session)
        try? context.save()
        dismiss()
    }
}

// MARK: – Per-exercise section

private struct SessionExerciseSection: View {
    @Bindable var sessionExercise: SessionExercise
    @Environment(\.modelContext) private var context

    var body: some View {
        Section {
            ForEach(sessionExercise.sortedSets) { setEntry in
                SetEntryRow(setEntry: setEntry)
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
            .foregroundStyle(.accentColor)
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

// MARK: – Set entry row

private struct SetEntryRow: View {
    @Bindable var setEntry: SetEntry
    @Environment(\.modelContext) private var context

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
                Text("kg")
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

// MARK: – Exercise picker

private struct ExercisePickerForSession: View {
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
