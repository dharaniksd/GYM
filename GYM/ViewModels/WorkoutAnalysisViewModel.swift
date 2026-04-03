import SwiftUI
import SwiftData

// MARK: - WorkoutAnalysisViewModel

@Observable
final class WorkoutAnalysisViewModel {

    // MARK: State

    var report: AIAnalysisReport?
    var isLoading: Bool = false
    var errorMessage: String?
    var selectedInsightCategory: WorkoutInsight.InsightCategory? = nil
    var selectedSuggestionTag: String? = nil
    var showWritingToolsSheet: Bool = false

    // MARK: Filtered

    var filteredInsights: [WorkoutInsight] {
        guard let cat = selectedInsightCategory else { return report?.insights ?? [] }
        return report?.insights.filter { $0.category == cat } ?? []
    }

    var filteredSuggestions: [WorkoutSuggestion] {
        guard let tag = selectedSuggestionTag else { return report?.suggestions ?? [] }
        return report?.suggestions.filter { $0.tag == tag } ?? []
    }

    var allSuggestionTags: [String] {
        let tags = report?.suggestions.map { $0.tag } ?? []
        return Array(Set(tags)).sorted()
    }

    // MARK: - Public

    func runAnalysis(sessions: [WorkoutSession], settings: UserSettings) async {
        await MainActor.run { isLoading = true; errorMessage = nil }
        let result = await AIWorkoutAnalysisService.shared.analyse(sessions: sessions, settings: settings)
        await MainActor.run {
            report = result
            isLoading = false
        }
    }

    func refreshIfNeeded(sessions: [WorkoutSession], settings: UserSettings) async {
        // Re-analyse if report is older than 1 hour or missing
        if let r = report, Date().timeIntervalSince(r.generatedAt) < 3600 { return }
        await runAnalysis(sessions: sessions, settings: settings)
    }

    /// Called when the user edits/refines summary via Apple Intelligence Writing Tools
    func applyWritingToolsResult(_ text: String) {
        guard var r = report else { return }
        r = AIAnalysisReport(
            insights: r.insights,
            suggestions: r.suggestions,
            summaryText: r.summaryText,
            generatedAt: r.generatedAt,
            aiEnhancedText: text
        )
        report = r
    }

    /// The text exposed to Writing Tools — prefers AI-enhanced version if available
    var writingToolsText: String {
        report?.aiEnhancedText ?? report?.summaryText ?? ""
    }

    // MARK: - Score

    /// 0–100 overall score computed from insights
    var overallScore: Int {
        guard let report = report, !report.insights.isEmpty else { return 0 }
        var score = 60
        for insight in report.insights {
            switch insight.severity {
            case .positive: score += 8
            case .neutral:  score += 2
            case .warning:  score -= 10
            case .tip:      score += 1
            }
        }
        return min(max(score, 0), 100)
    }

    var scoreLabel: String {
        switch overallScore {
        case 85...: return "Elite"
        case 70...: return "Strong"
        case 55...: return "Good"
        case 40...: return "Building"
        default:    return "Starting Out"
        }
    }

    var scoreColor: String {
        switch overallScore {
        case 85...: return "purple"
        case 70...: return "green"
        case 55...: return "blue"
        case 40...: return "orange"
        default:    return "red"
        }
    }
}
