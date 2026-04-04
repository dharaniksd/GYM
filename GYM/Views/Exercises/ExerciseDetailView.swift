import SwiftUI
import SwiftData

struct ExerciseDetailView: View {
    @Bindable var exercise: Exercise
    @Environment(\.modelContext) private var context
    @State private var showingEdit = false

    private var imageMedia: [ExerciseMedia] {
        exercise.media
            .filter { $0.type == .remoteImage || $0.type == .localImage }
            .sorted { $0.order < $1.order }
    }

    private var videoMedia: [ExerciseMedia] {
        exercise.media
            .filter { $0.type == .youtubeVideo }
            .sorted { $0.order < $1.order }
    }

    var body: some View {
        List {
            // MARK: Hero — images or animated illustration
            Section {
                if !imageMedia.isEmpty {
                    TabView {
                        ForEach(imageMedia) { media in
                            ExerciseDetailImageView(media: media)
                        }
                    }
                    .tabViewStyle(.page)
                    .frame(height: 240)
                } else {
                    ExerciseAnimationDetailView(exercise: exercise, height: 240)
                        .listRowInsets(EdgeInsets())
                }
            }
            .listRowInsets(EdgeInsets())

            // MARK: Info
            Section("Details") {
                LabeledContent("Type") {
                    Label(exercise.exerciseType.displayName, systemImage: exercise.exerciseType.systemImage)
                        .font(.subheadline.bold())
                        .foregroundStyle(exercise.isCardio ? .pink : .blue)
                }
                if !exercise.primaryMuscle.isEmpty {
                    LabeledContent("Muscle Group", value: exercise.primaryMuscle)
                }
                if !exercise.equipment.isEmpty {
                    LabeledContent("Equipment", value: exercise.equipment)
                }
                if exercise.isCardio {
                    LabeledContent("Tracked As") {
                        Text("Duration + Level")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // MARK: Instructions
            if !exercise.instructions.isEmpty {
                Section("Instructions") {
                    Text(exercise.instructions)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            // MARK: Video demos
            if !videoMedia.isEmpty {
                Section("Video Demo") {
                    ForEach(videoMedia) { media in
                        YouTubePlayerView(videoId: media.value)
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { showingEdit = true }
            }
        }
        .sheet(isPresented: $showingEdit) {
            AddEditExerciseView(exercise: exercise)
        }
    }
}

// MARK: – Full-size image

private struct ExerciseDetailImageView: View {
    let media: ExerciseMedia

    var body: some View {
        switch media.type {
        case .remoteImage:
            if let url = URL(string: media.value) {
                if url.isGIF {
                    AnimatedGIFView(url: url, contentMode: .scaleAspectFit)
                        .frame(maxWidth: .infinity)
                        .background(Color(.secondarySystemFill))
                } else {
                    CachedAsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let img):
                            img.resizable().scaledToFill()
                        case .failure:
                            brokenImageView
                        default:
                            ProgressView()
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                    .clipped()
                }
            } else {
                brokenImageView
            }
        case .localImage:
            if let img = MediaHelper.loadImage(named: media.value) {
                Image(uiImage: img).resizable().scaledToFill().clipped()
            } else {
                brokenImageView
            }
        case .youtubeVideo:
            EmptyView()
        }
    }

    private var brokenImageView: some View {
        Image(systemName: "photo.slash")
            .font(.largeTitle)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.secondarySystemFill))
    }
}
