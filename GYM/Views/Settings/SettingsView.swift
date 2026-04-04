import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var settings = UserSettings.shared
    @State private var notifications = NotificationManager.shared
    @State private var showResetAlert = false
    @State private var exportFileURL: URL?
    @State private var showShareSheet = false
    @State private var showExportFormatPicker = false
    @State private var exportError: String?
    @State private var showExportError = false
    @State private var isExporting = false
    // Workout reminder picker state
    @State private var reminderTime: Date = {
        var c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        c.hour = UserDefaults.standard.integer(forKey: NotificationManager.reminderHourKey) > 0
            ? UserDefaults.standard.integer(forKey: NotificationManager.reminderHourKey) : 7
        c.minute = UserDefaults.standard.integer(forKey: NotificationManager.reminderMinuteKey)
        return Calendar.current.date(from: c) ?? Date()
    }()
    // Local mirror of weekdays so the day-picker buttons re-render reliably
    @State private var selectedDays: [Int] = {
        (UserDefaults.standard.array(forKey: NotificationManager.reminderDaysKey) as? [Int]) ?? [2, 4, 6]
    }()

    var body: some View {
        Form {
            unitsSection
            bodySection
            workoutSection
            notificationsSection
            generalSection
            dataSection
            infoSections
        }
        .task { await notifications.checkAuthorizationStatus() }
        .navigationTitle("Settings")
        .confirmationDialog("Export Format", isPresented: $showExportFormatPicker, titleVisibility: .visible) {
            Button("JSON") { performExport(format: .json) }
            Button("CSV (Spreadsheet)") { performExport(format: .csv) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Choose the export format for your workout data.")
        }
        .alert("Reset Settings", isPresented: $showResetAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                settings.resetAll()
            }
        } message: {
            Text("This will reset all settings to their default values. Your workout data will not be affected.")
        }
        .alert("Export Failed", isPresented: $showExportError) {
            Button("OK") {}
        } message: {
            Text(exportError ?? "An unknown error occurred.")
        }
        .sheet(isPresented: $showShareSheet) {
            if let url = exportFileURL {
                ShareSheet(items: [url])
            }
        }
    }

    // MARK: - Sections

    private var unitsSection: some View {
        Section {
            Picker("Weight Unit", selection: $settings.weightUnit) {
                ForEach(WeightUnit.allCases) { unit in
                    Text(unit.displayName).tag(unit)
                }
            }

            Picker("Distance Unit", selection: $settings.distanceUnit) {
                ForEach(DistanceUnit.allCases) { unit in
                    Text(unit.displayName).tag(unit)
                }
            }

            HStack {
                Text("Weight Increment")
                Spacer()
                TextField("", value: $settings.defaultWeightIncrement, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                Text(settings.weightUnit.rawValue)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Units")
        } footer: {
            Text("Weight increment is used when adjusting weights during a workout.")
        }
    }

    private var bodySection: some View {
        Section {
            HStack {
                Text("Bodyweight")
                Spacer()
                TextField("", value: $settings.userBodyweight, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
                Text(settings.weightUnit.rawValue)
                    .foregroundStyle(.secondary)
            }

            Toggle("Show Bodyweight in Stats", isOn: $settings.showBodyweightInStats)
        } header: {
            Text("Body")
        }
    }

    private var workoutSection: some View {
        Section {
            Stepper(value: $settings.restTimerDuration, in: 10...600, step: 5) {
                HStack {
                    Text("Rest Timer")
                    Spacer()
                    Text(formatDuration(settings.restTimerDuration))
                        .foregroundStyle(.secondary)
                }
            }

            Toggle("Rest Timer Sound", isOn: $settings.enableRestTimerSound)
            Toggle("Haptic Feedback", isOn: $settings.enableHapticFeedback)
        } header: {
            Text("Workout")
        }
    }

    // MARK: - Notifications Section

    private var notificationsSection: some View {
        Section {
            // Permission status row
            HStack {
                Label(
                    notifications.isAuthorized ? "Notifications Enabled" : "Notifications Disabled",
                    systemImage: notifications.isAuthorized ? "bell.fill" : "bell.slash.fill"
                )
                .foregroundStyle(notifications.isAuthorized ? .green : .red)
                Spacer()
                if !notifications.isAuthorized {
                    Button("Enable") {
                        Task { await notifications.requestPermission() }
                    }
                    .font(.subheadline)
                    .buttonStyle(.bordered)
                }
            }

            // Set completion notification toggle
            Toggle("Set Completion Alerts", isOn: $settings.setCompletionNotificationsEnabled)

            // Workout reminder toggle
            Toggle("Daily Workout Reminder", isOn: Binding(                get: { notifications.reminderEnabled },
                set: { enabled in
                    notifications.reminderEnabled = enabled
                    if enabled {
                        if !notifications.isAuthorized {
                            Task { await notifications.requestPermission() }
                        }
                        notifications.scheduleWorkoutReminder(
                            hour: notifications.reminderHour,
                            minute: notifications.reminderMinute,
                            weekdays: notifications.reminderWeekdays
                        )
                    } else {
                        notifications.cancelWorkoutReminder()
                    }
                }
            ))

            if notifications.reminderEnabled {
                // Time picker
                DatePicker(
                    "Reminder Time",
                    selection: $reminderTime,
                    displayedComponents: .hourAndMinute
                )
                .onChange(of: reminderTime) { _, newTime in
                    let cal = Calendar.current
                    notifications.reminderHour   = cal.component(.hour,   from: newTime)
                    notifications.reminderMinute = cal.component(.minute, from: newTime)
                    notifications.scheduleWorkoutReminder(
                        hour: notifications.reminderHour,
                        minute: notifications.reminderMinute,
                        weekdays: notifications.reminderWeekdays
                    )
                }

                // Day picker
                VStack(alignment: .leading, spacing: 10) {
                    Text("Repeat on")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    let weekdayLabels = ["S", "M", "T", "W", "T", "F", "S"]
                    HStack(spacing: 8) {
                        ForEach(1...7, id: \.self) { day in
                            let isSelected = selectedDays.contains(day)
                            Button {
                                var days = selectedDays
                                if isSelected { days.removeAll { $0 == day } }
                                else { days.append(day) }
                                days = days.sorted()
                                selectedDays = days
                                notifications.reminderWeekdays = days
                                notifications.scheduleWorkoutReminder(
                                    hour: notifications.reminderHour,
                                    minute: notifications.reminderMinute,
                                    weekdays: days
                                )
                            } label: {
                                Text(weekdayLabels[day - 1])
                                    .font(.caption.bold())
                                    .frame(width: 34, height: 34)
                                    .background(isSelected ? Color.accentColor : Color(.systemGray5))
                                    .foregroundStyle(isSelected ? .white : .primary)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            // Weekly summary
            Toggle("Weekly Summary (Sunday)", isOn: Binding(
                get: { notifications.weeklySummaryEnabled },
                set: { enabled in
                    notifications.weeklySummaryEnabled = enabled
                    if !enabled { notifications.cancelWeeklySummary() }
                }
            ))

            // Inactivity reminder
            Stepper(value: Binding(
                get: { notifications.inactivityReminderDays },
                set: { days in
                    notifications.inactivityReminderDays = days
                    notifications.scheduleInactivityReminder(afterDays: days)
                }
            ), in: 1...14) {
                HStack {
                    Text("Inactivity Reminder")
                    Spacer()
                    Text("After \(notifications.inactivityReminderDays) day\(notifications.inactivityReminderDays == 1 ? "" : "s")")
                        .foregroundStyle(.secondary)
                }
            }

        } header: {
            Text("Notifications")
        } footer: {
            Text("Get a congratulatory alert each time you finish a set, receive a nudge when your rest period ends, set a daily gym reminder, get a weekly recap on Sunday, and an inactivity nudge if you go quiet.")
        }
    }

    private var generalSection: some View {
        Section {
            Picker("Week Starts On", selection: $settings.weekStartDay) {
                Text("Sunday").tag(1)
                Text("Monday").tag(2)
                Text("Saturday").tag(7)
            }

            Picker("Appearance", selection: $settings.appTheme) {
                ForEach(AppTheme.allCases) { theme in
                    Text(theme.displayName).tag(theme)
                }
            }
        } header: {
            Text("General")
        }
    }

    private var dataSection: some View {
        Section {
            NavigationLink {
                WorkoutAIAnalysisView()
            } label: {
                HStack {
                    Label("AI Coach", systemImage: "brain.head.profile")
                        .foregroundStyle(.purple)
                    Spacer()
                    Text("Insights & Tips")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            NavigationLink {
                ProgressChartsView()
            } label: {
                HStack {
                    Label("Progress Charts", systemImage: "chart.line.uptrend.xyaxis")
                        .foregroundStyle(.blue)
                    Spacer()
                    Text("1RM, Volume, Streaks")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            NavigationLink {
                GoalsAndAchievementsView()
            } label: {
                HStack {
                    Label("Goals & Achievements", systemImage: "target")
                        .foregroundStyle(.orange)
                    Spacer()
                    Text("Track & Unlock")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            NavigationLink {
                PlateCalculatorView()
            } label: {
                HStack {
                    Label("Plate Calculator", systemImage: "scalemass.fill")
                        .foregroundStyle(.green)
                    Spacer()
                    Text("Bar Loading Guide")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Button {
                showExportFormatPicker = true
            } label: {
                HStack {
                    Label("Export Workout Data", systemImage: "square.and.arrow.up")
                    Spacer()
                    if isExporting {
                        ProgressView()
                    }
                }
            }
            .disabled(isExporting)

            Button("Reset All Settings", role: .destructive) {
                showResetAlert = true
            }
        } header: {
            Text("Data")
        }
    }

    @ViewBuilder
    private var infoSections: some View {
        Section("Your Data") {
            infoRow(icon: "icloud.fill", color: .blue, title: "iCloud Backup",
                    detail: "All your workout data is stored locally on this device using SwiftData. If you have iCloud Backup enabled, your FitSync data is automatically included in every device backup.")
        }

        Section("Storage") {
            infoRow(icon: "internaldrive.fill", color: .orange, title: "Local Storage",
                    detail: "Exercise images you upload are saved to the app's Documents folder on your device. This folder is included in iCloud device backups.")
        }

        Section("Privacy") {
            infoRow(icon: "hand.raised.fill", color: .green, title: "Your data stays with you",
                    detail: "FitSync does not collect, transmit, or share any personal data. No account or internet connection is required.")
        }

        Section("About") {
            HStack {
                Label("Author", systemImage: "person.crop.circle")
                Spacer()
                Text("Dharani K S")
                    .foregroundStyle(.secondary)
            }
            
            Link(destination: URL(string: "https://github.com/dharani-ksd")!) {
                Label("GitHub: dharani-ksd", systemImage: "link")
            }
            
            Link(destination: URL(string: "https://github.com/dharaniksd")!) {
                Label("GitHub: dharaniksd", systemImage: "link")
            }

            HStack {
                Label("App Version", systemImage: "info.circle")
                Spacer()
                Text(appVersion)
                    .foregroundStyle(.secondary)
            }

            Link(destination: URL(string: "https://support.apple.com/en-us/108978")!) {
                Label("About iCloud Backup", systemImage: "arrow.up.right.square")
            }
        }
    }

    // MARK: - Helpers

    private func infoRow(icon: String, color: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private func performExport(format: ExportFormat) {
        isExporting = true
        Task {
            do {
                let url: URL
                switch format {
                case .json:
                    url = try WorkoutDataExporter.exportJSON(context: modelContext)
                case .csv:
                    url = try WorkoutDataExporter.exportCSV(context: modelContext)
                }
                await MainActor.run {
                    exportFileURL = url
                    isExporting = false
                    showShareSheet = true
                }
            } catch {
                await MainActor.run {
                    exportError = error.localizedDescription
                    isExporting = false
                    showExportError = true
                }
            }
        }
    }

    private func formatDuration(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        if mins > 0 && secs > 0 {
            return "\(mins)m \(secs)s"
        } else if mins > 0 {
            return "\(mins)m"
        }
        return "\(secs)s"
    }
}
