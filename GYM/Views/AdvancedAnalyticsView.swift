import SwiftUI
import SwiftData
import Charts

struct AdvancedAnalyticsView: View {
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]
    @State private var selectedMetric: AnalyticsMetric = .volumeTrend
    @State private var timeRange: TimeRange = .lastMonth

    enum TimeRange: String, CaseIterable {
        case lastWeek = "Last Week"
        case lastMonth = "Last Month"
        case lastThreeMonths = "3 Months"
        case allTime = "All Time"
    }

    enum AnalyticsMetric: String, CaseIterable {
        case volumeTrend = "Volume Trend"
        case strengthProgression = "Strength"
        case workoutConsistency = "Consistency"
        case exerciseSpecific = "Exercise Analysis"
    }

    private var filteredSessions: [WorkoutSession] {
        let calendar = Calendar.current
        let now = Date()
        let startDate: Date

        switch timeRange {
        case .lastWeek:
            startDate = calendar.date(byAdding: .day, value: -7, to: now) ?? now
        case .lastMonth:
            startDate = calendar.date(byAdding: .month, value: -1, to: now) ?? now
        case .lastThreeMonths:
            startDate = calendar.date(byAdding: .month, value: -3, to: now) ?? now
        case .allTime:
            startDate = Date.distantPast
        }

        return sessions.filter { $0.date >= startDate && $0.isFinished }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Metric") {
                    Picker("Select Metric", selection: $selectedMetric) {
                        ForEach(AnalyticsMetric.allCases, id: \.self) { metric in
                            Text(metric.rawValue).tag(metric)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Time Range") {
                    Picker("Select Range", selection: $timeRange) {
                        ForEach(TimeRange.allCases, id: \.self) { range in
                            Text(range.rawValue).tag(range)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    if !filteredSessions.isEmpty {
                        switch selectedMetric {
                        case .volumeTrend:
                            VolumeTrendView(sessions: filteredSessions)
                        case .strengthProgression:
                            StrengthProgressionView(sessions: filteredSessions)
                        case .workoutConsistency:
                            ConsistencyView(sessions: filteredSessions)
                        case .exerciseSpecific:
                            ExerciseAnalysisView(sessions: filteredSessions)
                        }
                    } else {
                        ContentUnavailableView(
                            "No Data",
                            systemImage: "chart.bar.fill",
                            description: Text("Complete workouts to see analytics")
                        )
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Analytics")
        }
    }
}

// MARK: – Volume Trend

private struct VolumeTrendView: View {
    let sessions: [WorkoutSession]

    private var volumeData: [(date: Date, volume: Double)] {
        let grouped = Dictionary(grouping: sessions) { Calendar.current.startOfDay(for: $0.date) }
        return grouped.map { date, sesh in
            let volume = sesh.flatMap { $0.sessionExercises }.flatMap { $0.sets }
                .reduce(0) { $0 + Double($1.weight) * Double($1.reps) }
            return (date, volume)
        }.sorted { $0.date < $1.date }
    }

    private var totalVolume: Double {
        volumeData.reduce(0) { $0 + $1.volume }
    }

    private var avgVolume: Double {
        guard !volumeData.isEmpty else { return 0 }
        return totalVolume / Double(volumeData.count)
    }

    var body: some View {
        VStack(spacing: 16) {
            if !volumeData.isEmpty {
                Chart(volumeData, id: \.date) { item in
                    AreaMark(
                        x: .value("Date", item.date, unit: .day),
                        y: .value("Volume", item.volume)
                    )
                    .foregroundStyle(Color.accentColor.opacity(0.3))

                    PointMark(
                        x: .value("Date", item.date, unit: .day),
                        y: .value("Volume", item.volume)
                    )
                    .foregroundStyle(Color.accentColor)
                }
                .chartXAxis {
                    AxisMarks(format: .dateTime.month(.abbreviated).day())
                }
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
                .frame(height: 200)

                Divider()

                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Total Volume")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.0f %@", totalVolume, UserSettings.shared.weightUnit.rawValue))
                            .font(.headline)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Average")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.0f %@", avgVolume, UserSettings.shared.weightUnit.rawValue))
                            .font(.headline)
                    }
                }
            }
        }
    }
}

// MARK: – Strength Progression

private struct StrengthProgressionView: View {
    let sessions: [WorkoutSession]

    private var exerciseProgress: [(exercise: Exercise, firstMax: Double, lastMax: Double, improvement: Double)] {
        var exerciseData: [String: (exercise: Exercise, maxWeights: [Double])] = [:]

        for session in sessions.sorted(by: { $0.date < $1.date }) {
            for se in session.sessionExercises {
                guard let exercise = se.exercise else { continue }
                let maxWeight = se.sets.map { Double($0.weight) }.max() ?? 0
                let key = exercise.name

                if exerciseData[key] != nil {
                    exerciseData[key]?.maxWeights.append(maxWeight)
                } else {
                    exerciseData[key] = (exercise, [maxWeight])
                }
            }
        }

        return exerciseData.compactMap { _, data in
            guard data.maxWeights.count >= 2 else { return nil }
            let first = data.maxWeights.first ?? 0
            let last = data.maxWeights.last ?? 0
            let improvement = last - first
            return (data.exercise, first, last, improvement)
        }.sorted(by: { $0.improvement > $1.improvement })
    }

    var body: some View {
        VStack(spacing: 12) {
            if !exerciseProgress.isEmpty {
                ForEach(exerciseProgress.prefix(5), id: \.exercise.id) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.exercise.name)
                                .font(.subheadline.bold())
                            HStack(spacing: 8) {
                                Text(String(format: "%.1f", item.firstMax))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Image(systemName: "arrow.right")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(String(format: "%.1f", item.lastMax))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if item.improvement > 0 {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.up.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(.green)
                                Text(String(format: "+%.1f %@", item.improvement, UserSettings.shared.weightUnit.rawValue))
                                    .font(.caption.bold())
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
        }
    }
}

// MARK: – Consistency

private struct ConsistencyView: View {
    let sessions: [WorkoutSession]

    private var currentStreak: Int {
        guard !sessions.isEmpty else { return 0 }
        let calendar = Calendar.current
        var streak = 0
        var currentDate = calendar.startOfDay(for: Date())

        for _ in 0..<365 {
            let hasWorkout = sessions.contains {
                calendar.startOfDay(for: $0.date) == currentDate
            }
            if hasWorkout {
                streak += 1
                currentDate = calendar.date(byAdding: .day, value: -1, to: currentDate) ?? currentDate
            } else {
                break
            }
        }

        return streak
    }

    private var workoutsPerWeek: Double {
        guard !sessions.isEmpty else { return 0 }
        let calendar = Calendar.current
        let startDate = sessions.map { $0.date }.min() ?? Date()
        let endDate = Date()
        let weekCount = calendar.dateComponents([.weekOfYear], from: startDate, to: endDate).weekOfYear ?? 1
        return Double(sessions.count) / Double(max(1, weekCount))
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Current Streak")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(currentStreak) days")
                        .font(.headline)
                        .foregroundStyle(.orange)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Per Week Avg")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(String(format: "%.1f", workoutsPerWeek))
                        .font(.headline)
                }
            }
        }
    }
}

// MARK: – Exercise Analysis

private struct ExerciseAnalysisView: View {
    let sessions: [WorkoutSession]

    private var topExercises: [(exercise: Exercise, count: Int, totalVolume: Double)] {
        var exerciseData: [String: (exercise: Exercise, count: Int, volume: Double)] = [:]

        for session in sessions {
            for se in session.sessionExercises {
                guard let exercise = se.exercise else { continue }
                let volume = se.sets.reduce(0) { $0 + Double($1.weight) * Double($1.reps) }
                let key = exercise.name

                if let existing = exerciseData[key] {
                    exerciseData[key] = (exercise, existing.count + 1, existing.volume + volume)
                } else {
                    exerciseData[key] = (exercise, 1, volume)
                }
            }
        }

        return Array(exerciseData.map { ($0.value.exercise, $0.value.count, $0.value.volume) }
            .sorted(by: { $0.2 > $1.2 })
            .prefix(5))
    }

    var body: some View {
        VStack(spacing: 12) {
            if !topExercises.isEmpty {
                ForEach(topExercises, id: \.exercise.id) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.exercise.name)
                                .font(.subheadline.bold())
                            Text("\(item.count) times")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text(String(format: "%.0f %@", item.totalVolume, UserSettings.shared.weightUnit.rawValue))
                                .font(.headline)
                            Text("total volume")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
        }
    }
}

#Preview {
    AdvancedAnalyticsView()
        .modelContainer(for: WorkoutSession.self, inMemory: true)
}
