import AppIntents
import Foundation
import Observation
import WidgetKit

nonisolated enum PendingDeepLinkAction: Equatable, Sendable {
    case createTimelineTask
    case createInboxTask
    case openTask(UUID)
    case focusCurrentTask
}

@MainActor
@Observable
final class PendingIntentActionStore {
    static let shared = PendingIntentActionStore()

    var pendingAction: PendingDeepLinkAction?

    private init() {}

    func consume() -> PendingDeepLinkAction? {
        defer { pendingAction = nil }
        return pendingAction
    }
}

struct OpenNewTimelineTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Add Timeline Task"
    static var description = IntentDescription("Opens Struct to add a new scheduled task on today's timeline.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        PendingIntentActionStore.shared.pendingAction = .createTimelineTask
        return .result()
    }
}

struct OpenNewInboxTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Add Inbox Task"
    static var description = IntentDescription("Opens Struct to quickly capture an untimed task in your Inbox.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        PendingIntentActionStore.shared.pendingAction = .createInboxTask
        return .result()
    }
}

struct StartFocusQuickIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Focus Now"
    static var description = IntentDescription("Opens the Focus Timer on your current or next scheduled task.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        PendingIntentActionStore.shared.pendingAction = .focusCurrentTask
        return .result()
    }
}

struct ShowTodayScheduleIntent: AppIntent {
    static var title: LocalizedStringResource = "Today's Schedule"
    static var description = IntentDescription("Summarizes your upcoming tasks scheduled for today in Struct.")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let snapshot = WidgetSnapshotStore.load()
        let upcoming = snapshot.upcomingBlocks.filter { !$0.isCompleted }
        if upcoming.isEmpty {
            return .result(dialog: "Your timeline is clear for the rest of today.")
        }
        let summary = upcoming.prefix(4).map { item in
            if let minute = item.startMinute {
                return "\(item.title) at \(Self.formatClock(minute: minute))"
            }
            return item.title
        }.joined(separator: ", ")
        return .result(dialog: "Upcoming today: \(summary).")
    }

    private static func formatClock(minute: Int) -> String {
        let clamped = max(0, min(1439, minute))
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = clamped / 60
        comps.minute = clamped % 60
        let date = Calendar.current.date(from: comps) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
}

struct ToggleWidgetTaskCompletionIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Task Completion"
    static var description = IntentDescription("Marks a task complete or incomplete from a widget.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Task ID")
    var taskID: String

    init() {}

    init(taskID: UUID) {
        self.taskID = taskID.uuidString
    }

    func perform() async throws -> some IntentResult {
        guard let uuid = UUID(uuidString: taskID) else { return .result() }
        var snapshot = WidgetSnapshotStore.load()
        var toggledState: Bool?
        snapshot.upcomingBlocks = snapshot.upcomingBlocks.map { item in
            guard item.id == uuid else { return item }
            let nextCompleted = !item.isCompleted
            toggledState = nextCompleted
            return WidgetTaskItem(
                id: item.id,
                title: item.title,
                iconName: item.iconName,
                colorToken: item.colorToken,
                startMinute: item.startMinute,
                durationMinutes: item.durationMinutes,
                isCompleted: nextCompleted,
                isAllDay: item.isAllDay
            )
        }
        snapshot.inboxItems = snapshot.inboxItems.map { item in
            guard item.id == uuid else { return item }
            let nextCompleted = !item.isCompleted
            toggledState = nextCompleted
            return WidgetTaskItem(
                id: item.id,
                title: item.title,
                iconName: item.iconName,
                colorToken: item.colorToken,
                startMinute: item.startMinute,
                durationMinutes: item.durationMinutes,
                isCompleted: nextCompleted,
                isAllDay: item.isAllDay
            )
        }
        if let toggledState {
            WidgetSnapshotStore.recordPendingToggle(
                taskID: uuid,
                isCompleted: toggledState,
                dayKey: Self.todayKey()
            )
        }
        WidgetSnapshotStore.save(snapshot)
        return .result()
    }

    private static func todayKey() -> String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }
}

struct StructShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ShowTodayScheduleIntent(),
            phrases: [
                "Show today's schedule in \(.applicationName)",
                "What's on my timeline in \(.applicationName)"
            ],
            shortTitle: "Today's Schedule",
            systemImageName: "calendar.day.timeline.left"
        )
        AppShortcut(
            intent: OpenNewTimelineTaskIntent(),
            phrases: [
                "Add a task in \(.applicationName)",
                "Schedule a block in \(.applicationName)"
            ],
            shortTitle: "New Timeline Task",
            systemImageName: "plus.circle.fill"
        )
        AppShortcut(
            intent: OpenNewInboxTaskIntent(),
            phrases: [
                "Add an inbox task in \(.applicationName)",
                "Capture a task in \(.applicationName)"
            ],
            shortTitle: "New Inbox Task",
            systemImageName: "tray.and.arrow.down.fill"
        )
        AppShortcut(
            intent: StartFocusQuickIntent(),
            phrases: [
                "Focus now with \(.applicationName)",
                "Start focus timer in \(.applicationName)"
            ],
            shortTitle: "Focus Now",
            systemImageName: "timer"
        )
    }
}
