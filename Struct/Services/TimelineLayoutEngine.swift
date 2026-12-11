import CoreGraphics
import Foundation

nonisolated struct TimelineRenderBlock: Identifiable, Equatable, Sendable {
    let id: UUID
    let taskID: UUID
    let title: String
    let notes: String
    let iconName: String
    let colorToken: String
    let startMinute: Int
    let durationMinutes: Int
    let isCompleted: Bool
    let isBookendAnchor: Bool
    let isExternal: Bool
    let energyImpact: EnergyImpact
    let subtaskCount: Int
    let completedSubtaskCount: Int
    let height: CGFloat
    let isOverlapping: Bool

    init(
        id: UUID,
        taskID: UUID,
        title: String,
        notes: String,
        iconName: String,
        colorToken: String,
        startMinute: Int,
        durationMinutes: Int,
        isCompleted: Bool,
        isBookendAnchor: Bool,
        isExternal: Bool,
        energyImpact: EnergyImpact,
        subtaskCount: Int,
        completedSubtaskCount: Int,
        height: CGFloat,
        isOverlapping: Bool = false
    ) {
        self.id = id
        self.taskID = taskID
        self.title = title
        self.notes = notes
        self.iconName = iconName
        self.colorToken = colorToken
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
        self.isCompleted = isCompleted
        self.isBookendAnchor = isBookendAnchor
        self.isExternal = isExternal
        self.energyImpact = energyImpact
        self.subtaskCount = subtaskCount
        self.completedSubtaskCount = completedSubtaskCount
        self.height = height
        self.isOverlapping = isOverlapping
    }

    var endMinute: Int {
        min(1440, startMinute + durationMinutes)
    }

    var energyPoints: Int {
        energyImpact.points(forDurationMinutes: durationMinutes)
    }
}

nonisolated struct FreeTimeGap: Identifiable, Equatable, Sendable {
    let id: String
    let startMinute: Int
    let durationMinutes: Int
    let height: CGFloat

    var endMinute: Int {
        startMinute + durationMinutes
    }
}

nonisolated struct OverlapItemPlacement: Identifiable, Equatable, Sendable {
    let block: TimelineRenderBlock
    let columnIndex: Int
    let columnCount: Int
    let topOffset: CGFloat
    let height: CGFloat

    var id: UUID { block.id }
}

nonisolated struct OverlapCluster: Identifiable, Equatable, Sendable {
    let id: String
    let startMinute: Int
    let endMinute: Int
    let height: CGFloat
    let placements: [OverlapItemPlacement]
}

nonisolated enum TimelineSlot: Identifiable, Equatable, Sendable {
    case task(TimelineRenderBlock)
    case overlapCluster(OverlapCluster)
    case gap(FreeTimeGap)

    var id: String {
        switch self {
        case .task(let block): "task-\(block.id.uuidString)"
        case .overlapCluster(let cluster): "cluster-\(cluster.id)"
        case .gap(let gap): "gap-\(gap.id)"
        }
    }

    var height: CGFloat {
        switch self {
        case .task(let block): block.height
        case .overlapCluster(let cluster): cluster.height
        case .gap(let gap): gap.height
        }
    }

    var startMinute: Int {
        switch self {
        case .task(let block): block.startMinute
        case .overlapCluster(let cluster): cluster.startMinute
        case .gap(let gap): gap.startMinute
        }
    }

    var endMinute: Int {
        switch self {
        case .task(let block): block.endMinute
        case .overlapCluster(let cluster): cluster.endMinute
        case .gap(let gap): gap.endMinute
        }
    }
}

nonisolated struct EnergySummary: Equatable, Sendable {
    let drainedPoints: Int
    let rechargedPoints: Int
    let dailyLimit: Int

    var netUsedPoints: Int {
        max(0, drainedPoints - rechargedPoints)
    }

    var progressFraction: Double {
        guard dailyLimit > 0 else { return 0 }
        return min(1.5, Double(netUsedPoints) / Double(dailyLimit))
    }

    var isOverloaded: Bool {
        netUsedPoints > dailyLimit
    }
}

nonisolated enum DayRelation: Equatable, Sendable {
    case past
    case today
    case future
}

nonisolated enum TimelineLayoutEngine {
    static let minimumGapMinutes = 15
    static let slotSpacing: CGFloat = 10

    nonisolated static func cardHeight(durationMinutes: Int, visibleSubtasksCount: Int) -> CGFloat {
        let base = max(66, min(220, 48 + CGFloat(durationMinutes) * 0.85))
        let subtaskBonus = CGFloat(min(4, visibleSubtasksCount)) * 24
        return base + subtaskBonus
    }

    nonisolated static func gapHeight(durationMinutes: Int) -> CGFloat {
        max(46, min(116, 32 + CGFloat(durationMinutes) * 0.35))
    }

    nonisolated static func buildSlots(
        blocks: [TimelineRenderBlock],
        includeGaps: Bool = true
    ) -> [TimelineSlot] {
        let sorted = blocks.sorted {
            if $0.startMinute == $1.startMinute {
                return $0.durationMinutes < $1.durationMinutes
            }
            return $0.startMinute < $1.startMinute
        }

        // Partition into contiguous overlapping groups
        var groups: [[TimelineRenderBlock]] = []
        var currentGroup: [TimelineRenderBlock] = []
        var groupMaxEnd = 0

        for block in sorted {
            if currentGroup.isEmpty {
                currentGroup = [block]
                groupMaxEnd = block.endMinute
            } else if block.startMinute < groupMaxEnd {
                currentGroup.append(block)
                groupMaxEnd = max(groupMaxEnd, block.endMinute)
            } else {
                groups.append(currentGroup)
                currentGroup = [block]
                groupMaxEnd = block.endMinute
            }
        }
        if !currentGroup.isEmpty {
            groups.append(currentGroup)
        }

        var result: [TimelineSlot] = []
        var cursorMinute: Int?

        for group in groups {
            let groupStart = group.map(\.startMinute).min() ?? 0
            let groupEnd = group.map(\.endMinute).max() ?? groupStart

            if includeGaps, let previousEnd = cursorMinute {
                let gapDuration = groupStart - previousEnd
                if gapDuration >= minimumGapMinutes {
                    let gap = FreeTimeGap(
                        id: "\(previousEnd)-\(groupStart)",
                        startMinute: previousEnd,
                        durationMinutes: gapDuration,
                        height: gapHeight(durationMinutes: gapDuration)
                    )
                    result.append(.gap(gap))
                }
            }

            if group.count == 1, let single = group.first {
                result.append(.task(single))
            } else {
                result.append(.overlapCluster(makeOverlapCluster(from: group)))
            }

            cursorMinute = max(cursorMinute ?? groupEnd, groupEnd)
        }
        return result
    }

    private nonisolated static func makeOverlapCluster(from group: [TimelineRenderBlock]) -> OverlapCluster {
        let clusterStart = group.map(\.startMinute).min() ?? 0
        let clusterEnd = group.map(\.endMinute).max() ?? (clusterStart + 15)
        let clusterSpan = max(1, clusterEnd - clusterStart)

        let shortestDuration = max(15, group.map(\.durationMinutes).min() ?? 15)
        let pxPerMinute = max(1.55, min(2.4, 74.0 / CGFloat(shortestDuration)))
        let clusterHeight = max(124, min(340, CGFloat(clusterSpan) * pxPerMinute))

        var columnEndMinutes: [Int] = []
        var assignedColumns: [Int] = []

        for block in group {
            if let freeColumn = columnEndMinutes.firstIndex(where: { $0 <= block.startMinute }) {
                columnEndMinutes[freeColumn] = block.endMinute
                assignedColumns.append(freeColumn)
            } else if columnEndMinutes.count < 3 {
                columnEndMinutes.append(block.endMinute)
                assignedColumns.append(columnEndMinutes.count - 1)
            } else {
                // If >3 simultaneous tasks occur, assign to the earliest-finishing column
                let earliestCol = columnEndMinutes.enumerated().min(by: { $0.element < $1.element })?.offset ?? 0
                columnEndMinutes[earliestCol] = max(columnEndMinutes[earliestCol], block.endMinute)
                assignedColumns.append(earliestCol)
            }
        }

        let totalColumns = max(2, columnEndMinutes.count)
        let placements: [OverlapItemPlacement] = zip(group, assignedColumns).map { block, col in
            let rawTop = (CGFloat(block.startMinute - clusterStart) / CGFloat(clusterSpan)) * clusterHeight
            let rawHeight = (CGFloat(max(1, block.durationMinutes)) / CGFloat(clusterSpan)) * clusterHeight
            let clampedHeight = min(clusterHeight, max(70, rawHeight))
            let clampedTop = min(rawTop, max(0, clusterHeight - clampedHeight))

            return OverlapItemPlacement(
                block: block,
                columnIndex: col,
                columnCount: totalColumns,
                topOffset: clampedTop,
                height: clampedHeight
            )
        }

        let clusterID = group.map(\.id.uuidString).joined(separator: "_")
        return OverlapCluster(
            id: clusterID,
            startMinute: clusterStart,
            endMinute: clusterEnd,
            height: clusterHeight,
            placements: placements
        )
    }

    nonisolated static func snappedMinuteOfDay(
        forLocalY localY: CGFloat,
        in slots: [TimelineSlot],
        stepMinutes: Int = 15
    ) -> Int {
        guard !slots.isEmpty else {
            let fallback = Int((max(0, localY) / 400.0) * 720.0) + 480
            return snap(minute: fallback, step: stepMinutes)
        }

        var yCursor: CGFloat = 0
        for slot in slots {
            let nextY = yCursor + slot.height
            if localY <= nextY {
                let progress = max(0, min(1, (localY - yCursor) / max(1, slot.height)))
                let span = max(1, slot.endMinute - slot.startMinute)
                let rawMinute = slot.startMinute + Int(round(Double(span) * progress))
                return snap(minute: rawMinute, step: stepMinutes)
            }
            yCursor = nextY + slotSpacing
        }

        let lastEnd = slots.last?.endMinute ?? 1080
        let extraMinutes = Int(max(0, localY - yCursor) * 1.2)
        return snap(minute: min(1425, lastEnd + extraMinutes), step: stepMinutes)
    }

    nonisolated static func yOffset(forMinute minute: Int, in slots: [TimelineSlot]) -> CGFloat? {
        yOffset(forExactMinute: Double(minute), in: slots)
    }

    nonisolated static func yOffset(forExactMinute minute: Double, in slots: [TimelineSlot]) -> CGFloat? {
        guard !slots.isEmpty else { return nil }
        var yCursor: CGFloat = 0
        for slot in slots {
            let start = Double(slot.startMinute)
            let end = Double(slot.endMinute)
            if minute <= start {
                return yCursor
            }
            if minute <= end {
                let span = max(1.0, end - start)
                let fraction = CGFloat((minute - start) / span)
                return yCursor + slot.height * fraction
            }
            yCursor += slot.height + slotSpacing
        }
        return yCursor
    }

    nonisolated static func dayRelation(
        for date: Date,
        relativeTo referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> DayRelation {
        let targetDay = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: referenceDate)
        if targetDay < today {
            return .past
        } else if targetDay > today {
            return .future
        }
        return .today
    }

    nonisolated static func progressFraction(
        startMinute: Int,
        durationMinutes: Int,
        isCompleted: Bool,
        dayRelation: DayRelation,
        secondOfDay: Int
    ) -> Double {
        if isCompleted {
            return 1.0
        }
        switch dayRelation {
        case .past:
            return 1.0
        case .future:
            return 0.0
        case .today:
            let startSecond = Double(max(0, startMinute)) * 60.0
            let clampedDuration = max(1, durationMinutes)
            let endMinute = min(1440, startMinute + clampedDuration)
            let endSecond = max(startSecond + 60.0, Double(endMinute) * 60.0)
            let nowSecond = Double(secondOfDay)
            if nowSecond <= startSecond {
                return 0.0
            }
            if nowSecond >= endSecond {
                return 1.0
            }
            return max(0.0, min(1.0, (nowSecond - startSecond) / (endSecond - startSecond)))
        }
    }

    nonisolated static func snap(minute: Int, step: Int = 15) -> Int {
        let clamped = max(0, min(1425, minute))
        let remainder = clamped % step
        let rounded = remainder >= step / 2 ? clamped + (step - remainder) : clamped - remainder
        return max(0, min(1425, rounded))
    }

    nonisolated static func computeEnergySummary(
        forTimedBlocks blocks: [TimelineRenderBlock],
        dailyLimit: Int
    ) -> EnergySummary {
        var drained = 0
        var recharged = 0
        for block in blocks {
            let pts = block.energyPoints
            if pts > 0 {
                drained += pts
            } else if pts < 0 {
                recharged += abs(pts)
            }
        }
        return EnergySummary(drainedPoints: drained, rechargedPoints: recharged, dailyLimit: max(10, dailyLimit))
    }

    nonisolated static func markOverlaps(in blocks: [TimelineRenderBlock]) -> [TimelineRenderBlock] {
        blocks.map { block in
            let overlaps = blocks.contains { other in
                other.id != block.id &&
                other.startMinute < block.endMinute &&
                block.startMinute < other.endMinute
            }
            guard overlaps != block.isOverlapping else { return block }
            return TimelineRenderBlock(
                id: block.id,
                taskID: block.taskID,
                title: block.title,
                notes: block.notes,
                iconName: block.iconName,
                colorToken: block.colorToken,
                startMinute: block.startMinute,
                durationMinutes: block.durationMinutes,
                isCompleted: block.isCompleted,
                isBookendAnchor: block.isBookendAnchor,
                isExternal: block.isExternal,
                energyImpact: block.energyImpact,
                subtaskCount: block.subtaskCount,
                completedSubtaskCount: block.completedSubtaskCount,
                height: block.height,
                isOverlapping: overlaps
            )
        }
    }

    @MainActor
    static func dayBlocks(
        from tasks: [PlannerTask],
        on date: Date,
        calendar: Calendar = .current
    ) -> [TimelineRenderBlock] {
        let dayKey = DayKeyFormatter.string(from: date, calendar: calendar)
        let rawBlocks: [TimelineRenderBlock] = tasks.compactMap { task in
            guard !task.isAllDay,
                  let startMinute = task.startMinuteOfDay,
                  task.occurs(on: date, calendar: calendar) else {
                return nil
            }
            let subs = task.sortedSubtasks
            let completedSubs = subs.filter(\.isCompleted).count
            return TimelineRenderBlock(
                id: task.id,
                taskID: task.id,
                title: task.title,
                notes: task.notes,
                iconName: task.iconName,
                colorToken: task.colorToken,
                startMinute: startMinute,
                durationMinutes: task.durationMinutes,
                isCompleted: task.isCompleted(on: dayKey),
                isBookendAnchor: task.isBookendAnchor,
                isExternal: task.isExternal,
                energyImpact: task.energyImpact,
                subtaskCount: subs.count,
                completedSubtaskCount: completedSubs,
                height: cardHeight(durationMinutes: task.durationMinutes, visibleSubtasksCount: subs.count)
            )
        }
        return markOverlaps(in: rawBlocks)
    }

    @MainActor
    static func pastIncompleteTasks(
        from tasks: [PlannerTask],
        before referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [PlannerTask] {
        let todayStart = calendar.startOfDay(for: referenceDate)
        return tasks.filter { task in
            guard !task.isHiddenLocally,
                  !task.isBookendAnchor,
                  !task.isExternal,
                  task.recurrence == .none,
                  !task.isCompleted,
                  let key = task.dayKey,
                  let date = DayKeyFormatter.date(from: key, calendar: calendar) else {
                return false
            }
            return calendar.startOfDay(for: date) < todayStart
        }
        .sorted { ($0.dayKey ?? "") > ($1.dayKey ?? "") }
    }
}
