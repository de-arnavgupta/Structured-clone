import EventKit
import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class EventKitImporter {
    static let shared = EventKitImporter()

    private let store = EKEventStore()
    var hasCalendarAccess = false
    var hasRemindersAccess = false

    private init() {
        refreshPermissions()
    }

    func refreshPermissions() {
        let calStatus = EKEventStore.authorizationStatus(for: .event)
        hasCalendarAccess = calStatus == .fullAccess || calStatus == .writeOnly
        let remStatus = EKEventStore.authorizationStatus(for: .reminder)
        hasRemindersAccess = remStatus == .fullAccess
    }

    func requestCalendarAccess() async -> Bool {
        do {
            let granted = try await store.requestFullAccessToEvents()
            refreshPermissions()
            return granted
        } catch {
            refreshPermissions()
            return false
        }
    }

    func requestRemindersAccess() async -> Bool {
        do {
            let granted = try await store.requestFullAccessToReminders()
            refreshPermissions()
            return granted
        } catch {
            refreshPermissions()
            return false
        }
    }

    func importUpcomingItems(into context: ModelContext, importCalendars: Bool, importReminders: Bool) async {
        refreshPermissions()
        let existingDescriptor = FetchDescriptor<PlannerTask>()
        let existingTasks = (try? context.fetch(existingDescriptor)) ?? []
        var existingByExternalID: [String: PlannerTask] = [:]
        for task in existingTasks {
            if let extID = task.externalIdentifier {
                existingByExternalID[extID] = task
            }
        }

        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: Date())) ?? Date()
        let end = calendar.date(byAdding: .day, value: 14, to: start) ?? Date()

        if importCalendars && hasCalendarAccess {
            let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
            let events = store.events(matching: predicate)
            for event in events {
                guard let eventID = event.eventIdentifier else { continue }
                let dayKey = DayKeyFormatter.string(from: event.startDate, calendar: calendar)
                let startMinute = event.isAllDay ? nil : DayKeyFormatter.minuteOfDay(from: event.startDate, calendar: calendar)
                let duration = max(15, Int(event.endDate.timeIntervalSince(event.startDate) / 60))
                let uniqueKey = "cal-\(eventID)-\(dayKey)"

                if let existing = existingByExternalID[uniqueKey] {
                    existing.title = event.title ?? "Calendar Event"
                    existing.startMinuteOfDay = startMinute
                    existing.durationMinutes = duration
                    existing.isAllDay = event.isAllDay
                } else {
                    let imported = PlannerTask(
                        title: event.title ?? "Calendar Event",
                        notes: event.notes ?? "",
                        iconName: IconSuggestionEngine.suggestSymbol(for: event.title ?? ""),
                        colorToken: TaskPaletteColor.sky.rawValue,
                        dayKey: dayKey,
                        startMinuteOfDay: startMinute,
                        durationMinutes: duration,
                        isAllDay: event.isAllDay,
                        energyImpact: .neutral,
                        alertOffsets: [],
                        alertAtEnd: false,
                        externalSource: .appleCalendar,
                        externalIdentifier: uniqueKey
                    )
                    context.insert(imported)
                }
            }
        }

        if importReminders && hasRemindersAccess {
            let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: end, calendars: nil)
            let reminders: [EKReminder] = await withCheckedContinuation { continuation in
                store.fetchReminders(matching: predicate) { result in
                    continuation.resume(returning: result ?? [])
                }
            }

            for reminder in reminders {
                let remID = "rem-\(reminder.calendarItemIdentifier)"
                let dueDate = reminder.dueDateComponents.flatMap { calendar.date(from: $0) }
                let dayKey = dueDate.map { DayKeyFormatter.string(from: $0, calendar: calendar) }
                let hasTime = reminder.dueDateComponents?.hour != nil
                let startMinute = (dueDate != nil && hasTime) ? DayKeyFormatter.minuteOfDay(from: dueDate!, calendar: calendar) : nil
                let isAllDay = dayKey != nil && !hasTime

                if let existing = existingByExternalID[remID] {
                    existing.title = reminder.title ?? "Reminder"
                    existing.dayKey = dayKey
                    existing.startMinuteOfDay = startMinute
                    existing.isAllDay = isAllDay
                } else {
                    let imported = PlannerTask(
                        title: reminder.title ?? "Reminder",
                        notes: reminder.notes ?? "",
                        iconName: IconSuggestionEngine.suggestSymbol(for: reminder.title ?? ""),
                        colorToken: TaskPaletteColor.peach.rawValue,
                        dayKey: dayKey,
                        startMinuteOfDay: startMinute,
                        durationMinutes: 15,
                        isAllDay: isAllDay,
                        energyImpact: .neutral,
                        alertOffsets: [],
                        alertAtEnd: false,
                        externalSource: .appleReminders,
                        externalIdentifier: remID
                    )
                    context.insert(imported)
                }
            }
        }

        try? context.save()
    }
}
