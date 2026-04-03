import SwiftUI
import SwiftData

struct SessionDetailView: View {
    let session: WorkoutSession
    @State private var showingEditSheet = false
    @State private var settings = UserSettings.shared

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .long
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        List {
            // Edit window banner
            if session.isEditable, let remaining = session.editTimeRemaining {
                Section {
                    HStack {
                        Image(systemName: "pencil.circle.fill")
                            .foregroundStyle(.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Editing available")
                                .font(.subheadline.weight(.medium))
                            Text(remaining)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Edit") {
                            showingEditSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }
            }

            Section {
                LabeledContent("Date", value: Self.dateFormatter.string(from: session.date))
                if let template = session.template {
                    LabeledContent("Template", value: template.title)
                }
                if session.duration > 0 {
                    LabeledContent("Duration", value: durationString(session.duration))
                }
                if !session.notes.isEmpty {
                    LabeledContent("Notes", value: session.notes)
                }
            }

            ForEach(session.sortedExercises) { se in
                Section(se.exercise?.name ?? "Exercise") {
                    if se.sortedSets.isEmpty {
                        Text("No sets logged")
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                    } else {
                        // Header row
                        HStack {
                            Text("Set").frame(width: 40, alignment: .leading)
                            Spacer()
                            Text("Weight").frame(width: 70, alignment: .trailing)
                            Text("Reps").frame(width: 50, alignment: .trailing)
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)

                        ForEach(se.sortedSets) { entry in
                            HStack {
                                Text("\(entry.setNumber)").frame(width: 40, alignment: .leading)
                                Spacer()
                                Text(String(format: "%.1f %@", entry.weight, settings.weightUnit.rawValue))
                                    .frame(width: 70, alignment: .trailing)
                                Text("\(entry.reps) reps")
                                    .frame(width: 70, alignment: .trailing)
                            }
                            .font(.subheadline)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(session.template?.title ?? "Workout")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if session.isEditable {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingEditSheet = true
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }
                }
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            NavigationStack {
                EditCompletedSessionView(session: session)
            }
        }
    }

    private func durationString(_ seconds: TimeInterval) -> String {
        let m = Int(seconds) / 60
        let s = Int(seconds) % 60
        return String(format: "%d min %02d sec", m, s)
    }
}
