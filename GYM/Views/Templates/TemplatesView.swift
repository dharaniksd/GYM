import SwiftUI
import SwiftData

struct TemplatesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutTemplate.createdAt, order: .reverse) private var templates: [WorkoutTemplate]
    @State private var showingAdd = false
    @State private var showingStartSession = false
    @State private var selectedTemplate: WorkoutTemplate?
    @State private var navigateToSession = false
    @State private var activeSession: WorkoutSession?
    @State private var showingImport = false
    @State private var isEditing = false
    @State private var shareItems: [Any] = []
    @State private var showingShare = false

    var body: some View {
        List {
            ForEach(templates) { template in
                if isEditing {
                    TemplateRowView(template: template)
                } else {
                    NavigationLink(value: template) {
                        TemplateRowView(template: template)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            context.delete(template)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                    .swipeActions(edge: .leading) {
                        Button {
                            startWorkout(from: template)
                        } label: {
                            Label("Start", systemImage: "play.fill")
                        }
                        .tint(.green)
                    }
                }
            }
            .onMove { from, to in
                // Visual reorder only — order persisted via createdAt sort
                var reordered = templates
                reordered.move(fromOffsets: from, toOffset: to)
            }
        }
        .environment(\.editMode, .constant(isEditing ? .active : .inactive))
        .listStyle(.insetGrouped)
        .navigationTitle("Templates")
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(isEditing ? "Done" : "Reorder") {
                    withAnimation { isEditing.toggle() }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                HStack {
                    Button {
                        exportTemplates()
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    Button { showingImport = true } label: {
                        Image(systemName: "square.and.arrow.down")
                    }
                    Button { showingAdd = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .navigationDestination(for: WorkoutTemplate.self) { template in
            TemplateDetailView(template: template)
        }
        .navigationDestination(isPresented: $navigateToSession) {
            if let s = activeSession { ActiveSessionView(session: s) }
        }
        .sheet(isPresented: $showingAdd) {
            AddEditTemplateView(template: nil)
        }
        .sheet(isPresented: $showingImport) {
            ImportPlanView()
        }
        .sheet(isPresented: $showingShare) {
            ShareSheet(items: shareItems)
        }
    }

    // MARK: - Export
    private func exportTemplates() {
        let text = templates.map { t in
            let exercises = t.sortedItems.compactMap { item -> String? in
                guard let ex = item.exercise else { return nil }
                return "  - \(ex.name): \(item.defaultSets) sets × \(item.defaultReps) reps"
            }.joined(separator: "\n")
            return "📋 \(t.title)\n\(t.notes.isEmpty ? "" : "  Notes: \(t.notes)\n")\(exercises)"
        }.joined(separator: "\n\n")
        let export = "GYM Templates Export\n\(Date().formatted())\n\n\(text)"
        shareItems = [export]
        showingShare = true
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

// MARK: – Template row

struct TemplateRowView: View {
    let template: WorkoutTemplate

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(template.title).font(.headline)
            if !template.notes.isEmpty {
                Text(template.notes)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Text("\(template.items.count) exercises")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}

// MARK: – Template detail

struct TemplateDetailView: View {
    @Bindable var template: WorkoutTemplate
    @Environment(\.modelContext) private var context
    @State private var showingEdit = false
    @State private var activeSession: WorkoutSession?
    @State private var navigateToSession = false

    var body: some View {
        List {
            if !template.notes.isEmpty {
                Section {
                    Text(template.notes)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Exercises (\(template.items.count))") {
                ForEach(template.sortedItems) { item in
                    if let ex = item.exercise {
                        HStack {
                            Image(systemName: "figure.strengthtraining.traditional")
                                .foregroundStyle(.secondary)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ex.name).font(.body)
                                Text("\(item.defaultSets) sets × \(item.defaultReps) reps")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Section {
                Button {
                    startWorkout()
                } label: {
                    Label("Start Workout", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(template.title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { showingEdit = true }
            }
        }
        .sheet(isPresented: $showingEdit) {
            AddEditTemplateView(template: template)
        }
        .navigationDestination(isPresented: $navigateToSession) {
            if let s = activeSession { ActiveSessionView(session: s) }
        }
    }

    private func startWorkout() {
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

// MARK: – Add/Edit template

struct AddEditTemplateView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var allExercises: [Exercise]

    var template: WorkoutTemplate?

    @State private var title = ""
    @State private var notes = ""
    @State private var items: [TemplateDraftItem] = []
    @State private var showingAddExercise = false

    private var isEditing: Bool { template != nil }
    private var isValid: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section("Template Info") {
                    TextField("Title (e.g. Push Day)", text: $title)
                    TextField("Notes (optional)", text: $notes)
                }

                Section("Exercises") {
                    ForEach($items) { $item in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.exercise?.name ?? "Unknown").font(.body)
                                HStack {
                                    Text("Sets:")
                                    TextField("3", value: $item.defaultSets, format: .number)
                                        .keyboardType(.numberPad)
                                        .frame(width: 36)
                                    Text("Reps:")
                                    TextField("10", value: $item.defaultReps, format: .number)
                                        .keyboardType(.numberPad)
                                        .frame(width: 36)
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { indices in items.remove(atOffsets: indices) }
                    .onMove { from, to in items.move(fromOffsets: from, toOffset: to) }

                    Button {
                        showingAddExercise = true
                    } label: {
                        Label("Add Exercise", systemImage: "plus")
                    }
                }
            }
            .navigationTitle(isEditing ? "Edit Template" : "New Template")
            .navigationBarTitleDisplayMode(.inline)
            .environment(\.editMode, .constant(.active))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(!isValid)
                }
            }
            .onAppear { populateFields() }
            .sheet(isPresented: $showingAddExercise) {
                ExercisePickerSheet { exercise in
                    items.append(TemplateDraftItem(exercise: exercise, defaultSets: 3, defaultReps: 10))
                    showingAddExercise = false
                }
            }
        }
    }

    private func populateFields() {
        guard let t = template else { return }
        title = t.title
        notes = t.notes
        items = t.sortedItems.map { item in
            TemplateDraftItem(exercise: item.exercise, defaultSets: item.defaultSets, defaultReps: item.defaultReps)
        }
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        let t: WorkoutTemplate
        if let existing = template {
            t = existing
            t.title = trimmed
            t.notes = notes.trimmingCharacters(in: .whitespaces)
            for item in t.items { context.delete(item) }
        } else {
            t = WorkoutTemplate(title: trimmed, notes: notes.trimmingCharacters(in: .whitespaces))
            context.insert(t)
        }

        for (index, draft) in items.enumerated() {
            guard let exercise = draft.exercise else { continue }
            let item = TemplateItem(order: index, defaultSets: draft.defaultSets, defaultReps: draft.defaultReps)
            item.template = t
            item.exercise = exercise
            context.insert(item)
        }

        try? context.save()
        dismiss()
    }
}

// MARK: – Draft model

private struct TemplateDraftItem: Identifiable {
    let id = UUID()
    var exercise: Exercise?
    var defaultSets: Int
    var defaultReps: Int
}

// MARK: – Exercise picker sheet

private struct ExercisePickerSheet: View {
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
