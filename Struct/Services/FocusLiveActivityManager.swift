import ActivityKit
import Foundation

@MainActor
final class FocusLiveActivityManager {
    static let shared = FocusLiveActivityManager()

    private var currentActivity: Activity<FocusActivityAttributes>?

    private init() {}

    func start(task: PlannerTask, durationSeconds: Int, isBreakPhase: Bool = false) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        endAll()

        let now = Date()
        let end = now.addingTimeInterval(TimeInterval(max(1, durationSeconds)))
        let attributes = FocusActivityAttributes(
            taskID: task.id.uuidString,
            taskTitle: task.title,
            iconName: task.iconName,
            colorToken: task.colorToken
        )
        let state = FocusActivityAttributes.ContentState(
            timerInterval: now...end,
            isPaused: false,
            isBreakPhase: isBreakPhase,
            pausedRemainingSeconds: durationSeconds
        )

        do {
            currentActivity = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: end),
                pushType: nil
            )
        } catch {
            // Gracefully ignore on unsupported targets or missing capability.
        }
    }

    func update(remainingSeconds: Int, isPaused: Bool, isBreakPhase: Bool) {
        guard let activity = currentActivity else { return }
        let now = Date()
        let end = now.addingTimeInterval(TimeInterval(max(1, remainingSeconds)))
        let state = FocusActivityAttributes.ContentState(
            timerInterval: now...end,
            isPaused: isPaused,
            isBreakPhase: isBreakPhase,
            pausedRemainingSeconds: remainingSeconds
        )
        Task {
            await activity.update(.init(state: state, staleDate: isPaused ? nil : end))
        }
    }

    func endAll() {
        Task {
            for activity in Activity<FocusActivityAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
        currentActivity = nil
    }
}
