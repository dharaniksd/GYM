import SwiftUI

// MARK: - Exercise Preview Request
// Used to coordinate sheet presentation from the parent ActiveSessionView.

struct ExercisePreviewRequest: Identifiable {
    let id = UUID()
    let exercise: Exercise
    let isForStart: Bool
    let onStart: () -> Void
}

// MARK: - Exercise Preview Sheet
// A compact bottom sheet shown when an exercise is started (or tapped via ⓘ)
// so the user knows what to do with that exercise.

struct ExercisePreviewSheet: View {
    let exercise: Exercise
    var onStart: (() -> Void)? = nil   // nil when shown from info button (already started)
    @Environment(\.dismiss) private var dismiss

    private var imageMedia: [ExerciseMedia] {
        exercise.media
            .filter { $0.type == .remoteImage || $0.type == .localImage }
            .sorted { $0.order < $1.order }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    // MARK: Hero
                    heroSection

                    // MARK: Info chips
                    infoChips
                        .padding(.horizontal, 20)
                        .padding(.top, 16)

                    // MARK: Instructions
                    if !exercise.instructions.isEmpty {
                        instructionsSection
                            .padding(.horizontal, 20)
                            .padding(.top, 16)
                    }

                    // MARK: Start button (only shown on first-time trigger)
                    if let onStart {
                        Button {
                            onStart()
                        } label: {
                            Label("Let's Go!", systemImage: "play.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Color.green)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 20)
                        .padding(.top, 24)
                    }

                    Spacer(minLength: 32)
                }
            }
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        if let onStart {
                            onStart()
                        } else {
                            dismiss()
                        }
                    } label: {
                        if onStart != nil {
                            Text("Skip")
                                .foregroundStyle(.secondary)
                        } else {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(20)
    }

    // MARK: - Hero

    @ViewBuilder
    private var heroSection: some View {
        if !imageMedia.isEmpty {
            TabView {
                ForEach(imageMedia) { media in
                    PreviewImageView(media: media)
                }
            }
            .tabViewStyle(.page)
            .frame(height: 220)
        } else {
            // Animated illustration
            ExerciseAnimationDetailView(exercise: exercise, height: 220)
        }
    }

    // MARK: - Info chips

    private var infoChips: some View {
        HStack(spacing: 10) {
            // Type
            Label(exercise.exerciseType.displayName, systemImage: exercise.exerciseType.systemImage)
                .font(.caption.bold())
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(exercise.isCardio ? Color.pink.opacity(0.15) : Color.blue.opacity(0.15))
                .foregroundStyle(exercise.isCardio ? .pink : .blue)
                .clipShape(Capsule())

            // Muscle group
            if !exercise.primaryMuscle.isEmpty {
                Label(exercise.primaryMuscle, systemImage: "figure.arms.open")
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.12))
                    .foregroundStyle(.orange)
                    .clipShape(Capsule())
            }

            // Equipment
            if !exercise.equipment.isEmpty {
                Label(exercise.equipment, systemImage: "dumbbell")
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.purple.opacity(0.12))
                    .foregroundStyle(.purple)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .lineLimit(1)
    }

    // MARK: - Instructions

    private var instructionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("How to perform", systemImage: "list.bullet.rectangle.portrait")
                .font(.subheadline.bold())
                .foregroundStyle(.primary)

            let steps = exercise.instructions
                .components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }

            if steps.count > 1 {
                // Numbered step-by-step
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(index + 1)")
                                .font(.caption.bold())
                                .frame(width: 22, height: 22)
                                .background(Color.accentColor.opacity(0.15))
                                .foregroundStyle(Color.accentColor)
                                .clipShape(Circle())
                            Text(step)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } else {
                // Plain paragraph
                Text(exercise.instructions)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Preview image helper

private struct PreviewImageView: View {
    let media: ExerciseMedia

    var body: some View {
        Group {
            if media.type == .localImage, let uiImage = MediaHelper.loadImage(named: media.value) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .clipped()
            } else if media.type == .remoteImage, let url = URL(string: media.value) {
                if url.isGIF {
                    AnimatedGIFView(url: url, contentMode: .scaleAspectFit)
                        .background(Color(.secondarySystemFill))
                } else {
                    CachedAsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let img):
                            img.resizable().scaledToFill().clipped()
                        default:
                            Color(.systemGray5)
                        }
                    }
                }
            } else {
                Color(.systemGray5)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .clipped()
    }
}
