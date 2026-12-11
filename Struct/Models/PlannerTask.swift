import Foundation
import SwiftData

nonisolated enum RecurrenceFrequency: String, CaseIterable, Codable, Identifiable, Sendable {
    case none
    case daily
    case weekdays
    case weekends
    case weekly
    case monthly

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .none: "Does Not Repeat"
        case .daily: "Every Day"
        case .weekdays: "Weekdays (Mon–Fri)"
        case .weekends: "Weekends (Sat–Sun)"
        case .weekly: "Every Week"
        case .monthly: "Every Month"
        }
    }
}

nonisolated enum EnergyImpact: String, CaseIterable, Codable, Identifiable, Sendable {
    case rechargingHigh
    case rechargingLow
    case neutral
    case drainingLow
    case drainingMedium
    case drainingHigh

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .rechargingHigh: "Deep Recharge"
        case .rechargingLow: "Light Recharge"
        case .neutral: "Neutral"
        case .drainingLow: "Light Effort"
        case .drainingMedium: "Moderate Focus"
        case .drainingHigh: "Heavy Effort"
        }
    }

    var shortLabel: String {
        switch self {
        case .rechargingHigh: "+20/hr"
        case .rechargingLow: "+10/hr"
        case .neutral: "0"
        case .drainingLow: "-10/hr"
        case .drainingMedium: "-20/hr"
        case .drainingHigh: "-30/hr"
        }
    }

    /// Positive points represent energy cost (drain), negative points represent recharge.
    var hourlyDelta: Double {
        switch self {
        case .rechargingHigh: -20
        case .rechargingLow: -10
        case .neutral: 0
        case .drainingLow: 10
        case .drainingMedium: 20
        case .drainingHigh: 30
        }
    }

    func points(forDurationMinutes minutes: Int) -> Int {
        guard hourlyDelta != 0 else { return 0 }
        let raw = (Double(max(5, minutes)) / 60.0) * hourlyDelta
        return Int(raw.rounded())
    }
}

nonisolated enum TimelineDensityMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case full
    case simplified
    case minimal

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .full: "Full"
        case .simplified: "Simplified"
        case .minimal: "Minimal"
        }
    }

    var description: String {
        switch self {
        case .full: "Timestamps, free-time prompts & task previews"
        case .simplified: "Timestamps & clean blocks without gap prompts"
        case .minimal: "Ultra-calm blocks only — timestamps hidden"
        }
    }
}

nonisolated enum TimelinePerspective: String, CaseIterable, Codable, Identifiable, Sendable {
    case daily
    case weekly
    case monthly

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .daily: "Day"
        case .weekly: "Week"
        case .monthly: "Month"
        }
    }
}

nonisolated enum ExternalTaskSource: String, Codable, Sendable {
    case native
    case appleCalendar
    case appleReminders
}

@Model
final class TaskSubtask {
    var id: UUID = UUID()
    var title: String = ""
    var isCompleted: Bool = false
    var sortOrder: Int = 0
    var parentTask: PlannerTask?

    init(id: UUID = UUID(), title: String, isCompleted: Bool = false, sortOrder: Int = 0) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.sortOrder = sortOrder
    }
}

@Model
final class PlannerTask {
    var id: UUID = UUID()
    var title: String = ""
    var notes: String = ""
    var iconName: String = "checklist"
    var colorToken: String = TaskPaletteColor.coral.rawValue
    /// Canonical yyyy-MM-dd string in user's local calendar. `nil` indicates an Inbox item.
    var dayKey: String?
    /// Minutes from midnight (`0...1439`). `nil` when All-Day or Inbox.
    var startMinuteOfDay: Int?
    var durationMinutes: Int = 15
    var isCompleted: Bool = false
    var isAllDay: Bool = false
    var isBookendAnchor: Bool = false
    var allDayOrder: Int = 0
    var inboxOrder: Int = 0

    var recurrenceRaw: String = RecurrenceFrequency.none.rawValue
    var recurrenceEndDayKey: String?
    var excludedDayKeys: [String] = []
    var completedDayKeys: [String] = []

    var energyImpactRaw: String = EnergyImpact.neutral.rawValue
    /// Offsets relative to start time in minutes (`0` = at start, `durationMinutes` = at end, `-5` = 5 min before).
    var alertOffsets: [Int] = [0]
    var alertAtEnd: Bool = true
    var customSoundName: String = "Chime"

    var externalSourceRaw: String = ExternalTaskSource.native.rawValue
    var externalIdentifier: String?
    var isHiddenLocally: Bool = false
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \TaskSubtask.parentTask)
    var subtasks: [TaskSubtask] = []

    init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        iconName: String = "checklist",
        colorToken: String = TaskPaletteColor.coral.rawValue,
        dayKey: String? = nil,
        startMinuteOfDay: Int? = nil,
        durationMinutes: Int = 15,
        isCompleted: Bool = false,
        isAllDay: Bool = false,
        isBookendAnchor: Bool = false,
        allDayOrder: Int = 0,
        inboxOrder: Int = 0,
        recurrence: RecurrenceFrequency = .none,
        recurrenceEndDayKey: String? = nil,
        energyImpact: EnergyImpact = .neutral,
        alertOffsets: [Int] = [0],
        alertAtEnd: Bool = true,
        externalSource: ExternalTaskSource = .native,
        externalIdentifier: String? = nil
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.iconName = iconName
        self.colorToken = colorToken
        self.dayKey = dayKey
        self.startMinuteOfDay = startMinuteOfDay
        self.durationMinutes = durationMinutes
        self.isCompleted = isCompleted
        self.isAllDay = isAllDay
        self.isBookendAnchor = isBookendAnchor
        self.allDayOrder = allDayOrder
        self.inboxOrder = inboxOrder
        self.recurrenceRaw = recurrence.rawValue
        self.recurrenceEndDayKey = recurrenceEndDayKey
        self.energyImpactRaw = energyImpact.rawValue
        self.alertOffsets = alertOffsets
        self.alertAtEnd = alertAtEnd
        self.externalSourceRaw = externalSource.rawValue
        self.externalIdentifier = externalIdentifier
    }

    var recurrence: RecurrenceFrequency {
        get { RecurrenceFrequency(rawValue: recurrenceRaw) ?? .none }
        set { recurrenceRaw = newValue.rawValue }
    }

    var energyImpact: EnergyImpact {
        get { EnergyImpact(rawValue: energyImpactRaw) ?? .neutral }
        set { energyImpactRaw = newValue.rawValue }
    }

    var externalSource: ExternalTaskSource {
        get { ExternalTaskSource(rawValue: externalSourceRaw) ?? .native }
        set { externalSourceRaw = newValue.rawValue }
    }

    var isExternal: Bool {
        externalSource != .native
    }

    var isInbox: Bool {
        dayKey == nil
    }

    var sortedSubtasks: [TaskSubtask] {
        subtasks.sorted { $0.sortOrder < $1.sortOrder }
    }

    func isCompleted(on targetDayKey: String) -> Bool {
        if recurrence == .none {
            return isCompleted
        }
        return completedDayKeys.contains(targetDayKey)
    }

    func toggleCompleted(on targetDayKey: String) {
        if recurrence == .none {
            isCompleted.toggle()
        } else if let idx = completedDayKeys.firstIndex(of: targetDayKey) {
            completedDayKeys.remove(at: idx)
        } else {
            completedDayKeys.append(targetDayKey)
        }
    }

    func occurs(on date: Date, calendar: Calendar = .current) -> Bool {
        guard !isHiddenLocally, let originKey = dayKey, let originDate = DayKeyFormatter.date(from: originKey, calendar: calendar) else {
            return false
        }
        let targetKey = DayKeyFormatter.string(from: date, calendar: calendar)
        if excludedDayKeys.contains(targetKey) {
            return false
        }
        if recurrence == .none {
            return originKey == targetKey
        }
        let startDay = calendar.startOfDay(for: originDate)
        let targetDay = calendar.startOfDay(for: date)
        guard targetDay >= startDay else { return false }
        if let endKey = recurrenceEndDayKey, let endDate = DayKeyFormatter.date(from: endKey, calendar: calendar),
           targetDay > calendar.startOfDay(for: endDate) {
            return false
        }

        let weekday = calendar.component(.weekday, from: targetDay)
        switch recurrence {
        case .none:
            return originKey == targetKey
        case .daily:
            return true
        case .weekdays:
            return (2...6).contains(weekday)
        case .weekends:
            return weekday == 1 || weekday == 7
        case .weekly:
            return weekday == calendar.component(.weekday, from: startDay)
        case .monthly:
            return calendar.component(.day, from: targetDay) == calendar.component(.day, from: startDay)
        }
    }
}

nonisolated enum DayKeyFormatter {
    static func string(from date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }

    static func date(from dayKey: String, calendar: Calendar = .current) -> Date? {
        let parts = dayKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        comps.hour = 12
        return calendar.date(from: comps)
    }

    static func minuteOfDay(from date: Date, calendar: Calendar = .current) -> Int {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }

    static func secondOfDay(from date: Date, calendar: Calendar = .current) -> Int {
        let comps = calendar.dateComponents([.hour, .minute, .second], from: date)
        return (comps.hour ?? 0) * 3600 + (comps.minute ?? 0) * 60 + (comps.second ?? 0)
    }

    static func formatTime(minuteOfDay: Int, calendar: Calendar = .current) -> String {
        let clamped = max(0, min(1439, minuteOfDay))
        let hour = clamped / 60
        let minute = clamped % 60
        var comps = calendar.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        let date = calendar.date(from: comps) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    static func formatDuration(minutes: Int) -> String {
        let total = max(1, minutes)
        let hours = total / 60
        let mins = total % 60
        if hours > 0 && mins > 0 {
            return "\(hours)h \(mins)m"
        } else if hours > 0 {
            return "\(hours)h"
        } else {
            return "\(mins)m"
        }
    }
}
