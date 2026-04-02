import SwiftUI
import SwiftData

struct ExercisesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var searchText = ""
    @State private var showingAddExercise = false
    @State private var selectedMuscle: String = "All"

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
            if muscles.count > 2 {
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

            ForEach(filtered) { exercise in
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
        .listStyle(.insetGrouped)
        .navigationTitle("Exercises")
        .searchable(text: $searchText, prompt: "Search exercises")
        .navigationDestination(for: Exercise.self) { exercise in
            ExerciseDetailView(exercise: exercise)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingAddExercise = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAddExercise) {
            AddEditExerciseView(exercise: nil)
        }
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
