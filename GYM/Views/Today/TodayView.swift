import SwiftUI
import SwiftData

// MARK: - TodayView

struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.date, order: .reverse) private var allSessions: [WorkoutSession]
    @Query(sort: \WorkoutTemplate.createdAt, order: .reverse) private var templates: [WorkoutTemplate]
    @Query(sort: \AttendanceRecord.date, order: .reverse) private var attendanceRecords: [AttendanceRecord]

    private let settings = UserSettings.shared

    @State private var showingTemplatePicker = false
    @State private var activeSession: WorkoutSession?
    @State private var navigateToSession = false
    @State private var now = Date()

    // Refresh the clock every second for live session timer
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    // MARK: - Computed properties

    private var calendar: Calendar { .current }

    private var todaySessions: [WorkoutSession] {
        allSessions.filter { calendar.isDateInToday($0.date) }
    }
    private var activeSessions: [WorkoutSession] { todaySessions.filter { !$0.isFinished } }
    private var finishedToday: [WorkoutSession]  { todaySessions.filter { $0.isFinished } }

    private var totalSetsToday: Int {
        finishedToday.reduce(0) { $0 + $1.sessionExercises.reduce(0) { $0 + $1.sets.count } }
    }
    private var totalVolumeToday: Double {
        finishedToday.reduce(0) { $0 + $1.totalVolume() }
    }
    private var totalCaloriesToday: Double {
        finishedToday.reduce(0) { $0 + $1.estimatedCaloriesBurned }
    }
    private var totalDurationToday: TimeInterval {
        finishedToday.reduce(0) { $0 + $1.duration }
    }

    /// Days this week (Mon–Sun) that had a finished session
    private var thisWeekWorkoutDays: Set<Int> {
        let weekday = calendar.component(.weekday, from: Date())   // 1=Sun
        let daysBack = (weekday + 5) % 7   // offset to Monday
        var days = Set<Int>()
        for d in 0..<7 {
            let day = calendar.date(byAdding: .day, value: -(daysBack - d), to: calendar.startOfDay(for: Date()))!
            if allSessions.filter({ $0.isFinished }).contains(where: { calendar.isDate($0.date, inSameDayAs: day) }) {
                days.insert(d)
            }
        }
        return days
    }

    private let weeklyGoal = 4   // workouts per week target

    private var weeklyWorkoutsCount: Int { thisWeekWorkoutDays.count }

    private var recentTemplates: [WorkoutTemplate] { Array(templates.prefix(6)) }

    private var currentStreak: Int {
        var streak = 0
        var day = calendar.startOfDay(for: Date())
        for _ in 0..<365 {
            let hasWorkout = allSessions.filter({ $0.isFinished })
                .contains { calendar.startOfDay(for: $0.date) == day }
            if hasWorkout {
                streak += 1
                day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
            } else { break }
        }
        return streak
    }

    private var greeting: String {
        let h = calendar.component(.hour, from: Date())
        switch h {
        case 5..<12:  return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<21: return "Good evening"
        default:      return "Night owl mode"
        }
    }

    private var greetingEmoji: String {
        let h = calendar.component(.hour, from: Date())
        switch h {
        case 5..<12:  return "🌅"
        case 12..<17: return "☀️"
        case 17..<21: return "🌆"
        default:      return "🌙"
        }
    }

    private var motivationalQuotes: [String] {
        ["Push harder than yesterday.",
         "Every rep counts. Every session matters.",
         "Your only competition is who you were yesterday.",
         "Sweat now. Shine forever.",
         "Progress, not perfection.",
         "Strong body, strong mind.",
         "One workout at a time."]
    }
    private var todayQuote: String {
        let idx = (Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1) % motivationalQuotes.count
        return motivationalQuotes[idx]
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    heroCard
                    weeklyStreak
                    ActivePlanHomeCard()
                    if !activeSessions.isEmpty { activeSessionsBanner }
                    startWorkoutSection
                    if !recentTemplates.isEmpty { recentTemplatesRow }
                    if !finishedToday.isEmpty { todaySessionsSection }
                    quoteFooter
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Today")
            .navigationBarTitleDisplayMode(.large)
            .onReceive(timer) { t in now = t }
            .navigationDestination(for: WorkoutSession.self) { session in
                if session.isFinished {
                    SessionDetailView(session: session)
                } else {
                    ActiveSessionView(session: session)
                }
            }
            .navigationDestination(for: WorkoutPlan.self) { plan in
                PlanDetailView(plan: plan)
            }
            .navigationDestination(isPresented: $navigateToSession) {
                if let s = activeSession { ActiveSessionView(session: s) }
            }
            .sheet(isPresented: $showingTemplatePicker) {
                TemplatePickerSheet { template in
                    startWorkout(from: template)
                    showingTemplatePicker = false
                }
            }
        }
    }

    // MARK: - Hero Card

    private var heroCard: some View {
        HStack(spacing: 16) {
            // Left: greeting + stats
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(greetingEmoji + " " + greeting)
                        .font(.title3.bold())
                    Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // Mini stats row
                VStack(alignment: .leading, spacing: 6) {
                    if currentStreak > 0 {
                        HeroStatRow(icon: "flame.fill", color: .orange,
                                    text: "\(currentStreak)-day streak 🔥")
                    }
                    HeroStatRow(icon: "calendar.badge.checkmark", color: .blue,
                                text: "\(weeklyWorkoutsCount)/\(weeklyGoal) workouts this week")
                    if totalDurationToday > 0 {
                        HeroStatRow(icon: "clock.fill", color: .green,
                                    text: "\(Int(totalDurationToday / 60)) min trained today")
                    }
                    if totalVolumeToday > 0 {
                        HeroStatRow(icon: "dumbbell.fill", color: .purple,
                                    text: "\(Int(totalVolumeToday)) \(settings.weightUnit.rawValue) total volume")
                    }
                    if totalCaloriesToday > 0 {
                        HeroStatRow(icon: "flame.fill", color: .orange,
                                    text: "\(Int(totalCaloriesToday)) kcal burned")
                    }
                }
            }

            Spacer(minLength: 0)

            // Right: weekly progress ring
            WeeklyProgressRing(
                completed: weeklyWorkoutsCount,
                goal: weeklyGoal
            )
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [Color.accentColor.opacity(0.12), Color(.secondarySystemGroupedBackground)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(0.15), lineWidth: 1)
        )
    }

    // MARK: - Weekly Streak Dots

    private var weeklyStreak: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("This Week")
                .font(.subheadline.bold())
                .foregroundStyle(.secondary)
                .padding(.leading, 2)

            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { dayIndex in
                    WeekDayDot(
                        dayIndex: dayIndex,
                        isWorkedOut: thisWeekWorkoutDays.contains(dayIndex)
                    )
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Active Sessions Banner

    private var activeSessionsBanner: some View {
        VStack(spacing: 8) {
            ForEach(activeSessions) { session in
                NavigationLink(value: session) {
                    ActiveSessionBannerCard(session: session, now: now)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Start Workout Section

    private var startWorkoutSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Start Workout")
                .font(.headline)
                .padding(.leading, 2)

            HStack(spacing: 12) {
                QuickActionTile(
                    icon: "bolt.fill",
                    title: "Quick Start",
                    subtitle: "Empty session",
                    color: .orange
                ) { startQuickWorkout() }

                QuickActionTile(
                    icon: "square.grid.2x2.fill",
                    title: "From Template",
                    subtitle: templates.isEmpty ? "No templates" : "\(templates.count) available",
                    color: .blue
                ) { showingTemplatePicker = true }
            }
        }
    }

    // MARK: - Recent Templates Row

    private var recentTemplatesRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recent Templates")
                    .font(.headline)
                Spacer()
                Text("Swipe to start →")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(.leading, 2)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(recentTemplates) { template in
                        RecentTemplateChip(template: template) {
                            startWorkout(from: template)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - Today's Sessions Section

    private var todaySessionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Today's Sessions", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                Spacer()
                // Summary chips
                if totalSetsToday > 0 {
                    HStack(spacing: 6) {
                        Text("\(totalSetsToday) sets")
                            .font(.caption.bold())
                            .foregroundStyle(.orange)
                        if totalVolumeToday > 0 {
                            Text("·")
                                .foregroundStyle(.secondary)
                            Text("\(Int(totalVolumeToday)) \(settings.weightUnit.rawValue)")
                                .font(.caption.bold())
                                .foregroundStyle(.purple)
                        }
                        if totalCaloriesToday > 0 {
                            Text("·")
                                .foregroundStyle(.secondary)
                            Text("\(Int(totalCaloriesToday)) kcal")
                                .font(.caption.bold())
                                .foregroundStyle(.orange)
                        }
                    }
                }
            }

            VStack(spacing: 0) {
                ForEach(Array(finishedToday.enumerated()), id: \.element.id) { idx, session in
                    NavigationLink(value: session) {
                        TodaySessionCard(session: session)
                    }
                    .buttonStyle(.plain)
                    if idx < finishedToday.count - 1 {
                        Divider().padding(.leading, 56)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    // MARK: - Quote Footer

    private var quoteFooter: some View {
        HStack(spacing: 10) {
            Image(systemName: "quote.opening")
                .font(.title3)
                .foregroundStyle(Color.accentColor.opacity(0.5))
            Text(todayQuote)
                .font(.subheadline.italic())
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
            Spacer()
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Helpers

    private func startQuickWorkout() {
        let session = WorkoutSession()
        context.insert(session)
        try? context.save()
        activeSession = session
        navigateToSession = true
    }

    private func startWorkout(from template: WorkoutTemplate) {
        let session = WorkoutSession()
        session.template = template
        context.insert(session)
        for item in template.sortedItems {
            guard let exercise = item.exercise else { continue }
            let se = SessionExercise(order: item.order)
            se.session = session
            se.exercise = exercise
            context.insert(se)
            guard item.defaultSets > 0 else { continue }
            for i in 1...item.defaultSets {
                let entry = SetEntry(setNumber: i, reps: item.defaultReps, weight: 0)
                entry.sessionExercise = se
                context.insert(entry)
            }
        }
        try? context.save()
        activeSession = session
        navigateToSession = true
    }
}

// MARK: - Weekly Progress Ring

private struct WeeklyProgressRing: View {
    let completed: Int
    let goal: Int

    private var progress: Double { min(Double(completed) / Double(goal), 1.0) }
    private var ringColor: Color {
        if progress >= 1.0 { return .green }
        if progress >= 0.5 { return .orange }
        return .accentColor
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(ringColor.opacity(0.15), lineWidth: 10)
                .frame(width: 80, height: 80)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(ringColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: 80, height: 80)
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: progress)

            VStack(spacing: 0) {
                Text("\(completed)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(ringColor)
                Text("/ \(goal)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Hero Stat Row

private struct HeroStatRow: View {
    let icon: String
    let color: Color
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption.bold())
                .foregroundStyle(color)
                .frame(width: 16)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Week Day Dot

private struct WeekDayDot: View {
    let dayIndex: Int   // 0=Mon … 6=Sun
    let isWorkedOut: Bool

    private let letters = ["M", "T", "W", "T", "F", "S", "S"]

    private var isToday: Bool {
        let weekday = Calendar.current.component(.weekday, from: Date())
        let todayIndex = (weekday + 5) % 7   // 0=Mon
        return dayIndex == todayIndex
    }

    var body: some View {
        VStack(spacing: 4) {
            Text(letters[dayIndex])
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(isToday ? Color.accentColor : .secondary)

            ZStack {
                Circle()
                    .fill(isWorkedOut
                          ? Color.green.opacity(0.85)
                          : (isToday ? Color.accentColor.opacity(0.15) : Color(.systemFill)))
                    .frame(width: 32, height: 32)
                if isWorkedOut {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                } else if isToday {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 6, height: 6)
                }
            }
            .overlay(
                isToday
                ? Circle().strokeBorder(Color.accentColor, lineWidth: 1.5)
                : nil
            )
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Active Session Banner Card

private struct ActiveSessionBannerCard: View {
    let session: WorkoutSession
    let now: Date

    private var elapsed: String {
        let seconds = Int(now.timeIntervalSince(session.date))
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, s)
            : String(format: "%d:%02d", m, s)
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.accentColor.opacity(0.15))
                    .frame(width: 46, height: 46)
                Image(systemName: "bolt.fill")
                    .font(.headline)
                    .foregroundStyle(Color.accentColor)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(session.template?.title ?? "Quick Workout")
                    .font(.headline)
                HStack(spacing: 8) {
                    Text("In progress")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.accentColor, in: Capsule())
                    Text(elapsed)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Label("Resume", systemImage: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(Color.accentColor)
                .labelStyle(.titleAndIcon)
        }
        .padding(14)
        .background(Color.accentColor.opacity(0.07),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(0.3), lineWidth: 1)
        )
    }
}

// MARK: - Quick Action Tile

private struct QuickActionTile: View {
    let icon: String
    let title: String
    let subtitle: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(color.opacity(0.15))
                        .frame(width: 44, height: 44)
                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundStyle(color)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Recent Template Chip

private struct RecentTemplateChip: View {
    let template: WorkoutTemplate
    let onStart: () -> Void

    private let cardColors: [Color] = [.blue, .purple, .orange, .green, .cyan, .pink, .indigo]
    private var accent: Color {
        cardColors[abs(template.title.hashValue) % cardColors.count]
    }

    var body: some View {
        Button(action: onStart) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(accent.opacity(0.15))
                            .frame(width: 36, height: 36)
                        Image(systemName: "square.grid.2x2.fill")
                            .font(.subheadline)
                            .foregroundStyle(accent)
                    }
                    Spacer()
                    Image(systemName: "play.circle.fill")
                        .font(.title3)
                        .foregroundStyle(accent)
                }
                Text(template.title)
                    .font(.caption.bold())
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Text("\(template.items.count) exercises")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(width: 130, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(accent.opacity(0.2), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Today Session Card

private struct TodaySessionCard: View {
    let session: WorkoutSession

    private var durationText: String {
        guard session.duration > 0 else { return "" }
        let m = Int(session.duration) / 60
        let h = m / 60
        return h > 0 ? "\(h)h \(m % 60)m" : "\(m)m"
    }

    private var volumeText: String {
        let v = session.totalVolume()
        guard v > 0 else { return "" }
        return "\(Int(v)) \(UserSettings.shared.weightUnit.rawValue)"
    }

    private var caloriesText: String {
        let c = session.estimatedCaloriesBurned
        guard c > 0 else { return "" }
        return "\(Int(c)) kcal"
    }

    private var setsCount: Int {
        session.sessionExercises.reduce(0) { $0 + $1.sets.count }
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.12))
                    .frame(width: 42, height: 42)
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.green)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(session.template?.title ?? "Quick Workout")
                    .font(.subheadline.bold())
                // Chips row
                HStack(spacing: 6) {
                    if session.sessionExercises.count > 0 {
                        StatChip(icon: "dumbbell.fill",
                                 text: "\(session.sessionExercises.count) ex",
                                 color: .blue)
                    }
                    if setsCount > 0 {
                        StatChip(icon: "flame.fill",
                                 text: "\(setsCount) sets",
                                 color: .orange)
                    }
                    if !durationText.isEmpty {
                        StatChip(icon: "clock", text: durationText, color: .green)
                    }
                    if !volumeText.isEmpty {
                        StatChip(icon: "scalemass.fill", text: volumeText, color: .purple)
                    }
                    if !caloriesText.isEmpty {
                        StatChip(icon: "flame.fill", text: caloriesText, color: .orange)
                    }
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}

// MARK: - Stat Chip

private struct StatChip: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(color)
            Text(text)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(color.opacity(0.08), in: Capsule())
    }
}

// MARK: – Template picker sheet

private struct TemplatePickerSheet: View {
    @Query private var templates: [WorkoutTemplate]
    let onSelect: (WorkoutTemplate) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(templates) { template in
                Button {
                    onSelect(template)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(template.title).font(.headline)
                        HStack(spacing: 8) {
                            if !template.notes.isEmpty {
                                Text(template.notes)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Text("\(template.items.count) exercises")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Choose Template")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

// MARK: – Session row (used in other views)

struct SessionRowView: View {
    let session: WorkoutSession

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if let tpl = session.template {
                        Text(tpl.title).font(.headline)
                    } else {
                        Text("Quick Workout").font(.headline)
                    }
                    if !session.isFinished {
                        Text("Active")
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor, in: Capsule())
                    }
                }
                Text(Self.timeFormatter.string(from: session.date))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(session.sessionExercises.count) exercises")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Today Stat Pill (kept for compatibility)

private struct TodayStatPill: View {
    let icon: String
    let value: String
    let label: String
    let color: Color

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption.bold())
                .foregroundStyle(color)
            Text(value)
                .font(.subheadline.bold())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color.opacity(0.1), in: Capsule())
    }
}
