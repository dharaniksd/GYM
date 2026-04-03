import SwiftUI

enum AppSection: String, Hashable, CaseIterable {
    case today       = "Today"
    case templates   = "Templates"
    case history     = "History"
    case exercises   = "Exercises"
    case attendance  = "Attendance"
    case analytics   = "Analytics"
    case settings    = "Settings"

    var systemImage: String {
        switch self {
        case .today:       return "sun.max.fill"
        case .templates:   return "square.grid.2x2.fill"
        case .history:     return "calendar"
        case .exercises:   return "figure.strengthtraining.traditional"
        case .attendance:  return "checkmark.circle.fill"
        case .analytics:   return "chart.bar.fill"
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
                    ForEach([AppSection.today, .templates, .history, .exercises], id: \.self) { section in
                        Label(section.rawValue, systemImage: section.systemImage)
                            .tag(section)
                    }
                }
                Section("Tracking") {
                    ForEach([AppSection.attendance, .analytics], id: \.self) { section in
                        Label(section.rawValue, systemImage: section.systemImage)
                            .tag(section)
                    }
                }
                Section {
                    Label(AppSection.settings.rawValue, systemImage: AppSection.settings.systemImage)
                        .tag(AppSection.settings)
                }
            }
            .navigationTitle("GYM")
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
        case .templates:
            TemplatesView()
        case .history:
            HistoryView()
        case .exercises:
            ExercisesView()
        case .attendance:
            AttendanceCalendarView()
        case .analytics:
            AdvancedAnalyticsView()
        case .settings:
            SettingsView()
        }
    }
}
