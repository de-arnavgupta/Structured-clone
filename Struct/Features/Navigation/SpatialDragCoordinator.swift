import CoreGraphics
import Foundation
import Observation

enum ActiveDragPayload: Equatable {
    case creatingFromFAB
    case movingTask(id: UUID, title: String, iconName: String, colorToken: String, durationMinutes: Int, wasAllDay: Bool, wasInbox: Bool)

    var displayTitle: String {
        switch self {
        case .creatingFromFAB: "New Task"
        case .movingTask(_, let title, _, _, _, _, _): title
        }
    }

    var iconName: String {
        switch self {
        case .creatingFromFAB: "plus"
        case .movingTask(_, _, let iconName, _, _, _, _): iconName
        }
    }

    var colorToken: String {
        switch self {
        case .creatingFromFAB: AppPreferences.shared.defaultColorToken
        case .movingTask(_, _, _, let colorToken, _, _, _): colorToken
        }
    }
}

enum DragDropTarget: Equatable {
    case none
    case timeline(minuteOfDay: Int)
    case allDay
    case inbox
    case trash
    case dayChip(dayKey: String)
}

@MainActor
@Observable
final class SpatialDragCoordinator {
    var payload: ActiveDragPayload?
    var dragLocation: CGPoint = .zero
    var currentTarget: DragDropTarget = .none
    var isHoveringTrash = false
    var hoveredDayKey: String?

    // Frames reported in the shared "plannerRoot" coordinate space
    var timelineViewportFrame: CGRect = .zero
    var allDayZoneFrame: CGRect = .zero
    var inboxTabFrame: CGRect = .zero
    var fabTrashFrame: CGRect = .zero
    var dayChipFrames: [String: CGRect] = [:]

    // Scroll geometry & current day slots updated by TimelineDayView
    var timelineScrollOffsetY: CGFloat = 0
    var timelineContentTopPadding: CGFloat = 12
    var currentSlots: [TimelineSlot] = []
    var autoScrollVelocity: CGFloat = 0

    private var lastSnappedMinute: Int?
    private var dayHoverTask: Task<Void, Never>?
    private var inboxHoverTask: Task<Void, Never>?

    var isDragging: Bool { payload != nil }

    var isDraggingExistingTask: Bool {
        if case .movingTask = payload { return true }
        return false
    }

    var isDraggingFAB: Bool {
        if case .creatingFromFAB = payload { return true }
        return false
    }

    func beginFABDrag(at location: CGPoint) {
        payload = .creatingFromFAB
        dragLocation = location
        lastSnappedMinute = nil
        AudioHapticEngine.shared.playPickupFeedback()
        evaluateTarget(onSwitchDay: { _ in }, onOpenInbox: {})
    }

    func beginTaskDrag(task: PlannerTask, at location: CGPoint) {
        payload = .movingTask(
            id: task.id,
            title: task.title,
            iconName: task.iconName,
            colorToken: task.colorToken,
            durationMinutes: task.durationMinutes,
            wasAllDay: task.isAllDay,
            wasInbox: task.isInbox
        )
        dragLocation = location
        lastSnappedMinute = nil
        AudioHapticEngine.shared.playPickupFeedback()
        evaluateTarget(onSwitchDay: { _ in }, onOpenInbox: {})
    }

    func updateDrag(
        to location: CGPoint,
        onSwitchDay: @escaping (String) -> Void,
        onOpenInbox: @escaping () -> Void
    ) {
        dragLocation = location
        evaluateTarget(onSwitchDay: onSwitchDay, onOpenInbox: onOpenInbox)
    }

    func endDrag() -> (ActiveDragPayload, DragDropTarget)? {
        defer { cancelHoverTimersAndReset() }
        guard let payload else { return nil }
        return (payload, currentTarget)
    }

    func cancelDrag() {
        cancelHoverTimersAndReset()
    }

    private func evaluateTarget(
        onSwitchDay: @escaping (String) -> Void,
        onOpenInbox: @escaping () -> Void
    ) {
        let expandedTrash = fabTrashFrame.insetBy(dx: -16, dy: -16)
        if isDraggingExistingTask && expandedTrash.contains(dragLocation) {
            if !isHoveringTrash {
                isHoveringTrash = true
                AudioHapticEngine.shared.playTrashHoverWarning()
            }
            currentTarget = .trash
            autoScrollVelocity = 0
            clearDayHover()
            clearInboxHover()
            return
        } else {
            isHoveringTrash = false
        }

        if let (dayKey, _) = dayChipFrames.first(where: { $0.value.insetBy(dx: -4, dy: -6).contains(dragLocation) }) {
            currentTarget = .dayChip(dayKey: dayKey)
            autoScrollVelocity = 0
            clearInboxHover()
            if hoveredDayKey != dayKey {
                hoveredDayKey = dayKey
                dayHoverTask?.cancel()
                dayHoverTask = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(550))
                    guard !Task.isCancelled else { return }
                    AudioHapticEngine.shared.playSelectionTick()
                    onSwitchDay(dayKey)
                }
            }
            return
        } else {
            clearDayHover()
        }

        if inboxTabFrame.insetBy(dx: -10, dy: -10).contains(dragLocation) {
            if currentTarget != .inbox {
                AudioHapticEngine.shared.playSelectionTick()
            }
            currentTarget = .inbox
            autoScrollVelocity = 0
            if inboxHoverTask == nil && isDraggingExistingTask {
                inboxHoverTask = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(650))
                    guard !Task.isCancelled else { return }
                    onOpenInbox()
                }
            }
            return
        } else {
            clearInboxHover()
        }

        if allDayZoneFrame.insetBy(dx: 0, dy: -6).contains(dragLocation) {
            if currentTarget != .allDay {
                AudioHapticEngine.shared.playSelectionTick()
            }
            currentTarget = .allDay
            autoScrollVelocity = 0
            return
        }

        if timelineViewportFrame.contains(dragLocation) {
            let localY = (dragLocation.y - timelineViewportFrame.minY) + timelineScrollOffsetY - timelineContentTopPadding
            let snapped = TimelineLayoutEngine.snappedMinuteOfDay(forLocalY: localY, in: currentSlots, stepMinutes: 15)
            if lastSnappedMinute != snapped {
                lastSnappedMinute = snapped
                AudioHapticEngine.shared.playSelectionTick()
            }
            currentTarget = .timeline(minuteOfDay: snapped)

            // Edge auto-scroll velocity
            let edgeMargin: CGFloat = 56
            if dragLocation.y < timelineViewportFrame.minY + edgeMargin {
                autoScrollVelocity = -8
            } else if dragLocation.y > timelineViewportFrame.maxY - edgeMargin {
                autoScrollVelocity = 8
            } else {
                autoScrollVelocity = 0
            }
            return
        }

        currentTarget = .none
        autoScrollVelocity = 0
    }

    private func clearDayHover() {
        hoveredDayKey = nil
        dayHoverTask?.cancel()
        dayHoverTask = nil
    }

    private func clearInboxHover() {
        inboxHoverTask?.cancel()
        inboxHoverTask = nil
    }

    private func cancelHoverTimersAndReset() {
        clearDayHover()
        clearInboxHover()
        payload = nil
        dragLocation = .zero
        currentTarget = .none
        isHoveringTrash = false
        lastSnappedMinute = nil
        autoScrollVelocity = 0
    }
}
