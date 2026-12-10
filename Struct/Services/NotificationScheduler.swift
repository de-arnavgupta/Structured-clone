import Foundation
import Observation
import UserNotifications

@MainActor
@Observable
final class NotificationScheduler {
    static let shared = NotificationScheduler()

    var authorizationStatus: UNAuthorizationStatus = .notDetermined

    private init() {}

    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    func requestAuthorization() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            await refreshAuthorizationStatus()
            return granted
        } catch {
            await refreshAuthorizationStatus()
            return false
        }
    }

    func syncNotifications(
        for tasks: [PlannerTask],
        morningPlanningEnabled: Bool,
        morningHour: Int = 8,
        morningMinute: Int = 0,
        overdueNudgeEnabled: Bool
    ) async {
        await refreshAuthorizationStatus()
        guard authorizationStatus == .authorized || authorizationStatus == .provisional else { return }

        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        let now = Date()
        let calendar = Calendar.current
        let todayKey = DayKeyFormatter.string(from: now, calendar: calendar)
        let currentMinute = DayKeyFormatter.minuteOfDay(from: now, calendar: calendar)

        // Schedule up to the next 48 local task notifications within Apple's 64-pending limit.
        var scheduledCount = 0
        for dayOffset in 0..<2 where scheduledCount < 48 {
            guard let targetDate = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
            let dayKey = DayKeyFormatter.string(from: targetDate, calendar: calendar)
            let dayBlocks = TimelineLayoutEngine.dayBlocks(from: tasks, on: targetDate, calendar: calendar)

            for block in dayBlocks where !block.isCompleted && !block.isBookendAnchor {
                let matchingTask = tasks.first { $0.id == block.taskID }
                var offsets = matchingTask?.alertOffsets ?? [0]
                if matchingTask?.alertAtEnd == true {
                    offsets.append(block.durationMinutes)
                }

                for offset in Set(offsets) where scheduledCount < 48 {
                    let triggerMinute = block.startMinute + offset
                    guard triggerMinute >= 0 && triggerMinute < 1440 else { continue }
                    if dayOffset == 0 && triggerMinute <= currentMinute { continue }

                    var comps = calendar.dateComponents([.year, .month, .day], from: targetDate)
                    comps.hour = triggerMinute / 60
                    comps.minute = triggerMinute % 60
                    comps.second = 0

                    let content = UNMutableNotificationContent()
                    content.title = offset == block.durationMinutes ? "Time's up: \(block.title)" : block.title
                    content.body = offset == block.durationMinutes
                        ? "Tap to check it off or adjust your timeline."
                        : (offset == 0 ? "Starting now (\(DayKeyFormatter.formatDuration(minutes: block.durationMinutes)))" : "Starts in \(abs(offset)) min")
                    content.sound = .default
                    content.interruptionLevel = .timeSensitive

                    let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                    let id = "task-\(block.taskID.uuidString)-\(dayKey)-\(offset)"
                    try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
                    scheduledCount += 1
                }
            }
        }

        if morningPlanningEnabled {
            var comps = DateComponents()
            comps.hour = morningHour
            comps.minute = morningMinute
            let content = UNMutableNotificationContent()
            content.title = "Good morning — shape your day"
            content.body = "Open your visual timeline to place today's tasks."
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            try? await center.add(UNNotificationRequest(identifier: "struct-morning-planning", content: content, trigger: trigger))
        }

        if overdueNudgeEnabled {
            let passedUnfinished = TimelineLayoutEngine.dayBlocks(from: tasks, on: now, calendar: calendar)
                .filter { !$0.isCompleted && !$0.isBookendAnchor && $0.endMinute < currentMinute }
            if passedUnfinished.count > 3 {
                let content = UNMutableNotificationContent()
                content.title = "Need a quick reset?"
                content.body = "You have \(passedUnfinished.count) unfinished blocks today — Replan can clear them gently."
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 900, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: "struct-overdue-nudge-\(todayKey)", content: content, trigger: trigger))
            }
        }
    }
}
