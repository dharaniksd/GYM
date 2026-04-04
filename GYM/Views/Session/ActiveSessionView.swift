import SwiftUI
import SwiftData
import AudioToolbox

struct ActiveSessionView: View {
    @Bindable var session: WorkoutSession
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var allExercises: [Exercise]

    @ObservedObject private var healthKit = HealthKitManager.shared
    @ObservedObject private var watchConnectivity = WatchConnectivityManager.shared
    @ObservedObject private var renpho = RenphoHealthManager.shared

    @State private var showingAddExercise = false
    @State private var elapsedSeconds = 0
    @State private var timer: Timer?
    @State private var showingFinishConfirm = false
    @State private var showingCancelConfirm = false
    @State private var showingPlateCalculator = false
    @State private var previewRequest: ExercisePreviewRequest?

    private var timeString: String {
        let h = elapsedSeconds / 3600
        let m = (elapsedSeconds % 3600) / 60
        let s = elapsedSeconds % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
    }

    private var sessionStats: SessionStats {
        SessionStats(session: session)
    }

    private var estimatedCalories: Double {
        // Live estimate during the session using elapsed time + bodyweight
        let bwKg = CalorieBurnCalculator.bodyweightInKg(settings: UserSettings.shared)
        let bw = bwKg > 20 ? bwKg : 75.0
        return CalorieBurnCalculator.estimateFromDuration(TimeInterval(elapsedSeconds), bodyweightKg: bw)
    }

    var body: some View {
        List {
            // Health sync status banner
            Section("Health Sync") {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: "heart.fill")
                                .font(.caption)
                            Text("Apple Health")
                                .font(.caption)
                            Spacer()
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(healthKit.isAuthorized ? Color.green : Color.gray)
                                    .frame(width: 8, height: 8)
                                Text(healthKit.isAuthorized ? "Connected" : "Not Connected")
                                    .font(.caption2)
                                    .foregroundStyle(healthKit.isAuthorized ? .green : .gray)
                            }
                        }
                        
                        HStack {
                            Image(systemName: "applewatch")
                                .font(.caption)
                            Text("Apple Watch")
                                .font(.caption)
                            Spacer()
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(watchConnectivity.isReachable ? Color.green : Color.gray)
                                    .frame(width: 8, height: 8)
                                Text(watchConnectivity.isReachable ? "Connected" : "Unavailable")
                                    .font(.caption2)
                                    .foregroundStyle(watchConnectivity.isReachable ? .green : .gray)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                if let error = healthKit.syncError {
                    HStack {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                        Text(error)
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
            }
            
            // Timer header
            Section {
                HStack {
                    Label("Duration", systemImage: "timer")
                    Spacer()
                    Text(timeString)
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(Color.accentColor)
                }
                if let template = session.template {
                    LabeledContent("Template", value: template.title)
                }
                
                HStack {
                    Label("Est. Calories", systemImage: "flame.fill")
                    Spacer()
                    Text(String(format: "%.0f", estimatedCalories))
                        .font(.subheadline)
                }
            }

            // Exercises
            ForEach(session.sortedExercises) { se in
                SessionExerciseSection(sessionExercise: se, previewRequest: $previewRequest)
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
                Button("Cancel") {
                    if session.sessionExercises.isEmpty {
                        cancelSession()
                    } else {
                        showingCancelConfirm = true
                    }
                }
                    .foregroundStyle(.red)
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingPlateCalculator = true
                } label: {
                    Image(systemName: "scalemass.fill")
                }
            }
        }
        .sheet(isPresented: $showingAddExercise) {
            ExercisePickerForSession { exercise in
                addExercise(exercise)
                showingAddExercise = false
            }
        }
        .sheet(isPresented: $showingPlateCalculator) {
            PlateCalculatorView()
        }
        .sheet(item: $previewRequest) { request in
            ExercisePreviewSheet(
                exercise: request.exercise,
                onStart: request.isForStart ? {
                    request.onStart()
                    previewRequest = nil
                } : nil
            )
        }
        .confirmationDialog("Finish Workout?", isPresented: $showingFinishConfirm, titleVisibility: .visible) {
            Button("Finish") { finishSession() }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Discard Workout?", isPresented: $showingCancelConfirm) {
            Button("Discard", role: .destructive) { cancelSession() }
            Button("Keep Working", role: .cancel) {}
        } message: {
            Text("You have logged exercises in this workout. Are you sure you want to discard all your progress?")
        }
        .onAppear { startTimer() }
        .onDisappear { stopTimer() }
        .task {
            healthKit.setup()
            watchConnectivity.setup()
        }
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
        // Add one default set (cardio: 10 min level 5; strength: 10 reps 0 kg)
        let entry: SetEntry
        if exercise.isCardio {
            entry = SetEntry(setNumber: 1, reps: 0, weight: 0, durationSeconds: 600, cardioLevel: 5)
        } else {
            entry = SetEntry(setNumber: 1, reps: 10, weight: 0)
        }
        entry.sessionExercise = se
        context.insert(entry)
        try? context.save()
    }

    private func finishSession() {
        stopTimer()
        session.isFinished = true
        session.completedAt = Date()
        session.duration = TimeInterval(elapsedSeconds)

        // Persist accurate calorie burn (uses full set data now that session is complete)
        session.estimatedCaloriesBurned = CalorieBurnCalculator.totalCalories(for: session)
        
        // Reset inactivity reminder (user just worked out)
        NotificationManager.shared.scheduleInactivityReminder(afterDays: NotificationManager.shared.inactivityReminderDays)
        // Create attendance record
        let record = AttendanceRecord(
            date: session.date,
            isAttended: true,
            sessionId: session.id.uuidString,
            duration: TimeInterval(elapsedSeconds)
        )
        context.insert(record)
        
        // Sync with Apple Health
        if healthKit.isAuthorized {
            healthKit.saveWorkout(
                date: session.date,
                duration: TimeInterval(elapsedSeconds),
                calories: session.estimatedCaloriesBurned,
                exerciseCount: session.sessionExercises.count,
                totalVolume: sessionStats.totalVolume
            )
        }

        // Send to Apple Watch
        watchConnectivity.sendActiveWorkout(
            duration: TimeInterval(elapsedSeconds),
            exerciseCount: session.sessionExercises.count,
            totalVolume: sessionStats.totalVolume,
            totalSets: sessionStats.setCount,
            estimatedCalories: session.estimatedCaloriesBurned
        )
        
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
    @Binding var previewRequest: ExercisePreviewRequest?

    @State private var isStarted = false
    @State private var restSecondsRemaining: Int = 0
    @State private var restTotalSeconds: Int = 0
    @State private var restForSetNumber: Int = 0
    @State private var restNextSetNumber: Int = 0
    @State private var restTimer: Timer?

    private var exerciseName: String {
        sessionExercise.exercise?.name ?? "Exercise"
    }
    private var isCardio: Bool {
        sessionExercise.exercise?.isCardio ?? false
    }
    private var isResting: Bool { restSecondsRemaining > 0 }

    var body: some View {
        Section {
            // Start / In Progress banner
            if !isStarted {
                Button {
                    if let exercise = sessionExercise.exercise {
                        previewRequest = ExercisePreviewRequest(
                            exercise: exercise,
                            isForStart: true,
                            onStart: { isStarted = true }
                        )
                    } else {
                        isStarted = true
                    }
                } label: {
                    Label("Start \(exerciseName)", systemImage: "play.fill")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(.white)
                }
                .listRowBackground(Color.green)
            } else {
                HStack {
                    Image(systemName: "figure.strengthtraining.traditional")
                        .foregroundStyle(.green)
                    Text("In Progress")
                        .font(.subheadline.bold())
                        .foregroundStyle(.green)
                    Spacer()
                    Button("Done") {
                        isStarted = false
                        stopRestTimer()
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }

            // ── Inline Rest Timer Banner ────────────────────────────────
            if isResting {
                InlineRestTimerBanner(
                    secondsRemaining: restSecondsRemaining,
                    totalSeconds: restTotalSeconds,
                    completedSet: restForSetNumber,
                    nextSet: restNextSetNumber,
                    onSkip: { stopRestTimer() }
                )
                .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
                .listRowBackground(Color.clear)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            // ───────────────────────────────────────────────────────

            ForEach(sessionExercise.sortedSets) { setEntry in
                SetEntryRow(
                    setEntry: setEntry,
                    isExerciseStarted: isStarted,
                    isCardio: isCardio,
                    exerciseName: exerciseName,
                    totalSets: sessionExercise.sets.count,
                    onSetDone: { setNum, nextNum in
                        startRestTimer(completedSet: setNum, nextSet: nextNum)
                    }
                )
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
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(exerciseName)
                        .textCase(.none)
                    if isCardio {
                        Image(systemName: "heart.fill")
                            .font(.caption2)
                            .foregroundStyle(.pink)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.pink.opacity(0.12))
                            .clipShape(Capsule())
                    }
                    // Info button — shows exercise preview
                    if let exercise = sessionExercise.exercise {
                        Button {
                            previewRequest = ExercisePreviewRequest(
                                exercise: exercise,
                                isForStart: false,
                                onStart: {}
                            )
                        } label: {
                            Image(systemName: "info.circle")
                                .font(.caption)
                                .foregroundStyle(Color.accentColor)
                        }
                        .buttonStyle(.plain)
                    }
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

                // 1RM hint (strength only)
                if !isCardio {
                    let best1RM = sessionExercise.bestEstimated1RM()
                    if best1RM > 0 {
                        HStack(spacing: 6) {
                            Image(systemName: "trophy.fill")
                                .font(.caption2)
                                .foregroundStyle(.yellow)
                            Text(String(format: "Est. 1RM: %.1f %@", best1RM, UserSettings.shared.weightUnit.rawValue))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            if let suggested = sessionExercise.suggestedNextWeight() {
                                Text("→")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text(String(format: "Next: %.1f %@", suggested, UserSettings.shared.weightUnit.rawValue))
                                    .font(.caption2.bold())
                                    .foregroundStyle(.green)
                            }
                        }
                        .textCase(.none)
                    }
                }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: isResting)
    }

    // MARK: – Rest timer helpers

    private func startRestTimer(completedSet: Int, nextSet: Int) {
        stopRestTimer()
        let duration = UserSettings.shared.restTimerDuration
        restTotalSeconds     = duration
        restSecondsRemaining = duration
        restForSetNumber     = completedSet
        restNextSetNumber    = nextSet

        NotificationManager.shared.scheduleRestTimerNotification(
            afterSeconds: duration,
            exerciseName: exerciseName,
            nextSetNumber: nextSet
        )

        restTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if restSecondsRemaining > 1 {
                restSecondsRemaining -= 1
            } else {
                finishRestTimer()
            }
        }
    }

    private func stopRestTimer() {
        restTimer?.invalidate()
        restTimer = nil
        NotificationManager.shared.cancelRestTimerNotification()
        withAnimation { restSecondsRemaining = 0 }
    }

    private func finishRestTimer() {
        restTimer?.invalidate()
        restTimer = nil
        NotificationManager.shared.cancelRestTimerNotification()
        withAnimation { restSecondsRemaining = 0 }
        if UserSettings.shared.enableHapticFeedback {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        if UserSettings.shared.enableRestTimerSound {
            AudioServicesPlaySystemSound(1016)
        }
    }

    private func addSet() {
        let nextNumber = (sessionExercise.sets.map { $0.setNumber }.max() ?? 0) + 1
        let entry: SetEntry
        if isCardio {
            let prevDuration = sessionExercise.sortedSets.last?.durationSeconds ?? 600
            let prevLevel    = sessionExercise.sortedSets.last?.cardioLevel ?? 5
            entry = SetEntry(setNumber: nextNumber, durationSeconds: prevDuration, cardioLevel: prevLevel)
        } else {
            let prevWeight = sessionExercise.sortedSets.last?.weight ?? 0
            let prevReps   = sessionExercise.sortedSets.last?.reps ?? 10
            entry = SetEntry(setNumber: nextNumber, reps: prevReps, weight: prevWeight)
        }
        entry.sessionExercise = sessionExercise
        context.insert(entry)
        try? context.save()
    }
}

// MARK: – Inline Rest Timer Banner

private struct InlineRestTimerBanner: View {
    let secondsRemaining: Int
    let totalSeconds: Int
    let completedSet: Int
    let nextSet: Int
    let onSkip: () -> Void

    private var progress: Double {
        guard totalSeconds > 0 else { return 1 }
        return Double(totalSeconds - secondsRemaining) / Double(totalSeconds)
    }
    private var timerColor: Color {
        if secondsRemaining <= 10 { return .red }
        if secondsRemaining <= 30 { return .orange }
        return .green
    }
    private var displayTime: String {
        let m = secondsRemaining / 60
        let s = secondsRemaining % 60
        return String(format: "%d:%02d", m, s)
    }

    var body: some View {
        HStack(spacing: 12) {
            // Circular ring + countdown
            ZStack {
                Circle()
                    .stroke(Color(.systemGray5), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(timerColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: progress)
                Text(displayTime)
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(timerColor)
                    .contentTransition(.numericText())
            }
            .frame(width: 56, height: 56)

            // Text info
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                    Text("Set \(completedSet) complete — resting")
                        .font(.caption.bold())
                }
                Text("Set \(nextSet) starts in \(displayTime)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }

            Spacer()

            // Skip
            Button(action: onSkip) {
                Text("Skip")
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(timerColor.opacity(0.15))
                    .foregroundStyle(timerColor)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 14)
                .fill(timerColor.opacity(0.07))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(timerColor.opacity(0.3), lineWidth: 1)
                )
        }
    }
}

// MARK: – Set entry row

private struct SetEntryRow: View {
    @Bindable var setEntry: SetEntry
    @Environment(\.modelContext) private var context

    let isExerciseStarted: Bool
    let isCardio: Bool
    let exerciseName: String
    let totalSets: Int
    let onSetDone: (Int, Int) -> Void  // (completedSet, nextSet)

    @State private var isDone = false
    @State private var settings = UserSettings.shared

    // Formatted duration for display/editing (MM:SS)
    @State private var durationText: String = ""

    var body: some View {
        HStack(spacing: 12) {
            // Set number + done indicator
            ZStack {
                Circle()
                    .fill(isDone ? Color.green : setTypeColor(setEntry.setType).opacity(0.15))
                    .frame(width: 28, height: 28)
                if isDone {
                    Image(systemName: "checkmark")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                } else {
                    Text(setEntry.setType == .working ? "\(setEntry.setNumber)" : setEntry.setType.shortName)
                        .font(.caption.bold())
                        .foregroundStyle(setTypeColor(setEntry.setType))
                }
            }

            if isCardio {
                // ── Cardio: Duration + Level ────────────────────────────
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("10:00", text: $durationText)
                        .keyboardType(.numbersAndPunctuation)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 54)
                        .textFieldStyle(.roundedBorder)
                        .disabled(isDone)
                        .onAppear { durationText = formatDuration(setEntry.durationSeconds) }
                        .onChange(of: durationText) { _, v in
                            setEntry.durationSeconds = parseDuration(v)
                            try? context.save()
                        }
                    Text("min")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 4) {
                    Image(systemName: "speedometer")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Stepper(value: $setEntry.cardioLevel, in: 1...10) {
                        Text("Lvl \(setEntry.cardioLevel)")
                            .font(.caption.bold())
                            .frame(width: 44, alignment: .trailing)
                    }
                    .disabled(isDone)
                    .onChange(of: setEntry.cardioLevel) { _, _ in try? context.save() }
                }
            } else {
                // ── Strength: Set type menu + Weight + Reps ────────────
                Menu {
                    ForEach(SetType.allCases, id: \.self) { type in
                        Button {
                            setEntry.setType = type
                            try? context.save()
                        } label: {
                            Label(type.displayName, systemImage: type == setEntry.setType ? "checkmark" : "")
                        }
                    }
                } label: {
                    Text(setEntry.setType.displayName)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(setTypeColor(setEntry.setType).opacity(0.12))
                        .foregroundStyle(setTypeColor(setEntry.setType))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                // Weight
                HStack(spacing: 4) {
                    TextField("0", value: $setEntry.weight, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 54)
                        .textFieldStyle(.roundedBorder)
                        .disabled(isDone)
                    Text(settings.weightUnit.rawValue)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // Reps
                HStack(spacing: 4) {
                    TextField("0", value: $setEntry.reps, format: .number)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 44)
                        .textFieldStyle(.roundedBorder)
                        .disabled(isDone)
                    Text("reps")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            // Done button (only shown while exercise is started)
            if isExerciseStarted {
                if isDone {
                    Button {
                        isDone = false
                    } label: {
                        Image(systemName: "arrow.uturn.left.circle")
                            .foregroundStyle(.orange)
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        markDone()
                    } label: {
                        Text("Done")
                            .font(.caption.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.green)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .opacity(isDone ? 0.6 : 1.0)
        .animation(.easeInOut(duration: 0.2), value: isDone)
        .onChange(of: setEntry.weight) { _, _ in try? context.save() }
        .onChange(of: setEntry.reps) { _, _ in try? context.save() }
    }

    // MARK: Helpers

    private func setTypeColor(_ type: SetType) -> Color {
        switch type {
        case .warmup:  return .orange
        case .working: return .blue
        case .dropset: return .purple
        case .failure: return .red
        }
    }

    /// Format seconds to "MM:SS"
    private func formatDuration(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%d:%02d", m, s)
    }

    /// Parse "MM:SS" or plain minutes into seconds
    private func parseDuration(_ text: String) -> Int {
        let parts = text.split(separator: ":").map { Int($0) ?? 0 }
        if parts.count == 2 {
            return parts[0] * 60 + parts[1]
        } else if parts.count == 1 {
            return parts[0] * 60
        }
        return 0
    }

    private func markDone() {
        setEntry.completedAt = Date()
        isDone = true
        try? context.save()

        // Haptic feedback
        if UserSettings.shared.enableHapticFeedback {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
        }

        // Set-completion notification
        if !isCardio && UserSettings.shared.setCompletionNotificationsEnabled {
            NotificationManager.shared.scheduleSetCompletionNotification(
                setNumber: setEntry.setNumber,
                exerciseName: exerciseName,
                reps: setEntry.reps,
                weight: Double(setEntry.weight),
                weightUnit: UserSettings.shared.weightUnit.rawValue
            )
        }

        // Trigger rest timer if not last set
        let nextSet = setEntry.setNumber + 1
        if setEntry.setNumber < totalSets {
            onSetDone(setEntry.setNumber, nextSet)
        }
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

// MARK: – Session Stats Model

private struct SessionStats {
    let session: WorkoutSession
    let totalVolume: Double
    let setCount: Int
    let exerciseCount: Int
    let totalReps: Int
    let avgRepsPerSet: Double

    init(session: WorkoutSession) {
        self.session = session
        self.setCount = session.sessionExercises.flatMap { $0.sets }.count
        self.exerciseCount = session.sessionExercises.count

        let sets = session.sessionExercises.flatMap { $0.sets }
        self.totalVolume = sets.reduce(0) { $0 + Double($1.weight) * Double($1.reps) }
        self.totalReps = sets.reduce(0) { $0 + $1.reps }
        self.avgRepsPerSet = setCount > 0 ? Double(totalReps) / Double(setCount) : 0
    }
}
