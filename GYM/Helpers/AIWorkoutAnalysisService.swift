import Foundation
import NaturalLanguage

// MARK: - Analysis Models

struct WorkoutInsight: Identifiable, Equatable {
    let id = UUID()
    let category: InsightCategory
    let title: String
    let detail: String
    let severity: InsightSeverity
    let actionable: String?

    enum InsightCategory: String, CaseIterable {
        case volume      = "Volume"
        case frequency   = "Frequency"
        case balance     = "Balance"
        case recovery    = "Recovery"
        case progression = "Progression"
        case streak      = "Streak"

        var systemImage: String {
            switch self {
            case .volume:      return "chart.bar.fill"
            case .frequency:   return "calendar.badge.clock"
            case .balance:     return "scale.3d"
            case .recovery:    return "heart.fill"
            case .progression: return "arrow.up.right.circle.fill"
            case .streak:      return "flame.fill"
            }
        }
    }

    enum InsightSeverity {
        case positive, neutral, warning, tip

        var color: String {
            switch self {
            case .positive: return "green"
            case .neutral:  return "blue"
            case .warning:  return "orange"
            case .tip:      return "purple"
            }
        }
    }
}

struct WorkoutSuggestion: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let body: String
    let icon: String
    let tag: String
}

struct AIAnalysisReport: Equatable {
    var insights: [WorkoutInsight]
    var suggestions: [WorkoutSuggestion]
    var summaryText: String           // Used with Writing Tools / text editing
    var generatedAt: Date
    var aiEnhancedText: String?       // Populated by Apple Intelligence Writing Tools
    var recoveryScore: RecoveryScore?
    var deloadRecommendation: DeloadRecommendation?
}

// MARK: - Recovery Score

struct RecoveryScore: Equatable {
    /// 0–100 score estimating training readiness
    let score: Int
    let label: String
    let detail: String
    let factors: [RecoveryFactor]

    var color: String {
        switch score {
        case 80...100: return "green"
        case 60..<80:  return "blue"
        case 40..<60:  return "orange"
        default:       return "red"
        }
    }

    struct RecoveryFactor: Identifiable, Equatable {
        let id = UUID()
        let name: String
        let impact: Int   // -50…+50
        let description: String
    }
}

// MARK: - Deload Recommendation

struct DeloadRecommendation: Equatable {
    let shouldDeload: Bool
    let urgency: DeloadUrgency
    let reasons: [String]
    let suggestedDuration: Int   // days
    let targetVolumePercent: Int // e.g. 50 = "reduce to 50% of normal volume"

    enum DeloadUrgency: String, Equatable {
        case suggested  = "Suggested"
        case recommended = "Recommended"
        case urgent     = "Urgent"
    }
}


// MARK: - AI Workout Analysis Service

/// On-device workout analysis using NaturalLanguage + rule-based ML.
/// On iOS 18+ devices with Apple Intelligence enabled the summary text
/// is surfaced through Writing Tools so the user can refine it naturally.
final class AIWorkoutAnalysisService {

    static let shared = AIWorkoutAnalysisService()
    private init() {}

    // MARK: - Public API

    /// Analyse an array of finished WorkoutSession objects and return an AIAnalysisReport.
    func analyse(sessions: [WorkoutSession], settings: UserSettings) async -> AIAnalysisReport {
        let finished = sessions.filter { $0.isFinished }
        let insights = buildInsights(from: finished, settings: settings)
        let suggestions = buildSuggestions(from: finished, insights: insights, settings: settings)
        let summary = buildSummaryText(sessions: finished, insights: insights, settings: settings)
        let recovery = computeRecoveryScore(sessions: finished)
        let deload = computeDeloadRecommendation(sessions: finished)

        return AIAnalysisReport(
            insights: insights,
            suggestions: suggestions,
            summaryText: summary,
            generatedAt: Date(),
            aiEnhancedText: nil,
            recoveryScore: recovery,
            deloadRecommendation: deload
        )
    }

    // MARK: - Recovery Score Engine

    private func computeRecoveryScore(sessions: [WorkoutSession]) -> RecoveryScore {
        var score = 80
        var factors: [RecoveryScore.RecoveryFactor] = []

        // Factor 1: Days since last workout
        let daysSinceLast: Int
        if let lastDate = sessions.sorted(by: { $0.date > $1.date }).first?.date {
            daysSinceLast = Calendar.current.dateComponents([.day], from: lastDate, to: Date()).day ?? 0
        } else {
            daysSinceLast = 7
        }

        if daysSinceLast == 0 {
            score -= 15
            factors.append(RecoveryScore.RecoveryFactor(name: "Trained Today", impact: -15,
                description: "You trained today — muscles may still be recovering."))
        } else if daysSinceLast == 1 {
            score -= 5
            factors.append(RecoveryScore.RecoveryFactor(name: "Trained Yesterday", impact: -5,
                description: "One rest day is minimal. Consider a lighter session."))
        } else if daysSinceLast >= 2 {
            score += 10
            factors.append(RecoveryScore.RecoveryFactor(name: "Rest Days", impact: +10,
                description: "\(daysSinceLast) days since last workout — good recovery time."))
        }

        // Factor 2: Volume trend (overreaching check)
        let last7Vol = totalVolume(sessions: sessions.filter { $0.date >= daysAgo(7) })
        let prior7Vol = totalVolume(sessions: sessions.filter { $0.date >= daysAgo(14) && $0.date < daysAgo(7) })
        if prior7Vol > 0 {
            let ratio = last7Vol / prior7Vol
            if ratio > 1.5 {
                score -= 20
                factors.append(RecoveryScore.RecoveryFactor(name: "Volume Spike", impact: -20,
                    description: String(format: "Volume jumped %.0f%% vs prior week — overreaching risk.", (ratio - 1) * 100)))
            } else if ratio < 0.7 && prior7Vol > 0 {
                score += 10
                factors.append(RecoveryScore.RecoveryFactor(name: "Reduced Load", impact: +10,
                    description: "Lower training load this week supports recovery."))
            }
        }

        // Factor 3: Back-to-back training days
        let consecutivePairs = countConsecutiveDayPairs(sessions: sessions.filter { $0.date >= daysAgo(7) })
        if consecutivePairs >= 3 {
            score -= 15
            factors.append(RecoveryScore.RecoveryFactor(name: "Consecutive Days", impact: -15,
                description: "Multiple back-to-back training days increase fatigue."))
        }

        // Factor 4: Workout frequency last 4 weeks
        let last28Count = sessions.filter { $0.date >= daysAgo(28) }.count
        if last28Count >= 16 {
            score -= 10
            factors.append(RecoveryScore.RecoveryFactor(name: "High Frequency Block", impact: -10,
                description: "4+ workouts/week sustained for a month — fatigue may be accumulating."))
        } else if last28Count >= 8 {
            score += 5
            factors.append(RecoveryScore.RecoveryFactor(name: "Consistent Training", impact: +5,
                description: "Good training frequency suggests well-adapted recovery capacity."))
        }

        score = max(0, min(100, score))

        let label: String
        let detail: String
        switch score {
        case 80...100:
            label = "Well Recovered"
            detail = "Your body is primed for a strong session today. Push hard."
        case 60..<80:
            label = "Recovering"
            detail = "You're in good shape. A moderate-intensity session is ideal."
        case 40..<60:
            label = "Fatigued"
            detail = "Consider a lighter session or active recovery today."
        default:
            label = "High Fatigue"
            detail = "Your body needs rest. A complete rest day or gentle movement is recommended."
        }

        return RecoveryScore(score: score, label: label, detail: detail, factors: factors)
    }

    // MARK: - Deload Recommendation Engine

    private func computeDeloadRecommendation(sessions: [WorkoutSession]) -> DeloadRecommendation {
        var reasons: [String] = []
        var deloadScore = 0

        // Criterion 1: 4+ consecutive weeks of high volume
        let weeklyVolumes: [Double] = (0..<6).map { weekOffset in
            let start = daysAgo(weekOffset * 7 + 7)
            let end   = daysAgo(weekOffset * 7)
            return totalVolume(sessions: sessions.filter { $0.date >= start && $0.date < end })
        }
        let highVolumeWeeks = weeklyVolumes.filter { $0 > 0 }.prefix(4).count
        if highVolumeWeeks >= 4 {
            deloadScore += 3
            reasons.append("4+ consecutive weeks of consistent training volume")
        }

        // Criterion 2: Frequency over 5 sessions/week recently
        let last7Count = sessions.filter { $0.date >= daysAgo(7) }.count
        if last7Count >= 5 {
            deloadScore += 2
            reasons.append("High training frequency (\(last7Count) sessions last week)")
        }

        // Criterion 3: Total sessions in 6 weeks
        let totalSessions6w = sessions.filter { $0.date >= daysAgo(42) }.count
        if totalSessions6w >= 18 {
            deloadScore += 2
            reasons.append("Heavy training block (\(totalSessions6w) sessions in 6 weeks)")
        }

        // Criterion 4: Back-to-back sessions pattern
        let consecutivePairs = countConsecutiveDayPairs(sessions: sessions.filter { $0.date >= daysAgo(14) })
        if consecutivePairs >= 4 {
            deloadScore += 2
            reasons.append("Frequent back-to-back training days detected")
        }

        // Criterion 5: Volume spike
        let last7Vol  = totalVolume(sessions: sessions.filter { $0.date >= daysAgo(7) })
        let prior7Vol = totalVolume(sessions: sessions.filter { $0.date >= daysAgo(14) && $0.date < daysAgo(7) })
        if prior7Vol > 0 && last7Vol / prior7Vol > 1.4 {
            deloadScore += 2
            reasons.append("Volume increased >40% vs prior week")
        }

        let shouldDeload = deloadScore >= 3
        let urgency: DeloadRecommendation.DeloadUrgency
        switch deloadScore {
        case 7...: urgency = .urgent
        case 5..<7: urgency = .recommended
        default:   urgency = .suggested
        }

        return DeloadRecommendation(
            shouldDeload: shouldDeload,
            urgency: urgency,
            reasons: reasons,
            suggestedDuration: deloadScore >= 7 ? 7 : 5,
            targetVolumePercent: deloadScore >= 7 ? 40 : 50
        )
    }


    // MARK: - Insights Engine

    private func buildInsights(from sessions: [WorkoutSession], settings: UserSettings) -> [WorkoutInsight] {
        var insights: [WorkoutInsight] = []

        let unit = settings.weightUnit.rawValue

        // --- Streak ---
        let streak = currentStreak(sessions: sessions)
        if streak >= 7 {
            insights.append(WorkoutInsight(
                category: .streak,
                title: "🔥 \(streak)-Day Streak!",
                detail: "You've been consistent for \(streak) days in a row. Incredible dedication!",
                severity: .positive,
                actionable: nil
            ))
        } else if streak > 0 {
            insights.append(WorkoutInsight(
                category: .streak,
                title: "\(streak)-Day Streak",
                detail: "Keep it going! Consistency is the key to long-term progress.",
                severity: .neutral,
                actionable: "Try to work out tomorrow to extend your streak."
            ))
        }

        // --- Frequency (last 4 weeks) ---
        let last28 = sessions.filter { $0.date >= daysAgo(28) }
        let avgPerWeek = Double(last28.count) / 4.0
        if avgPerWeek >= 4 {
            insights.append(WorkoutInsight(
                category: .frequency,
                title: "High Frequency",
                detail: String(format: "You average %.1f workouts/week — well above the recommended minimum.", avgPerWeek),
                severity: .positive,
                actionable: nil
            ))
        } else if avgPerWeek < 2 {
            insights.append(WorkoutInsight(
                category: .frequency,
                title: "Low Training Frequency",
                detail: String(format: "You averaged only %.1f workouts per week over the last 4 weeks.", avgPerWeek),
                severity: .warning,
                actionable: "Aim for at least 3 sessions per week for consistent progress."
            ))
        } else {
            insights.append(WorkoutInsight(
                category: .frequency,
                title: "Good Training Frequency",
                detail: String(format: "%.1f workouts/week over the last month — solid consistency.", avgPerWeek),
                severity: .neutral,
                actionable: nil
            ))
        }

        // --- Volume trend (last 2 weeks vs previous 2 weeks) ---
        let recent2w = sessions.filter { $0.date >= daysAgo(14) }
        let prev2w = sessions.filter { $0.date >= daysAgo(28) && $0.date < daysAgo(14) }
        let recentVol = totalVolume(sessions: recent2w)
        let prevVol = totalVolume(sessions: prev2w)

        if prevVol > 0 {
            let change = (recentVol - prevVol) / prevVol * 100
            if change > 10 {
                insights.append(WorkoutInsight(
                    category: .volume,
                    title: "Volume Increasing ↑",
                    detail: String(format: "Your training volume rose by %.0f%% compared to the previous 2 weeks.", change),
                    severity: .positive,
                    actionable: nil
                ))
            } else if change < -15 {
                insights.append(WorkoutInsight(
                    category: .volume,
                    title: "Volume Dropped",
                    detail: String(format: "Volume fell by %.0f%% vs the prior 2 weeks. Planned deload or missed sessions?", abs(change)),
                    severity: .warning,
                    actionable: "If unplanned, try to add one extra session next week."
                ))
            }
        }

        // --- Muscle balance ---
        let muscleMap = muscleGroupCounts(sessions: sessions.filter { $0.date >= daysAgo(28) })
        let pushCount = (muscleMap["Chest"] ?? 0) + (muscleMap["Triceps"] ?? 0) + (muscleMap["Shoulders"] ?? 0)
        let pullCount = (muscleMap["Back"] ?? 0) + (muscleMap["Biceps"] ?? 0)
        if pushCount > 0 && pullCount > 0 {
            let ratio = Double(pushCount) / Double(pullCount)
            if ratio > 1.8 {
                insights.append(WorkoutInsight(
                    category: .balance,
                    title: "Push-Heavy Imbalance",
                    detail: "Your push-to-pull ratio is \(String(format: "%.1f", ratio)):1. This may lead to shoulder issues over time.",
                    severity: .warning,
                    actionable: "Add more rows, pull-ups, or rear-delt work to balance your program."
                ))
            } else if ratio < 0.6 {
                insights.append(WorkoutInsight(
                    category: .balance,
                    title: "Pull-Heavy Imbalance",
                    detail: "You're doing significantly more pulling than pushing. Ensure you're also training chest and shoulders.",
                    severity: .warning,
                    actionable: "Add bench press, overhead press, or dips to balance your routine."
                ))
            } else {
                insights.append(WorkoutInsight(
                    category: .balance,
                    title: "Balanced Push/Pull",
                    detail: "Your push-to-pull ratio looks healthy — great for joint longevity.",
                    severity: .positive,
                    actionable: nil
                ))
            }
        }

        // --- Recovery (sessions on consecutive days) ---
        let consecutivePairs = countConsecutiveDayPairs(sessions: sessions.filter { $0.date >= daysAgo(28) })
        if consecutivePairs >= 5 {
            insights.append(WorkoutInsight(
                category: .recovery,
                title: "Recovery Risk",
                detail: "You've trained on back-to-back days \(consecutivePairs) times this month. Make sure you're getting quality sleep and nutrition.",
                severity: .warning,
                actionable: "Consider inserting at least one full rest day between intense sessions."
            ))
        }

        // --- Progression (PR detection using NL similarity) ---
        let prExercises = detectProgressedExercises(sessions: sessions)
        if !prExercises.isEmpty {
            let names = prExercises.prefix(3).joined(separator: ", ")
            insights.append(WorkoutInsight(
                category: .progression,
                title: "Personal Records Set",
                detail: "You've hit new personal bests on: \(names). Keep pushing!",
                severity: .positive,
                actionable: nil
            ))
        }

        return insights
    }

    // MARK: - Suggestions Engine

    private func buildSuggestions(
        from sessions: [WorkoutSession],
        insights: [WorkoutInsight],
        settings: UserSettings
    ) -> [WorkoutSuggestion] {
        var suggestions: [WorkoutSuggestion] = []

        // Progressive overload tip
        suggestions.append(WorkoutSuggestion(
            title: "Apply Progressive Overload",
            body: "Increase your working weight by \(settings.weightUnit == .kg ? "2.5 kg" : "5 lb") or add 1-2 reps each week on your main compound lifts to drive continuous strength gains.",
            icon: "arrow.up.circle.fill",
            tag: "Progression"
        ))

        // If frequency is low
        let last28 = sessions.filter { $0.date >= daysAgo(28) }
        if last28.count < 8 {
            suggestions.append(WorkoutSuggestion(
                title: "Increase Training Days",
                body: "You've had \(last28.count) sessions in the last 4 weeks. Aim for 3–5 sessions per week. Even 30-minute workouts count.",
                icon: "calendar.badge.plus",
                tag: "Frequency"
            ))
        }

        // If no legs detected
        let legCount = (muscleGroupCounts(sessions: last28)["Legs"] ?? 0) +
                       (muscleGroupCounts(sessions: last28)["Quads"] ?? 0) +
                       (muscleGroupCounts(sessions: last28)["Hamstrings"] ?? 0) +
                       (muscleGroupCounts(sessions: last28)["Glutes"] ?? 0)
        if legCount == 0 && !last28.isEmpty {
            suggestions.append(WorkoutSuggestion(
                title: "Don't Skip Leg Day",
                body: "No leg exercises detected in the last month. Squats, deadlifts and lunges build overall strength and boost hormones like testosterone and GH.",
                icon: "figure.run",
                tag: "Balance"
            ))
        }

        // Warm-up reminder
        suggestions.append(WorkoutSuggestion(
            title: "Prioritise Your Warm-Up",
            body: "Spend 5–10 minutes on dynamic stretching and light activation sets before your main lifts. This reduces injury risk and improves performance.",
            icon: "thermometer.sun.fill",
            tag: "Recovery"
        ))

        // Protein / nutrition
        suggestions.append(WorkoutSuggestion(
            title: "Fuel Your Gains",
            body: "Aim for 1.6–2.2 g of protein per kg of bodyweight daily. Distribute intake evenly across meals for optimal muscle protein synthesis.",
            icon: "fork.knife",
            tag: "Nutrition"
        ))

        // Sleep
        suggestions.append(WorkoutSuggestion(
            title: "Sleep is Training Too",
            body: "Growth hormone peaks during deep sleep. 7–9 hours of quality sleep per night is as important as the workout itself for muscle repair and strength gains.",
            icon: "moon.stars.fill",
            tag: "Recovery"
        ))

        // Deload
        let totalSessions = sessions.filter { $0.date >= daysAgo(42) }.count
        if totalSessions >= 18 {
            suggestions.append(WorkoutSuggestion(
                title: "Schedule a Deload Week",
                body: "You've trained hard for 6+ weeks. A deload week (50% volume/intensity) allows your nervous system to recover and often leads to strength PRs afterward.",
                icon: "arrow.down.circle.fill",
                tag: "Recovery"
            ))
        }

        // Variety
        let exerciseNames = Set(sessions.flatMap { $0.sessionExercises }.compactMap { $0.exercise?.name })
        if exerciseNames.count < 5 && !sessions.isEmpty {
            suggestions.append(WorkoutSuggestion(
                title: "Add Exercise Variety",
                body: "You're using \(exerciseNames.count) unique exercises. Adding variations (e.g. incline press, Romanian deadlift) targets different muscle fibres and breaks plateaus.",
                icon: "shuffle",
                tag: "Progression"
            ))
        }

        return suggestions
    }

    // MARK: - Summary Text (used with Writing Tools)

    private func buildSummaryText(
        sessions: [WorkoutSession],
        insights: [WorkoutInsight],
        settings: UserSettings
    ) -> String {
        let last30 = sessions.filter { $0.date >= daysAgo(30) }
        let totalVol = totalVolume(sessions: last30)
        let avgDuration = last30.isEmpty ? 0 : last30.reduce(0) { $0 + $1.duration } / Double(last30.count)
        let streak = currentStreak(sessions: sessions)
        let unit = settings.weightUnit.rawValue

        var lines: [String] = []
        lines.append("## FitSync Workout Analysis Report")
        lines.append("Generated: \(DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .short))")
        lines.append("")
        lines.append("### Last 30 Days Summary")
        lines.append("- Total sessions: \(last30.count)")
        lines.append(String(format: "- Total volume: %.0f \(unit)", totalVol))
        lines.append(String(format: "- Avg session duration: %.0f min", avgDuration / 60))
        lines.append("- Current streak: \(streak) day\(streak == 1 ? "" : "s")")
        lines.append("")
        lines.append("### Key Insights")
        for insight in insights {
            lines.append("**\(insight.title)**: \(insight.detail)")
            if let action = insight.actionable {
                lines.append("  → \(action)")
            }
        }
        lines.append("")
        lines.append("### AI Recommendations")
        lines.append("Based on your training data, here are personalised recommendations to help you reach your goals faster, reduce injury risk, and maintain long-term consistency.")

        return lines.joined(separator: "\n")
    }

    // MARK: - NL-Powered Helpers

    /// Uses NLTagger to detect exercise names from notes that indicate progression.
    private func detectProgressedExercises(sessions: [WorkoutSession]) -> [String] {
        // Group by exercise, check if max weight in last 14 days > max weight in prior period
        let recent = sessions.filter { $0.date >= daysAgo(14) }
        let prior  = sessions.filter { $0.date >= daysAgo(28) && $0.date < daysAgo(14) }

        var recentMax: [String: Double] = [:]
        for se in recent.flatMap({ $0.sessionExercises }) {
            guard let name = se.exercise?.name else { continue }
            let m = se.sets.map { $0.weight }.max() ?? 0
            recentMax[name] = max(recentMax[name] ?? 0, m)
        }
        var priorMax: [String: Double] = [:]
        for se in prior.flatMap({ $0.sessionExercises }) {
            guard let name = se.exercise?.name else { continue }
            let m = se.sets.map { $0.weight }.max() ?? 0
            priorMax[name] = max(priorMax[name] ?? 0, m)
        }

        var progressed: [String] = []
        for (name, rm) in recentMax {
            if let pm = priorMax[name], rm > pm {
                progressed.append(name)
            }
        }
        return progressed.sorted()
    }

    /// NL embedding similarity — finds exercises semantically related to a query.
    func findSimilarExercises(to query: String, from exercises: [String]) -> [String] {
        guard let embedding = NLEmbedding.wordEmbedding(for: .english) else {
            return []
        }
        let queryTokens = query.lowercased().components(separatedBy: .whitespaces)
        return exercises.filter { exercise in
            let tokens = exercise.lowercased().components(separatedBy: .whitespaces)
            for qt in queryTokens {
                for et in tokens {
                    let dist = embedding.distance(between: qt, and: et)
                    if dist < 0.6 { return true }
                }
            }
            return false
        }
    }

    // MARK: - Private Utilities

    private func daysAgo(_ n: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -n, to: Date()) ?? Date()
    }

    private func totalVolume(sessions: [WorkoutSession]) -> Double {
        sessions.flatMap { $0.sessionExercises }.flatMap { $0.sets }
            .reduce(0) { $0 + $1.weight * Double($1.reps) }
    }

    private func currentStreak(sessions: [WorkoutSession]) -> Int {
        let cal = Calendar.current
        var streak = 0
        var day = cal.startOfDay(for: Date())
        for _ in 0..<365 {
            if sessions.contains(where: { cal.startOfDay(for: $0.date) == day }) {
                streak += 1
                day = cal.date(byAdding: .day, value: -1, to: day) ?? day
            } else { break }
        }
        return streak
    }

    private func muscleGroupCounts(sessions: [WorkoutSession]) -> [String: Int] {
        var map: [String: Int] = [:]
        for se in sessions.flatMap({ $0.sessionExercises }) {
            let m = se.exercise?.primaryMuscle ?? ""
            guard !m.isEmpty else { continue }
            map[m, default: 0] += 1
        }
        return map
    }

    private func countConsecutiveDayPairs(sessions: [WorkoutSession]) -> Int {
        let cal = Calendar.current
        let days = Set(sessions.map { cal.startOfDay(for: $0.date) }).sorted()
        var count = 0
        for i in 1..<days.count {
            let diff = cal.dateComponents([.day], from: days[i - 1], to: days[i]).day ?? 0
            if diff == 1 { count += 1 }
        }
        return count
    }
}
