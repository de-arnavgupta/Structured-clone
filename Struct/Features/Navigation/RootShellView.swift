import CoreSpotlight
import SwiftData
import SwiftUI
import TipKit

enum RootTab: String, CaseIterable, Identifiable {
    case inbox
    case timeline
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inbox: "Inbox"
        case .timeline: "Timeline"
        case .settings: "Settings"
        }
    }

    var iconName: String {
        switch self {
        case .inbox: "tray.fill"
        case .timeline: "calendar.day.timeline.left"
        case .settings: "gearshape.fill"
        }
    }
}

struct TaskEditorPresentation: Identifiable, Equatable {
    let id = UUID()
    var taskID: UUID?
    var prefilledDayKey: String?
    var prefilledStartMinute: Int?
    var prefilledDuration: Int = 15
    var prefilledAllDay: Bool = false
    var prefilledInbox: Bool = false
}

struct RootShellView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase

    @Query(sort: \PlannerTask.createdAt) private var allTasks: [PlannerTask]

    @State private var selectedTab: RootTab = .timeline
    @State private var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var perspective: TimelinePerspective = .daily
    @State private var dragCoordinator = SpatialDragCoordinator()
    @State private var editorPresentation: TaskEditorPresentation?
    @State private var focusedTaskID: UUID?
    @State private var showReplanSheet = false
    @State private var showEnergySheet = false
    @State private var copiedDayTasksSourceKey: String?
    @State private var pendingRecurringDeleteTask: PlannerTask?
    @State private var showPerspectiveSheet = false
    @State private var isPressingFAB = false

    private var preferences: AppPreferences { .shared }
    private var plusFABTip: DragPlusFABTip { DragPlusFABTip() }

    private var taskSyncSignature: Int {
        var hasher = Hasher()
        hasher.combine(allTasks.count)
        for task in allTasks {
            hasher.combine(task.id)
            hasher.combine(task.title)
            hasher.combine(task.dayKey)
            hasher.combine(task.startMinuteOfDay)
            hasher.combine(task.durationMinutes)
            hasher.combine(task.isCompleted)
            hasher.combine(task.completedDayKeys)
            hasher.combine(task.isAllDay)
            hasher.combine(task.isHiddenLocally)
        }
        return hasher.finalize()
    }

    var body: some View {
        ZStack {
            StructTheme.paperCanvas.ignoresSafeArea()

            Group {
                if horizontalSizeClass == .regular {
                    regularSplitContent
                } else {
                    compactContent
                }
            }

            if horizontalSizeClass == .compact || selectedTab == .timeline {
                floatingChromeOverlay
            }

            dragGhostOverlay
        }
        .coordinateSpace(name: "plannerRoot")
        .environment(\.appFontStyle, preferences.fontStyle)
        .sheet(item: $editorPresentation) { presentation in
            TaskEditorSheet(presentation: presentation)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
        }
        .fullScreenCover(isPresented: Binding(
            get: { focusedTaskID != nil },
            set: { if !$0 { focusedTaskID = nil } }
        )) {
            if let taskID = focusedTaskID, let task = allTasks.first(where: { $0.id == taskID }) {
                FocusTimerView(task: task, dayKey: DayKeyFormatter.string(from: selectedDate))
            }
        }
        .sheet(isPresented: $showReplanSheet) {
            ReplanSheetView(selectedTargetDate: selectedDate)
                .presentationDetents([.large])
                .presentationCornerRadius(28)
        }
        .sheet(isPresented: $showEnergySheet) {
            EnergyMonitorSheet(date: selectedDate)
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(28)
        }
        .confirmationDialog(
            "Delete Recurring Task",
            isPresented: Binding(
                get: { pendingRecurringDeleteTask != nil },
                set: { if !$0 { pendingRecurringDeleteTask = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let task = pendingRecurringDeleteTask {
                Button("Delete This Occurrence Only", role: .destructive) {
                    let key = DayKeyFormatter.string(from: selectedDate)
                    if !task.excludedDayKeys.contains(key) {
                        task.excludedDayKeys.append(key)
                    }
                    try? modelContext.save()
                    pendingRecurringDeleteTask = nil
                }
                Button("Delete All Future Occurrences", role: .destructive) {
                    if let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: selectedDate) {
                        task.recurrenceEndDayKey = DayKeyFormatter.string(from: yesterday)
                    }
                    try? modelContext.save()
                    pendingRecurringDeleteTask = nil
                }
                Button("Delete Entire Series", role: .destructive) {
                    modelContext.delete(task)
                    try? modelContext.save()
                    pendingRecurringDeleteTask = nil
                }
                Button("Cancel", role: .cancel) {
                    pendingRecurringDeleteTask = nil
                }
            }
        }
        .task {
            reconcilePendingWidgetToggles()
            await refreshExternalAndNotifications()
            syncWidgetAndSpotlight()
            BackupExportService.writeDailyBackupIfNeeded(tasks: allTasks, retentionCount: preferences.backupRetentionCount)
        }
        .onChange(of: taskSyncSignature) { _, _ in
            syncWidgetAndSpotlight()
            Task {
                await NotificationScheduler.shared.syncNotifications(
                    for: allTasks,
                    morningPlanningEnabled: preferences.morningPlanningEnabled,
                    overdueNudgeEnabled: preferences.overdueNudgeEnabled
                )
            }
        }
        .onChange(of: PendingIntentActionStore.shared.pendingAction) { _, newAction in
            guard newAction != nil else { return }
            handlePendingDeepLink()
        }
        .onAppear {
            handlePendingDeepLink()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                reconcilePendingWidgetToggles()
                syncWidgetAndSpotlight()
            } else if newPhase == .inactive || newPhase == .background {
                syncWidgetAndSpotlight()
            }
        }
        .onContinueUserActivity(CSSearchableItemActionType) { userActivity in
            if let identifier = userActivity.userInfo?[CSSearchableItemActivityIdentifier] as? String,
               let uuid = UUID(uuidString: identifier),
               let match = allTasks.first(where: { $0.id == uuid }) {
                editorPresentation = TaskEditorPresentation(taskID: match.id)
            }
        }
    }

    @ViewBuilder
    private var compactContent: some View {
        switch selectedTab {
        case .inbox:
            InboxView(
                dragCoordinator: dragCoordinator,
                onCreateInboxTask: {
                    editorPresentation = TaskEditorPresentation(prefilledInbox: true)
                },
                onEditTask: { task in
                    editorPresentation = TaskEditorPresentation(taskID: task.id)
                },
                onDropComplete: handleDropResult
            )
            .safeAreaPadding(.bottom, 86)

        case .timeline:
            timelineWorkspace
                .safeAreaPadding(.bottom, 86)

        case .settings:
            SettingsView(onSyncTriggered: {
                Task { await refreshExternalAndNotifications() }
            })
            .safeAreaPadding(.bottom, 86)
        }
    }

    private var regularSplitContent: some View {
        NavigationSplitView {
            InboxView(
                dragCoordinator: dragCoordinator,
                onCreateInboxTask: {
                    editorPresentation = TaskEditorPresentation(prefilledInbox: true)
                },
                onEditTask: { task in
                    editorPresentation = TaskEditorPresentation(taskID: task.id)
                },
                onDropComplete: handleDropResult
            )
            .navigationTitle("Inbox")
        } detail: {
            timelineWorkspace
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            selectedTab = .settings
                        } label: {
                            Image(systemName: "gearshape.fill")
                        }
                        .sheet(isPresented: Binding(
                            get: { selectedTab == .settings },
                            set: { if !$0 { selectedTab = .timeline } }
                        )) {
                            SettingsView(onSyncTriggered: {
                                Task { await refreshExternalAndNotifications() }
                            })
                        }
                    }
                }
        }
        .background {
            VStack {
                Button("") {
                    editorPresentation = TaskEditorPresentation(
                        prefilledDayKey: DayKeyFormatter.string(from: selectedDate),
                        prefilledStartMinute: TimelineLayoutEngine.snap(minute: DayKeyFormatter.minuteOfDay(from: Date()))
                    )
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("") {
                    editorPresentation = TaskEditorPresentation(prefilledInbox: true)
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            }
            .frame(width: 0, height: 0)
            .opacity(0)
        }
    }

    private var timelineWorkspace: some View {
        VStack(spacing: 0) {
            WeekHeaderStripView(
                selectedDate: $selectedDate,
                perspective: $perspective,
                allTasks: allTasks,
                dragCoordinator: dragCoordinator,
                copiedDaySourceKey: $copiedDayTasksSourceKey,
                onOpenReplan: { showReplanSheet = true },
                onOpenEnergy: { showEnergySheet = true },
                onPasteDay: pasteCopiedDay
            )

            Group {
                switch perspective {
                case .daily:
                    TimelineDayView(
                        date: selectedDate,
                        allTasks: allTasks,
                        dragCoordinator: dragCoordinator,
                        onTapTask: { task in
                            editorPresentation = TaskEditorPresentation(taskID: task.id)
                        },
                        onFocusTask: { task in
                            focusedTaskID = task.id
                        },
                        onTapGap: { gap in
                            editorPresentation = TaskEditorPresentation(
                                prefilledDayKey: DayKeyFormatter.string(from: selectedDate),
                                prefilledStartMinute: gap.startMinute,
                                prefilledDuration: min(120, gap.durationMinutes)
                            )
                        },
                        onDropComplete: handleDropResult,
                        onPullToWeek: {
                            StructMotion.run(StructMotion.gentle, reduceMotion: reduceMotion) {
                                perspective = .weekly
                            }
                        }
                    )

                case .weekly:
                    WeeklyPerspectiveView(
                        anchorDate: selectedDate,
                        allTasks: allTasks,
                        onSelectDay: { day in
                            AudioHapticEngine.shared.playSelectionTick()
                            StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                                selectedDate = day
                                perspective = .daily
                            }
                        }
                    )

                case .monthly:
                    MonthlyPerspectiveView(
                        anchorDate: selectedDate,
                        allTasks: allTasks,
                        onSelectDay: { day in
                            AudioHapticEngine.shared.playSelectionTick()
                            StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                                selectedDate = day
                                perspective = .daily
                            }
                        }
                    )
                }
            }
        }
    }

    private var floatingChromeOverlay: some View {
        VStack {
            Spacer()
            AdaptiveGlassContainer(spacing: 12) {
                HStack(spacing: 12) {
                    if horizontalSizeClass == .compact {
                        floatingTabCapsule
                    } else {
                        Spacer()
                    }
                    floatingActionFAB
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 10)
        }
    }

    private var floatingTabCapsule: some View {
        HStack(spacing: 4) {
            ForEach(RootTab.allCases) { tab in
                let isSelected = selectedTab == tab
                let isInboxDropTargeted = tab == .inbox && dragCoordinator.currentTarget == .inbox

                tabButtonContent(tab: tab, isSelected: isSelected, isDropTargeted: isInboxDropTargeted)
                    .background {
                        if tab == .inbox {
                            Color.clear.onGeometryChange(for: CGRect.self) { proxy in
                                proxy.frame(in: .named("plannerRoot"))
                            } action: { newFrame in
                                dragCoordinator.inboxTabFrame = newFrame
                            }
                        }
                    }
            }
        }
        .padding(6)
        .adaptiveGlass(in: .capsule, interactive: true)
    }

    @ViewBuilder
    private func tabButtonContent(tab: RootTab, isSelected: Bool, isDropTargeted: Bool) -> some View {
        let accent = TaskColorStyle(token: preferences.defaultColorToken).badgeColor
        let labelView = HStack(spacing: 6) {
            Image(systemName: tab.iconName)
                .font(.system(size: 16, weight: .semibold))
            if isSelected {
                Text(tab.title)
                    .structText(.subheadline, weight: .semibold)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(isDropTargeted ? .white : (isSelected ? accent : StructTheme.inkSecondary))
        .padding(.horizontal, isSelected ? 14 : 13)
        .padding(.vertical, 10)
        .background {
            if isDropTargeted {
                Capsule().fill(accent)
            } else if isSelected {
                Capsule().fill(accent.opacity(colorScheme == .dark ? 0.22 : 0.14))
            }
        }
        .scaleEffect(isDropTargeted ? 1.08 : 1.0)
        .animation(StructMotion.snappy, value: isDropTargeted)

        if tab == .timeline {
            Button {
                AudioHapticEngine.shared.playSelectionTick()
                StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                    selectedTab = .timeline
                }
            } label: {
                labelView
            }
            .buttonStyle(.plain)
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                    AudioHapticEngine.shared.playPickupFeedback()
                    showPerspectiveSheet = true
                }
            )
            .confirmationDialog("Timeline View", isPresented: $showPerspectiveSheet, titleVisibility: .visible) {
                ForEach(TimelinePerspective.allCases) { mode in
                    Button(mode.displayName) {
                        StructMotion.run(StructMotion.gentle, reduceMotion: reduceMotion) {
                            selectedTab = .timeline
                            perspective = mode
                        }
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .accessibilityLabel("Timeline tab. Long press to switch between Day, Week, and Month.")
        } else {
            Button {
                AudioHapticEngine.shared.playSelectionTick()
                StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                    selectedTab = tab
                }
            } label: {
                labelView
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tab.title)
        }
    }

    private var floatingActionFAB: some View {
        let accent = TaskColorStyle(token: preferences.defaultColorToken).badgeColor
        let isTrash = dragCoordinator.isDraggingExistingTask
        let hoveringTrash = dragCoordinator.isHoveringTrash

        return ZStack {
            Circle()
                .fill(isTrash ? (hoveringTrash ? StructTheme.destructiveRed : StructTheme.destructiveRed.opacity(0.85)) : accent)
                .frame(width: hoveringTrash ? 64 : 56, height: hoveringTrash ? 64 : 56)
                .shadow(
                    color: (isTrash ? StructTheme.destructiveRed : accent).opacity(0.32),
                    radius: hoveringTrash ? 16 : 10,
                    y: 4
                )

            Image(systemName: isTrash ? "trash.fill" : "plus")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .scaleEffect(hoveringTrash ? 1.16 : 1.0)
        }
        .scaleEffect(isPressingFAB ? 0.92 : 1.0)
        .animation(StructMotion.bouncy, value: isTrash)
        .animation(StructMotion.bouncy, value: hoveringTrash)
        .animation(StructMotion.crispTap, value: isPressingFAB)
        .popoverTip(plusFABTip, arrowEdge: .bottom)
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .named("plannerRoot"))
        } action: { newFrame in
            dragCoordinator.fabTrashFrame = newFrame
        }
        .onTapGesture {
            plusFABTip.invalidate(reason: .actionPerformed)
            AudioHapticEngine.shared.playSelectionTick()
            if selectedTab == .inbox {
                editorPresentation = TaskEditorPresentation(prefilledInbox: true)
            } else {
                editorPresentation = TaskEditorPresentation(
                    prefilledDayKey: DayKeyFormatter.string(from: selectedDate),
                    prefilledStartMinute: TimelineLayoutEngine.snap(minute: DayKeyFormatter.minuteOfDay(from: Date()))
                )
            }
        }
        .gesture(
            LongPressGesture(minimumDuration: 0.16)
                .onChanged { pressing in
                    isPressingFAB = pressing
                }
                .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("plannerRoot")))
                .onChanged { value in
                    isPressingFAB = false
                    switch value {
                    case .second(true, let drag):
                        guard let drag else { return }
                        if !dragCoordinator.isDragging {
                            plusFABTip.invalidate(reason: .actionPerformed)
                            dragCoordinator.beginFABDrag(at: drag.location)
                        } else {
                            dragCoordinator.updateDrag(
                                to: drag.location,
                                onSwitchDay: { key in
                                    if let d = DayKeyFormatter.date(from: key) {
                                        selectedDate = d
                                    }
                                },
                                onOpenInbox: {
                                    selectedTab = .inbox
                                }
                            )
                        }
                    default:
                        break
                    }
                }
                .onEnded { value in
                    isPressingFAB = false
                    if case .second(true, _) = value, let result = dragCoordinator.endDrag() {
                        handleDropResult(result)
                    } else {
                        dragCoordinator.cancelDrag()
                    }
                }
        )
        .accessibilityLabel("Add task. Tap to create, or press and drag onto your timeline.")
    }

    @ViewBuilder
    private var dragGhostOverlay: some View {
        if let payload = dragCoordinator.payload {
            let style = TaskColorStyle(token: payload.colorToken)
            VStack(spacing: 6) {
                if case .timeline(let minute) = dragCoordinator.currentTarget {
                    Text(DayKeyFormatter.formatTime(minuteOfDay: minute))
                        .structText(.caption, weight: .bold, monospacedDigits: true)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(StructTheme.liveIndicator, in: .capsule)
                } else if dragCoordinator.currentTarget == .allDay {
                    Text("Drop for All-Day")
                        .structText(.caption, weight: .bold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(style.badgeColor, in: .capsule)
                } else if dragCoordinator.currentTarget == .inbox {
                    Text("Move to Inbox")
                        .structText(.caption, weight: .bold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(style.badgeColor, in: .capsule)
                } else if dragCoordinator.currentTarget == .trash {
                    Text("Release to Delete")
                        .structText(.caption, weight: .bold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(StructTheme.destructiveRed, in: .capsule)
                }

                HStack(spacing: 10) {
                    Circle()
                        .fill(style.badgeColor)
                        .frame(width: 28, height: 28)
                        .overlay {
                            Image(systemName: payload.iconName)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                    Text(payload.displayTitle)
                        .structText(.subheadline, weight: .semibold)
                        .foregroundStyle(StructTheme.inkPrimary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .adaptiveGlass(in: .rect(cornerRadius: 16, style: .continuous), interactive: false)
                .scaleEffect(dragCoordinator.isHoveringTrash ? 0.78 : 1.04)
                .opacity(dragCoordinator.isHoveringTrash ? 0.75 : 0.96)
            }
            .position(x: dragCoordinator.dragLocation.x, y: max(60, dragCoordinator.dragLocation.y - 46))
            .allowsHitTesting(false)
            .animation(StructMotion.snappy, value: dragCoordinator.isHoveringTrash)
        }
    }

    private func handleDropResult(_ result: (ActiveDragPayload, DragDropTarget)) {
        let (payload, target) = result
        let targetDayKey = DayKeyFormatter.string(from: selectedDate)

        switch payload {
        case .creatingFromFAB:
            switch target {
            case .timeline(let minute):
                selectedTab = .timeline
                perspective = .daily
                editorPresentation = TaskEditorPresentation(
                    prefilledDayKey: targetDayKey,
                    prefilledStartMinute: minute
                )
            case .allDay:
                selectedTab = .timeline
                perspective = .daily
                editorPresentation = TaskEditorPresentation(
                    prefilledDayKey: targetDayKey,
                    prefilledAllDay: true
                )
            case .inbox:
                editorPresentation = TaskEditorPresentation(prefilledInbox: true)
            default:
                break
            }

        case .movingTask(let taskID, _, _, _, _, _, _):
            guard let task = allTasks.first(where: { $0.id == taskID }) else { return }
            switch target {
            case .trash:
                if task.isExternal {
                    task.isHiddenLocally = true
                    try? modelContext.save()
                } else if task.recurrence != .none {
                    pendingRecurringDeleteTask = task
                } else {
                    modelContext.delete(task)
                    try? modelContext.save()
                }
                AudioHapticEngine.shared.playCompletionFeedback()

            case .timeline(let minute):
                task.dayKey = targetDayKey
                task.isAllDay = false
                task.startMinuteOfDay = minute
                try? modelContext.save()
                AudioHapticEngine.shared.playSelectionTick()

            case .allDay:
                task.dayKey = targetDayKey
                task.isAllDay = true
                task.startMinuteOfDay = nil
                try? modelContext.save()
                AudioHapticEngine.shared.playSelectionTick()

            case .inbox:
                task.dayKey = nil
                task.isAllDay = false
                task.startMinuteOfDay = nil
                try? modelContext.save()
                AudioHapticEngine.shared.playSelectionTick()

            case .dayChip(let dayKey):
                task.dayKey = dayKey
                if let d = DayKeyFormatter.date(from: dayKey) {
                    selectedDate = d
                }
                try? modelContext.save()
                AudioHapticEngine.shared.playSelectionTick()

            case .none:
                break
            }
        }
    }

    private func pasteCopiedDay(into targetDate: Date, includeRecurring: Bool) {
        guard let sourceKey = copiedDayTasksSourceKey,
              let sourceDate = DayKeyFormatter.date(from: sourceKey) else { return }
        let targetKey = DayKeyFormatter.string(from: targetDate)
        let matching = allTasks.filter { task in
            guard !task.isExternal, !task.isBookendAnchor, task.occurs(on: sourceDate) else { return false }
            if task.recurrence != .none && !includeRecurring { return false }
            return true
        }
        for item in matching {
            let copy = PlannerTask(
                title: item.title,
                notes: item.notes,
                iconName: item.iconName,
                colorToken: item.colorToken,
                dayKey: targetKey,
                startMinuteOfDay: item.startMinuteOfDay,
                durationMinutes: item.durationMinutes,
                isAllDay: item.isAllDay,
                recurrence: .none,
                energyImpact: item.energyImpact,
                alertOffsets: item.alertOffsets,
                alertAtEnd: item.alertAtEnd
            )
            for sub in item.sortedSubtasks {
                copy.subtasks.append(TaskSubtask(title: sub.title, isCompleted: false, sortOrder: sub.sortOrder))
            }
            modelContext.insert(copy)
        }
        try? modelContext.save()
        AudioHapticEngine.shared.playCompletionFeedback()
    }

    private func refreshExternalAndNotifications() async {
        await EventKitImporter.shared.importUpcomingItems(
            into: modelContext,
            importCalendars: preferences.importCalendarsEnabled,
            importReminders: preferences.importRemindersEnabled
        )
        await NotificationScheduler.shared.syncNotifications(
            for: allTasks,
            morningPlanningEnabled: preferences.morningPlanningEnabled,
            overdueNudgeEnabled: preferences.overdueNudgeEnabled
        )
    }

    private func syncWidgetAndSpotlight() {
        let today = Date()
        let dayBlocks = TimelineLayoutEngine.dayBlocks(from: allTasks, on: today)
        let currentMinute = DayKeyFormatter.minuteOfDay(from: today)
        let upcoming = dayBlocks
            .filter { !$0.isCompleted && $0.endMinute >= currentMinute }
            .map { block in
                WidgetTaskItem(
                    id: block.taskID,
                    title: block.title,
                    iconName: block.iconName,
                    colorToken: block.colorToken,
                    startMinute: block.startMinute,
                    durationMinutes: block.durationMinutes,
                    isCompleted: block.isCompleted,
                    isAllDay: false
                )
            }
        let inbox = allTasks
            .filter { $0.isInbox && !$0.isHiddenLocally && !$0.isCompleted }
            .map { task in
                WidgetTaskItem(
                    id: task.id,
                    title: task.title,
                    iconName: task.iconName,
                    colorToken: task.colorToken,
                    startMinute: nil,
                    durationMinutes: task.durationMinutes,
                    isCompleted: task.isCompleted,
                    isAllDay: false
                )
            }
        let energy = TimelineLayoutEngine.computeEnergySummary(
            forTimedBlocks: dayBlocks,
            dailyLimit: preferences.dailyEnergyLimit
        )
        WidgetSnapshotStore.save(
            WidgetDaySnapshot(
                upcomingBlocks: upcoming,
                inboxItems: inbox,
                dailyEnergyUsed: energy.netUsedPoints,
                dailyEnergyLimit: energy.dailyLimit,
                updatedAt: Date()
            )
        )
        Task {
            await SpotlightIndexer.reindex(tasks: allTasks)
        }
    }

    private func reconcilePendingWidgetToggles() {
        let toggles = WidgetSnapshotStore.consumePendingToggles()
        guard !toggles.isEmpty else { return }

        var didMutate = false
        for toggle in toggles {
            guard let task = allTasks.first(where: { $0.id == toggle.taskID }) else { continue }
            if task.recurrence == .none || task.isInbox || task.isAllDay {
                task.isCompleted = toggle.isCompleted
            } else {
                if toggle.isCompleted {
                    if !task.completedDayKeys.contains(toggle.dayKey) {
                        task.completedDayKeys.append(toggle.dayKey)
                    }
                } else {
                    task.completedDayKeys.removeAll { $0 == toggle.dayKey }
                }
            }
            didMutate = true
        }
        if didMutate {
            try? modelContext.save()
        }
    }

    private func handlePendingDeepLink() {
        guard let action = PendingIntentActionStore.shared.consume() else { return }
        switch action {
        case .createTimelineTask:
            selectedTab = .timeline
            perspective = .daily
            editorPresentation = TaskEditorPresentation(
                prefilledDayKey: DayKeyFormatter.string(from: selectedDate),
                prefilledStartMinute: TimelineLayoutEngine.snap(minute: DayKeyFormatter.minuteOfDay(from: Date()))
            )
        case .createInboxTask:
            selectedTab = .inbox
            editorPresentation = TaskEditorPresentation(prefilledInbox: true)
        case .openTask(let id):
            editorPresentation = TaskEditorPresentation(taskID: id)
        case .focusCurrentTask:
            let todayBlocks = TimelineLayoutEngine.dayBlocks(from: allTasks, on: Date())
            let currentMinute = DayKeyFormatter.minuteOfDay(from: Date())
            if let active = todayBlocks.first(where: { !$0.isCompleted && !$0.isBookendAnchor && $0.endMinute >= currentMinute }) {
                focusedTaskID = active.taskID
            } else if let next = todayBlocks.first(where: { !$0.isCompleted && !$0.isBookendAnchor }) {
                focusedTaskID = next.taskID
            }
        }
    }
}
