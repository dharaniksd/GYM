import SwiftUI

enum AppSection: String, Hashable, CaseIterable {
    case today       = "Today"
    case plans       = "Plans"
    case templates   = "Templates"
    case history     = "History"
    case exercises   = "Exercises"
    case attendance  = "Gym Tracker"
    case analytics   = "Analytics"
    case progress    = "Progress"
    case goals       = "Goals"
    case aiCoach     = "AI Coach"
    case settings    = "Settings"

    var systemImage: String {
        switch self {
        case .today:       return "sun.max.fill"
        case .plans:       return "calendar.badge.checkmark"
        case .templates:   return "square.grid.2x2.fill"
        case .history:     return "calendar"
        case .exercises:   return "figure.strengthtraining.traditional"
        case .attendance:  return "figure.strengthtraining.functional"
        case .analytics:   return "chart.bar.fill"
        case .progress:    return "chart.line.uptrend.xyaxis"
        case .goals:       return "target"
        case .aiCoach:     return "brain.head.profile"
        case .settings:    return "gearshape.fill"
        }
    }
}

struct RootView: View {
    @State private var selection: AppSection? = .today

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(selection: $selection) {
                Section {
                    ForEach([AppSection.today, .plans, .templates, .history, .exercises], id: \.self) { section in
                        Label(section.rawValue, systemImage: section.systemImage)
                            .tag(section)
                    }
                }
                Section("Tracking") {
                    ForEach([AppSection.attendance, .analytics, .progress, .goals], id: \.self) { section in
                        Label(section.rawValue, systemImage: section.systemImage)
                            .tag(section)
                    }
                }
                Section("Intelligence") {
                    Label(AppSection.aiCoach.rawValue, systemImage: AppSection.aiCoach.systemImage)
                        .tag(AppSection.aiCoach)
                        .foregroundStyle(.purple)
                }
                Section {
                    Label(AppSection.settings.rawValue, systemImage: AppSection.settings.systemImage)
                        .tag(AppSection.settings)
                }
            }
            .navigationTitle("FitSync")
            .listStyle(.sidebar)
        } detail: {
            NavigationStack {
                detailView(for: selection)
            }
        }
        .navigationSplitViewStyle(.balanced)
    }

    @ViewBuilder
    private func detailView(for section: AppSection?) -> some View {
        switch section {
        case .today, .none:
            TodayView()
        case .plans:
            WorkoutPlansView()
        case .templates:
            TemplatesView()
        case .history:
            HistoryView()
        case .exercises:
            ExercisesView()
        case .attendance:
            GymTrackerView()
        case .analytics:
            AdvancedAnalyticsView()
        case .progress:
            ProgressChartsView()
        case .goals:
            GoalsAndAchievementsView()
        case .aiCoach:
            WorkoutAIAnalysisView()
        case .settings:
            SettingsView()
        }
    }
}
