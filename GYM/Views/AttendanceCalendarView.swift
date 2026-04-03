import SwiftUI
import SwiftData

struct AttendanceCalendarView: View {
    @Query(sort: \AttendanceRecord.date, order: .reverse) private var records: [AttendanceRecord]
    @Environment(\.modelContext) private var context
    @State private var selectedDate = Date()
    @State private var showingAddNote = false
    @State private var selectedRecord: AttendanceRecord?
    
    private var currentMonthRecords: [AttendanceRecord] {
        let calendar = Calendar.current
        let month = calendar.component(.month, from: selectedDate)
        let year = calendar.component(.year, from: selectedDate)
        
        return records.filter { record in
            let recordMonth = calendar.component(.month, from: record.date)
            let recordYear = calendar.component(.year, from: record.date)
            return recordMonth == month && recordYear == year
        }
    }
    
    private var currentStreak: Int {
        let calendar = Calendar.current
        var streak = 0
        var currentDate = calendar.startOfDay(for: Date())
        
        for _ in 0..<365 {
            let hasWorkout = records.contains {
                calendar.startOfDay(for: $0.date) == currentDate && $0.isAttended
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
    
    private var longestStreak: Int {
        let calendar = Calendar.current
        let sortedRecords = records.filter { $0.isAttended }.sorted { $0.date < $1.date }
        guard sortedRecords.count >= 2 else { return sortedRecords.count }
        
        var longest = 1
        var current = 1
        
        for i in 1..<sortedRecords.count {
            let prevDate = calendar.startOfDay(for: sortedRecords[i - 1].date)
            let currDate = calendar.startOfDay(for: sortedRecords[i].date)
            let dayDiff = calendar.dateComponents([.day], from: prevDate, to: currDate).day ?? 0
            
            if dayDiff == 1 {
                current += 1
                longest = max(longest, current)
            } else if dayDiff > 1 {
                current = 1
            }
        }
        
        return longest
    }
    
    private var thisMonthWorkouts: Int {
        currentMonthRecords.filter { $0.isAttended }.count
    }
    
    private var totalWorkouts: Int {
        records.filter { $0.isAttended }.count
    }
    
    var body: some View {
        NavigationStack {
            List {
                // Streak stats
                Section("Performance") {
                    HStack {
                        Label("Current Streak", systemImage: "🔥")
                        Spacer()
                        Text("\(currentStreak) days")
                            .font(.headline)
                            .foregroundStyle(.orange)
                    }
                    
                    HStack {
                        Label("Longest Streak", systemImage: "⭐")
                        Spacer()
                        Text("\(longestStreak) days")
                            .font(.headline)
                            .foregroundStyle(.yellow)
                    }
                    
                    HStack {
                        Label("This Month", systemImage: "calendar")
                        Spacer()
                        Text("\(thisMonthWorkouts)")
                            .font(.headline)
                    }
                    
                    HStack {
                        Label("Total Workouts", systemImage: "checkmark.circle.fill")
                        Spacer()
                        Text("\(totalWorkouts)")
                            .font(.headline)
                            .foregroundStyle(Color.accentColor)
                    }
                }
                
                // Calendar
                Section("Calendar") {
                    CalendarGridView(
                        selectedDate: $selectedDate,
                        records: currentMonthRecords
                    )
                }
                
                // Month details
                if !currentMonthRecords.isEmpty {
                    Section("Details") {
                        ForEach(currentMonthRecords.sorted { $0.date > $1.date }, id: \.id) { record in
                            AttendanceRowView(record: record, onEdit: { selectedRecord = record })
                        }
                    }
                } else {
                    Section("Details") {
                        ContentUnavailableView(
                            "No Records",
                            systemImage: "calendar.badge.exclamationmark",
                            description: Text("No attendance records for this month")
                        )
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Attendance")
        }
        .sheet(item: $selectedRecord) { record in
            AttendanceDetailView(record: record)
                .presentationDetents([.medium, .large])
        }
    }
}

// MARK: – Calendar Grid View

private struct CalendarGridView: View {
    @Binding var selectedDate: Date
    let records: [AttendanceRecord]
    
    private let columns = Array(repeating: GridItem(.flexible()), count: 7)
    private let daySymbols = Calendar.current.shortWeekdaySymbols
    
    private var daysInMonth: [Date?] {
        let calendar = Calendar.current
        let range = calendar.range(of: .day, in: .month, for: selectedDate)!
        let numDays = range.count
        let firstDay = calendar.date(from: calendar.dateComponents([.year, .month], from: selectedDate))!
        let firstWeekday = calendar.component(.weekday, from: firstDay) - 1
        
        return Array(repeating: nil, count: firstWeekday) + (0..<numDays).map { i in
            calendar.date(byAdding: .day, value: i, to: firstDay)
        }
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // Month navigation
            HStack {
                Button {
                    withAnimation {
                        selectedDate = Calendar.current.date(byAdding: .month, value: -1, to: selectedDate) ?? selectedDate
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.headline)
                }
                
                Spacer()
                
                Text(selectedDate.formatted(.dateTime.month(.wide).year()))
                    .font(.headline)
                
                Spacer()
                
                Button {
                    withAnimation {
                        selectedDate = Calendar.current.date(byAdding: .month, value: 1, to: selectedDate) ?? selectedDate
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.headline)
                }
            }
            
            // Weekday headers
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(daySymbols, id: \.self) { day in
                    Text(day)
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                        .frame(height: 30)
                }
                
                // Days
                ForEach(daysInMonth, id: \.self) { day in
                    if let day = day {
                        let hasRecord = records.contains {
                            Calendar.current.isDate($0.date, inSameDayAs: day)
                        }
                        let attended = records.first {
                            Calendar.current.isDate($0.date, inSameDayAs: day)
                        }?.isAttended ?? false
                        
                        ZStack {
                            Circle()
                                .fill(dayBackground(hasRecord: hasRecord, attended: attended))
                            
                            Text("\(Calendar.current.component(.day, from: day))")
                                .font(.caption.bold())
                                .foregroundStyle(dayForeground(hasRecord: hasRecord, attended: attended))
                        }
                        .frame(height: 40)
                    } else {
                        Color.clear
                            .frame(height: 40)
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    private func dayBackground(hasRecord: Bool, attended: Bool) -> Color {
        if !hasRecord { return Color.gray.opacity(0.1) }
        return attended ? Color.green.opacity(0.2) : Color.red.opacity(0.2)
    }
    
    private func dayForeground(hasRecord: Bool, attended: Bool) -> Color {
        if !hasRecord { return .primary }
        return attended ? .green : .red
    }
}

// MARK: – Attendance Row View

private struct AttendanceRowView: View {
    let record: AttendanceRecord
    let onEdit: () -> Void
    
    private var durationString: String {
        let hours = Int(record.duration) / 3600
        let minutes = (Int(record.duration) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(record.date.formatted(date: .abbreviated, time: .omitted))
                        .font(.subheadline.bold())
                    if record.isAttended {
                        Label("Done", systemImage: "checkmark.circle.fill")
                            .labelStyle(.iconOnly)
                            .font(.caption)
                            .foregroundStyle(.green)
                    } else {
                        Label("Missed", systemImage: "xmark.circle.fill")
                            .labelStyle(.iconOnly)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
                
                if !record.notes.isEmpty {
                    Text(record.notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                
                if record.duration > 0 {
                    Text(durationString)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            
            Spacer()
            
            Button(action: onEdit) {
                Image(systemName: "pencil.circle.fill")
                    .font(.headline)
                    .foregroundStyle(Color.accentColor)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 8)
    }
}

// MARK: – Attendance Detail View

private struct AttendanceDetailView: View {
    @Bindable var record: AttendanceRecord
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Date") {
                    DatePicker("Date", selection: $record.date, displayedComponents: .date)
                }
                
                Section("Status") {
                    Picker("Attended", selection: $record.isAttended) {
                        Text("✅ Attended").tag(true)
                        Text("❌ Missed").tag(false)
                    }
                }
                
                Section("Duration") {
                    if record.isAttended {
                        let durationMinutes = Binding(
                            get: { Int(record.duration) / 60 },
                            set: { record.duration = TimeInterval($0 * 60) }
                        )
                        Stepper("Duration: \(Int(record.duration / 60)) min", value: durationMinutes, in: 0...300, step: 5)
                    }
                }
                
                Section("Notes") {
                    TextField("Add notes", text: $record.notes, axis: .vertical)
                        .lineLimit(3...)
                }
                
                Section {
                    Button("Delete", role: .destructive) {
                        context.delete(record)
                        try? context.save()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Attendance Record")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        try? context.save()
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    AttendanceCalendarView()
        .modelContainer(for: AttendanceRecord.self, inMemory: true)
}
