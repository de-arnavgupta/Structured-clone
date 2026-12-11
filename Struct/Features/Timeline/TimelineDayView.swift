import SwiftData
import SwiftUI

struct TimelineDayView: View {
    let date: Date
    let allTasks: [PlannerTask]
    let dragCoordinator: SpatialDragCoordinator
    let onTapTask: (PlannerTask) -> Void
    let onFocusTask: (PlannerTask) -> Void
    let onTapGap: (FreeTimeGap) -> Void
    let onDropComplete: ((ActiveDragPayload, DragDropTarget)) -> Void
    let onPullToWeek: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrollPosition = ScrollPosition(edge: .top)
    @State private var hasTriggeredPullToWeek = false
    @State private var didAutoScrollToNow = false
    @State private var currentScrollY: CGFloat = 0

    private var preferences: AppPreferences { .shared }
    private var calendar: Calendar { .current }

    var body: some View {
        let dayKey = DayKeyFormatter.string(from: date, calendar: calendar)
        let isToday = calendar.isDateInToday(date)
        let allDayTasks = allTasks
            .filter { $0.isAllDay && $0.occurs(on: date, calendar: calendar) }
            .sorted { $0.allDayOrder < $1.allDayOrder }
        let blocks = TimelineLayoutEngine.dayBlocks(from: allTasks, on: date, calendar: calendar)
        let slots = TimelineLayoutEngine.buildSlots(
            blocks: blocks,
            includeGaps: preferences.densityMode != .minimal
        )
        let accent = TaskColorStyle(token: preferences.defaultColorToken).badgeColor

        VStack(spacing: 0) {
            AllDayStripView(
                date: date,
                allDayTasks: allDayTasks,
                dragCoordinator: dragCoordinator,
                onTapTask: onTapTask,
                onToggleComplete: { task in
                    StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                        task.toggleCompleted(on: dayKey)
                        try? modelContext.save()
                    }
                    if task.isCompleted(on: dayKey) {
                        AudioHapticEngine.shared.playCompletionFeedback()
                    } else {
                        AudioHapticEngine.shared.playSelectionTick()
                    }
                },
                onDropComplete: onDropComplete
            )

            TimelineView(.periodic(from: .now, by: 15)) { context in
                let relation = TimelineLayoutEngine.dayRelation(for: date, relativeTo: context.date, calendar: calendar)
                let nowSecond = DayKeyFormatter.secondOfDay(from: context.date, calendar: calendar)
                let nowMinute = DayKeyFormatter.minuteOfDay(from: context.date, calendar: calendar)
                let exactNowMinute = Double(nowSecond) / 60.0
                let liveY = isToday ? TimelineLayoutEngine.yOffset(forExactMinute: exactNowMinute, in: slots) : nil
                let targetNowY: CGFloat? = liveY.map { max(0, $0 + dragCoordinator.timelineContentTopPadding - 150) }

                ScrollView {
                    ZStack(alignment: .topLeading) {
                        if slots.isEmpty {
                            emptyDayCard(accent: accent)
                                .padding(.top, 24)
                                .padding(.horizontal, 20)
                        } else {
                            LazyVStack(spacing: TimelineLayoutEngine.slotSpacing) {
                                ForEach(slots) { slot in
                                    switch slot {
                                    case .task(let block):
                                        makeTaskCardView(
                                            block: block,
                                            dayKey: dayKey,
                                            isToday: isToday,
                                            relation: relation,
                                            nowMinute: nowMinute,
                                            nowSecond: nowSecond
                                        )

                                    case .overlapCluster(let cluster):
                                        overlapClusterRow(
                                            cluster: cluster,
                                            dayKey: dayKey,
                                            isToday: isToday,
                                            relation: relation,
                                            nowMinute: nowMinute,
                                            nowSecond: nowSecond
                                        )

                                    case .gap(let gap):
                                        FreeTimeGapRow(
                                            gap: gap,
                                            density: preferences.densityMode,
                                            accentColor: accent,
                                            onTapGap: { onTapGap(gap) }
                                        )
                                    }
                                }
                            }
                            .padding(.top, dragCoordinator.timelineContentTopPadding)
                            .padding(.bottom, 120)
                        }

                        // Live Current-Time Line (Today only)
                        if let liveY {
                            currentTimeIndicator(yOffset: liveY + dragCoordinator.timelineContentTopPadding)
                                .zIndex(2)
                        }

                        // Live Drag Drop Insertion Line
                        if case .timeline(let snappedMinute) = dragCoordinator.currentTarget,
                           let previewY = TimelineLayoutEngine.yOffset(forMinute: snappedMinute, in: slots) {
                            dropPreviewIndicator(
                                yOffset: previewY + dragCoordinator.timelineContentTopPadding,
                                minute: snappedMinute,
                                accent: accent
                            )
                        }
                    }
                }
                .scrollPosition($scrollPosition)
                .onScrollGeometryChange(for: CGFloat.self) { geo in
                    geo.contentOffset.y
                } action: { _, newOffset in
                    currentScrollY = newOffset
                    dragCoordinator.timelineScrollOffsetY = newOffset
                    if newOffset < -72 && !hasTriggeredPullToWeek && !dragCoordinator.isDragging {
                        hasTriggeredPullToWeek = true
                        AudioHapticEngine.shared.playSelectionTick()
                        onPullToWeek()
                    } else if newOffset > -20 {
                        hasTriggeredPullToWeek = false
                    }
                }
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .named("plannerRoot"))
                } action: { newFrame in
                    dragCoordinator.timelineViewportFrame = newFrame
                }
                .onChange(of: slots) { _, newSlots in
                    dragCoordinator.currentSlots = newSlots
                }
                .onChange(of: dayKey) { _, _ in
                    didAutoScrollToNow = false
                }
                .onAppear {
                    dragCoordinator.currentSlots = slots
                    if isToday, !didAutoScrollToNow, let targetNowY {
                        didAutoScrollToNow = true
                        scrollPosition.scrollTo(y: targetNowY)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if isToday, let targetNowY, abs(currentScrollY - targetNowY) > 220 {
                        Button {
                            AudioHapticEngine.shared.playSelectionTick()
                            StructMotion.run(StructMotion.gentle, reduceMotion: reduceMotion) {
                                scrollPosition.scrollTo(y: targetNowY)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: currentScrollY > targetNowY ? "arrow.up" : "arrow.down")
                                    .font(.system(size: 11, weight: .bold))
                                Text("Now")
                                    .structText(.caption, weight: .bold)
                            }
                            .foregroundStyle(StructTheme.liveIndicator)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .adaptiveGlass(in: Capsule(), interactive: true)
                            .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
                        }
                        .buttonStyle(.plain)
                        .padding(.leading, 18)
                        .padding(.bottom, 92)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                        .accessibilityLabel("Jump to current time")
                    }
                }
                .task(id: dragCoordinator.autoScrollVelocity) {
                    let velocity = dragCoordinator.autoScrollVelocity
                    guard velocity != 0 else { return }
                    while !Task.isCancelled {
                        let nextY = max(0, dragCoordinator.timelineScrollOffsetY + velocity)
                        scrollPosition.scrollTo(y: nextY)
                        try? await Task.sleep(for: .milliseconds(32))
                    }
                }
            }
        }
    }

    private func currentTimeIndicator(yOffset: CGFloat) -> some View {
        let leadingX: CGFloat = preferences.densityMode == .minimal ? 29 : 87
        return HStack(spacing: 0) {
            Spacer().frame(width: leadingX)
            Circle()
                .fill(StructTheme.liveIndicator)
                .frame(width: 10, height: 10)
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [StructTheme.liveIndicator, StructTheme.liveIndicator.opacity(0.1)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 1.8)
        }
        .padding(.trailing, 18)
        .offset(y: max(4, yOffset - 5))
        .allowsHitTesting(false)
    }

    private func dropPreviewIndicator(yOffset: CGFloat, minute: Int, accent: Color) -> some View {
        let leadingX: CGFloat = preferences.densityMode == .minimal ? 18 : 66
        return HStack(spacing: 8) {
            Spacer().frame(width: leadingX)
            Text(DayKeyFormatter.formatTime(minuteOfDay: minute))
                .structText(.caption2, weight: .bold, monospacedDigits: true)
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(accent, in: .capsule)

            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(accent.opacity(0.4))
                .frame(height: 3)
        }
        .padding(.trailing, 18)
        .offset(y: max(6, yOffset - 10))
        .allowsHitTesting(false)
        .animation(StructMotion.snappy, value: yOffset)
    }

    private func emptyDayCard(accent: Color) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "sun.haze.fill")
                .font(.system(size: 36))
                .foregroundStyle(accent)
            Text("A clean, calm day")
                .structText(.headline, weight: .bold)
                .foregroundStyle(StructTheme.inkPrimary)
            Text("Tap or drag the + button below directly into this space to add your first block.")
                .structText(.subheadline)
                .foregroundStyle(StructTheme.inkSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 24, style: .continuous))
    }

    private func makeTaskCardView(
        block: TimelineRenderBlock,
        dayKey: String,
        isToday: Bool,
        relation: DayRelation,
        nowMinute: Int,
        nowSecond: Int,
        isCompactClusterItem: Bool = false,
        overrideHeight: CGFloat? = nil
    ) -> some View {
        let modelTask = allTasks.first { $0.id == block.taskID }
        let isActiveNow = isToday && nowMinute >= block.startMinute && nowMinute < block.endMinute
        let progress = TimelineLayoutEngine.progressFraction(
            startMinute: block.startMinute,
            durationMinutes: block.durationMinutes,
            isCompleted: block.isCompleted,
            dayRelation: relation,
            secondOfDay: nowSecond
        )
        let isDragged = isTaskCurrentlyDragged(block.taskID)

        return TimelineTaskCardView(
            block: block,
            task: modelTask,
            dayKey: dayKey,
            density: preferences.densityMode,
            isActiveNow: isActiveNow,
            progress: progress,
            isBeingDragged: isDragged,
            isCompactClusterItem: isCompactClusterItem,
            overrideHeight: overrideHeight,
            onTapCard: {
                if let modelTask { onTapTask(modelTask) }
            },
            onToggleComplete: {
                guard let modelTask else { return }
                StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                    modelTask.toggleCompleted(on: dayKey)
                    try? modelContext.save()
                }
                if modelTask.isCompleted(on: dayKey) {
                    AudioHapticEngine.shared.playCompletionFeedback()
                } else {
                    AudioHapticEngine.shared.playSelectionTick()
                }
            },
            onToggleSubtask: { sub in
                StructMotion.run(StructMotion.crispTap, reduceMotion: reduceMotion) {
                    sub.isCompleted.toggle()
                    try? modelContext.save()
                }
            },
            onStartFocus: {
                if let modelTask { onFocusTask(modelTask) }
            },
            onDragChanged: { location in
                guard let modelTask else { return }
                if !dragCoordinator.isDragging {
                    dragCoordinator.beginTaskDrag(task: modelTask, at: location)
                } else {
                    dragCoordinator.updateDrag(
                        to: location,
                        onSwitchDay: { _ in },
                        onOpenInbox: {}
                    )
                }
            },
            onDragEnded: {
                if let res = dragCoordinator.endDrag() {
                    onDropComplete(res)
                } else {
                    dragCoordinator.cancelDrag()
                }
            }
        )
    }

    private func overlapClusterRow(
        cluster: OverlapCluster,
        dayKey: String,
        isToday: Bool,
        relation: DayRelation,
        nowMinute: Int,
        nowSecond: Int
    ) -> some View {
        let clusterActive = isToday && nowMinute >= cluster.startMinute && nowMinute < cluster.endMinute

        return HStack(alignment: .top, spacing: 0) {
            if preferences.densityMode != .minimal {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(DayKeyFormatter.formatTime(minuteOfDay: cluster.startMinute))
                        .structText(.caption, weight: clusterActive ? .bold : .medium, monospacedDigits: true)
                        .foregroundStyle(clusterActive ? StructTheme.liveIndicator : StructTheme.inkSecondary)

                    Text(DayKeyFormatter.formatDuration(minutes: max(1, cluster.endMinute - cluster.startMinute)))
                        .structText(.caption2, weight: .regular, monospacedDigits: true)
                        .foregroundStyle(StructTheme.inkTertiary)

                    HStack(spacing: 2) {
                        Image(systemName: "square.split.2x1.fill")
                            .font(.system(size: 8, weight: .bold))
                        Text("\(cluster.placements.count)")
                    }
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(StructTheme.liveIndicator)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(StructTheme.liveIndicator.opacity(0.14), in: .capsule)
                    .padding(.top, 2)
                }
                .frame(width: 52, alignment: .trailing)
                .padding(.top, 12)
                .padding(.trailing, 8)
            }

            GeometryReader { geo in
                let colCount = max(2, cluster.placements.first?.columnCount ?? 2)
                let colSpacing: CGFloat = 8
                let usableWidth = max(120, geo.size.width)
                let colWidth = (usableWidth - colSpacing * CGFloat(colCount - 1)) / CGFloat(colCount)

                ZStack(alignment: .topLeading) {
                    // Subtle branching spine rail on left edge of cluster
                    Rectangle()
                        .fill(StructTheme.spineLine)
                        .frame(width: 2, height: cluster.height)
                        .offset(x: 15)

                    ForEach(cluster.placements) { placement in
                        let xOffset = CGFloat(placement.columnIndex) * (colWidth + colSpacing)
                        makeTaskCardView(
                            block: placement.block,
                            dayKey: dayKey,
                            isToday: isToday,
                            relation: relation,
                            nowMinute: nowMinute,
                            nowSecond: nowSecond,
                            isCompactClusterItem: true,
                            overrideHeight: placement.height
                        )
                        .frame(width: colWidth, height: placement.height, alignment: .topLeading)
                        .offset(x: xOffset, y: placement.topOffset)
                    }
                }
            }
            .frame(height: cluster.height)
        }
        .padding(.trailing, 16)
        .padding(.leading, preferences.densityMode == .minimal ? 10 : 8)
    }

    private func isTaskCurrentlyDragged(_ id: UUID) -> Bool {
        if case .movingTask(let draggedID, _, _, _, _, _, _) = dragCoordinator.payload {
            return draggedID == id
        }
        return false
    }
}
