import SwiftUI
import SwiftData

struct TemplatesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutTemplate.createdAt, order: .reverse) private var templates: [WorkoutTemplate]
    @State private var showingAdd = false
    @State private var selectedTemplate: WorkoutTemplate?
    @State private var navigateToSession = false
    @State private var activeSession: WorkoutSession?
    @State private var showingImport = false
    @State private var shareItems: [Any] = []
    @State private var showingShare = false
    @State private var searchText = ""

    private var filtered: [WorkoutTemplate] {
        searchText.isEmpty ? templates : templates.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.notes.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if templates.isEmpty {
                        emptyState
                    } else {
                        templateGrid
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Templates")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchText, prompt: "Search templates")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Menu {
                        Button {
                            exportTemplates()
                        } label: {
                            Label("Export", systemImage: "square.and.arrow.up")
                        }
                        Button {
                            showingImport = true
                        } label: {
                            Label("Import", systemImage: "square.and.arrow.down")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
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
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "square.grid.2x2")
                .font(.system(size: 52))
                .foregroundStyle(.tertiary)
            Text("No Templates Yet")
                .font(.title3.bold())
            Text("Create a template to quickly start your favourite workouts.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                showingAdd = true
            } label: {
                Label("Create Template", systemImage: "plus")
                    .font(.subheadline.bold())
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Template Grid

    private var templateGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
            ForEach(filtered) { template in
                NavigationLink(value: template) {
                    TemplateCard(template: template) {
                        startWorkout(from: template)
                    }
                }
                .buttonStyle(.plain)
                .contentShape(Rectangle())
                .contextMenu {
                    Button {
                        startWorkout(from: template)
                    } label: {
                        Label("Start Workout", systemImage: "play.fill")
                    }
                    Divider()
                    Button(role: .destructive) {
                        context.delete(template)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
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
        let export = "FitSync Templates Export\n\(Date().formatted())\n\n\(text)"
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

// MARK: - Template Card

private struct TemplateCard: View {
    let template: WorkoutTemplate
    let onStart: () -> Void

    private let cardColors: [Color] = [.blue, .purple, .orange, .green, .cyan, .pink, .indigo]
    private var accentColor: Color {
        cardColors[abs(template.title.hashValue) % cardColors.count]
    }
    private var muscleGroups: [String] {
        Array(Set(template.sortedItems.compactMap { $0.exercise?.primaryMuscle }.filter { !$0.isEmpty })).prefix(3).map { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Icon area
            HStack(alignment: .top) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(accentColor.opacity(0.15))
                        .frame(width: 42, height: 42)
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.headline)
                        .foregroundStyle(accentColor)
                }
                Spacer()
                Button(action: onStart) {
                    Image(systemName: "play.circle.fill")
                        .font(.title2)
                        .foregroundStyle(accentColor)
                }
                .buttonStyle(.plain)
            }

            // Name & notes
            VStack(alignment: .leading, spacing: 3) {
                Text(template.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                if !template.notes.isEmpty {
                    Text(template.notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            // Footer
            VStack(alignment: .leading, spacing: 6) {
                if !muscleGroups.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(muscleGroups, id: \.self) { muscle in
                            Text(muscle)
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(accentColor)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(accentColor.opacity(0.12), in: Capsule())
                                .lineLimit(1)
                        }
                    }
                }
                HStack(spacing: 4) {
                    Image(systemName: "dumbbell.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("\(template.items.count) exercises")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 160, alignment: .topLeading)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color(.systemFill), lineWidth: 0.5)
        )
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: – Template row (kept for compatibility)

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
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

// MARK: – Template detail

struct TemplateDetailView: View {
    @Bindable var template: WorkoutTemplate
    @Environment(\.modelContext) private var context
    @State private var showingEdit = false
    @State private var activeSession: WorkoutSession?
    @State private var navigateToSession = false

    private let cardColors: [Color] = [.blue, .purple, .orange, .green, .cyan, .pink, .indigo]
    private var accentColor: Color {
        cardColors[abs(template.title.hashValue) % cardColors.count]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Header card
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(accentColor.opacity(0.15))
                                .frame(width: 52, height: 52)
                            Image(systemName: "square.grid.2x2.fill")
                                .font(.title2)
                                .foregroundStyle(accentColor)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(template.title)
                                .font(.title3.bold())
                            Text("\(template.items.count) exercises")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !template.notes.isEmpty {
                        Text(template.notes)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        startWorkout()
                    } label: {
                        Label("Start Workout", systemImage: "play.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accentColor)
                    .controlSize(.large)
                }
                .padding(16)
                .background(Color(.secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // Exercises
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("Exercises", systemImage: "dumbbell.fill")
                            .font(.headline)
                        Spacer()
                        Text("\(template.items.count)")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(accentColor, in: Capsule())
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(template.sortedItems.enumerated()), id: \.element.id) { idx, item in
                            if let ex = item.exercise {
                                HStack(spacing: 12) {
                                    Text("\(idx + 1)")
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                        .frame(width: 26, height: 26)
                                        .background(accentColor.opacity(0.7), in: Circle())

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ex.name)
                                            .font(.subheadline.bold())
                                        Text("\(item.defaultSets) sets × \(item.defaultReps) reps")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if !ex.primaryMuscle.isEmpty {
                                        Text(ex.primaryMuscle)
                                            .font(.caption2.bold())
                                            .foregroundStyle(accentColor)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(accentColor.opacity(0.12), in: Capsule())
                                    }
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 11)

                                if idx < template.sortedItems.count - 1 {
                                    Divider().padding(.leading, 52)
                                }
                            }
                        }
                    }
                }
                .padding(16)
                .background(Color(.secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .background(Color(.systemGroupedBackground))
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
                        .contentShape(Rectangle())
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
