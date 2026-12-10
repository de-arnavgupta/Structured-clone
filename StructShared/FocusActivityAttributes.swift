import ActivityKit
import Foundation

nonisolated struct FocusActivityAttributes: ActivityAttributes, Sendable {
    nonisolated struct ContentState: Codable, Hashable, Sendable {
        var timerInterval: ClosedRange<Date>
        var isPaused: Bool
        var isBreakPhase: Bool
        var pausedRemainingSeconds: Int
    }

    var taskID: String
    var taskTitle: String
    var iconName: String
    var colorToken: String
}
