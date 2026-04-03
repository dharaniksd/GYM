import SwiftUI
import SwiftData

struct ExercisesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var searchText = ""
    @State private var showingAddExercise = false
    @State private var selectedMuscle: String = "All"
    @State private var isEditing = false
    @State private var shareItems: [Any] = []
    @State private var showingShare = false
    @State private var showingImport = false

    private var muscles: [String] {
        let all = exercises.map { $0.primaryMuscle }.filter { !$0.isEmpty }
        return ["All"] + Array(Set(all)).sorted()
    }

    private var filtered: [Exercise] {
        exercises.filter { ex in
            let matchesMuscle = selectedMuscle == "All" || ex.primaryMuscle == selectedMuscle
            let matchesSearch = searchText.isEmpty
                || ex.name.localizedCaseInsensitiveContains(searchText)
                || ex.primaryMuscle.localizedCaseInsensitiveContains(searchText)
            return matchesMuscle && matchesSearch
        }
    }

    var body: some View {
        List {
            if !isEditing && muscles.count > 2 {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(muscles, id: \.self) { muscle in
                                FilterChip(title: muscle, isSelected: selectedMuscle == muscle) {
                                    selectedMuscle = muscle
                                }
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            }

            ForEach(isEditing ? exercises : filtered) { exercise in
                if isEditing {
                    ExerciseRowView(exercise: exercise)
                } else {
                    NavigationLink(value: exercise) {
                        ExerciseRowView(exercise: exercise)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if exercise.isUserCreated {
                            Button(role: .destructive) {
                                context.delete(exercise)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .onMove { from, to in
                // SwiftData @Query is sorted; reorder is visual only in edit mode
                var reordered = exercises
                reordered.move(fromOffsets: from, toOffset: to)
                // Persist custom sort order is not supported in current schema;
                // reorder just reflects the session until next sort query runs.
            }
        }
        .environment(\.editMode, .constant(isEditing ? .active : .inactive))
        .listStyle(.insetGrouped)
        .navigationTitle("The Fit Forge")
        .searchable(text: $searchText, prompt: "Search exercises")
        .navigationDestination(for: Exercise.self) { exercise in
            ExerciseDetailView(exercise: exercise)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(isEditing ? "Done" : "Reorder") {
                    withAnimation { isEditing.toggle() }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                HStack {
                    Button {
                        exportExercises()
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    Button {
                        showingImport = true
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                    }
                    Button {
                        showingAddExercise = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .sheet(isPresented: $showingAddExercise) {
            AddEditExerciseView(exercise: nil)
        }
        .sheet(isPresented: $showingImport) {
            ImportExercisesView()
        }
        .sheet(isPresented: $showingShare) {
            ShareSheet(items: shareItems)
        }
    }

    // MARK: - Export
    private func exportExercises() {
        let list = filtered.map { ex in
            "• \(ex.name) [\(ex.primaryMuscle)] – \(ex.equipment)\n  \(ex.instructions)"
        }.joined(separator: "\n\n")
        let text = "The Fit Forge - Exercises Export\n\(Date().formatted())\n\n\(list)"
        shareItems = [text]
        showingShare = true
    }
}

// MARK: – Filter chip

private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? Color.accentColor : Color(.secondarySystemFill),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: – Exercise row

struct ExerciseRowView: View {
    let exercise: Exercise

    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail
            Group {
                if let first = exercise.media.first(where: { $0.type == .remoteImage || $0.type == .localImage }) {
                    ExerciseThumbnailView(media: first)
                } else {
                    Image(systemName: "figure.strengthtraining.traditional")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                        .frame(width: 48, height: 48)
                        .background(Color(.secondarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name)
                    .font(.headline)
                HStack(spacing: 6) {
                    if !exercise.primaryMuscle.isEmpty {
                        Text(exercise.primaryMuscle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if !exercise.equipment.isEmpty {
                        Text("·")
                            .foregroundStyle(.secondary)
                        Text(exercise.equipment)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()
            if exercise.isUserCreated {
                Image(systemName: "person.fill")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: – Share sheet

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: – Thumbnail helper

struct ExerciseThumbnailView: View {
    let media: ExerciseMedia

    var body: some View {
        Group {
            switch media.type {
            case .remoteImage:
                if let url = URL(string: media.value) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let img):
                            img.resizable().scaledToFill()
                        default:
                            placeholderIcon
                        }
                    }
                } else {
                    placeholderIcon
                }
            case .localImage:
                if let img = MediaHelper.loadImage(named: media.value) {
                    Image(uiImage: img).resizable().scaledToFill()
                } else {
                    placeholderIcon
                }
            case .youtubeVideo:
                Image(systemName: "play.rectangle.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: 48, height: 48)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var placeholderIcon: some View {
        Image(systemName: "photo")
            .font(.title2)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.secondarySystemFill))
    }
}
