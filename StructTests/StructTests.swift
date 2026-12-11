import Foundation
import SwiftData
import Testing
@testable import Struct

@Suite("Struct Domain Logic & Timeline Engine")
struct StructDomainTests {

    @Test("Gap detection inserts free time only when >= 15 minutes")
    func timelineGapDetection() {
        let b1 = TimelineRenderBlock(
            id: UUID(), taskID: UUID(), title: "Morning", notes: "",
            iconName: "sun.max.fill", colorToken: "butter",
            startMinute: 480, durationMinutes: 30,
            isCompleted: false, isBookendAnchor: false, isExternal: false,
            energyImpact: .neutral, subtaskCount: 0, completedSubtaskCount: 0,
            height: TimelineLayoutEngine.cardHeight(durationMinutes: 30, visibleSubtasksCount: 0)
        )
        let b2 = TimelineRenderBlock(
            id: UUID(), taskID: UUID(), title: "Short Break", notes: "",
            iconName: "cup.and.saucer.fill", colorToken: "peach",
            startMinute: 520, durationMinutes: 15, // only 10m gap after b1
            isCompleted: false, isBookendAnchor: false, isExternal: false,
            energyImpact: .rechargingLow, subtaskCount: 0, completedSubtaskCount: 0,
            height: TimelineLayoutEngine.cardHeight(durationMinutes: 15, visibleSubtasksCount: 0)
        )
        let b3 = TimelineRenderBlock(
            id: UUID(), taskID: UUID(), title: "Deep Work", notes: "",
            iconName: "laptopcomputer", colorToken: "coral",
            startMinute: 600, durationMinutes: 90, // 65m gap after b2
            isCompleted: false, isBookendAnchor: false, isExternal: false,
            energyImpact: .drainingHigh, subtaskCount: 2, completedSubtaskCount: 1,
            height: TimelineLayoutEngine.cardHeight(durationMinutes: 90, visibleSubtasksCount: 2)
        )

        let slots = TimelineLayoutEngine.buildSlots(blocks: [b3, b1, b2], includeGaps: true)
        #expect(slots.count == 4) // b1, b2, gap(535->600), b3
        if case .gap(let gap) = slots[2] {
            #expect(gap.startMinute == 535)
            #expect(gap.durationMinutes == 65)
        } else {
            Issue.record("Expected free time gap at index 2")
        }

        let minimalSlots = TimelineLayoutEngine.buildSlots(blocks: [b1, b2, b3], includeGaps: false)
        #expect(minimalSlots.count == 3)
    }

    @Test("Card height clamps cleanly across 5m to 300m durations")
    func cardHeightClamping() {
        let shortH = TimelineLayoutEngine.cardHeight(durationMinutes: 5, visibleSubtasksCount: 0)
        let medH = TimelineLayoutEngine.cardHeight(durationMinutes: 60, visibleSubtasksCount: 0)
        let longH = TimelineLayoutEngine.cardHeight(durationMinutes: 300, visibleSubtasksCount: 0)
        let withSubtasks = TimelineLayoutEngine.cardHeight(durationMinutes: 60, visibleSubtasksCount: 3)

        #expect(shortH >= 66)
        #expect(medH > shortH)
        #expect(longH <= 220)
        #expect(withSubtasks > medH)
    }

    @Test("Y-offset maps back to snapped 15-minute slots")
    func coordinateSnapping() {
        let b1 = TimelineRenderBlock(
            id: UUID(), taskID: UUID(), title: "Work", notes: "",
            iconName: "laptopcomputer", colorToken: "coral",
            startMinute: 540, durationMinutes: 60,
            isCompleted: false, isBookendAnchor: false, isExternal: false,
            energyImpact: .neutral, subtaskCount: 0, completedSubtaskCount: 0,
            height: 100
        )
        let slots = TimelineLayoutEngine.buildSlots(blocks: [b1], includeGaps: true)
        let midY = TimelineLayoutEngine.yOffset(forMinute: 570, in: slots)
        #expect(midY != nil)
        let snapped = TimelineLayoutEngine.snappedMinuteOfDay(forLocalY: midY ?? 50, in: slots, stepMinutes: 15)
        #expect(snapped == 570)
    }

    @Test("Energy Monitor computes net load and overload correctly")
    func energyCalculations() {
        let draining = TimelineRenderBlock(
            id: UUID(), taskID: UUID(), title: "Deep Work", notes: "",
            iconName: "laptopcomputer", colorToken: "coral",
            startMinute: 540, durationMinutes: 120,
            isCompleted: false, isBookendAnchor: false, isExternal: false,
            energyImpact: .drainingHigh, subtaskCount: 0, completedSubtaskCount: 0, height: 120
        )
        let recharging = TimelineRenderBlock(
            id: UUID(), taskID: UUID(), title: "Walk", notes: "",
            iconName: "figure.walk", colorToken: "sage",
            startMinute: 720, durationMinutes: 60,
            isCompleted: false, isBookendAnchor: false, isExternal: false,
            energyImpact: .rechargingHigh, subtaskCount: 0, completedSubtaskCount: 0, height: 80
        )

        let summary = TimelineLayoutEngine.computeEnergySummary(forTimedBlocks: [draining, recharging], dailyLimit: 35)
        #expect(summary.drainedPoints == 60)
        #expect(summary.rechargedPoints == 20)
        #expect(summary.netUsedPoints == 40)
        #expect(summary.isOverloaded == true)
    }

    @Test("IconSuggestionEngine matches task titles semantically")
    func iconMatching() {
        #expect(IconSuggestionEngine.suggestSymbol(for: "Morning gym workout") == "dumbbell.fill")
        #expect(IconSuggestionEngine.suggestSymbol(for: "Buy groceries") == "cart.fill")
        #expect(IconSuggestionEngine.suggestSymbol(for: "Wind down and sleep") == "moon.stars.fill")
        #expect(IconSuggestionEngine.suggestSymbol(for: "Team video meeting") == "video.fill")
    }

    @Test("Recurring tasks track per-day completion and exclusions independently")
    @MainActor
    func recurringTaskLifecycle() throws {
        let container = try ModelContainerFactory.makeModelContainer(inMemory: true)
        let context = container.mainContext

        let calendar = Calendar(identifier: .gregorian)
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 12))!
        let tuesday = calendar.date(byAdding: .day, value: 1, to: monday)!
        let saturday = calendar.date(byAdding: .day, value: 5, to: monday)!

        let weekdayStandup = PlannerTask(
            title: "Standup",
            dayKey: DayKeyFormatter.string(from: monday, calendar: calendar),
            startMinuteOfDay: 570,
            durationMinutes: 15,
            recurrence: .weekdays
        )
        context.insert(weekdayStandup)

        #expect(weekdayStandup.occurs(on: monday, calendar: calendar) == true)
        #expect(weekdayStandup.occurs(on: tuesday, calendar: calendar) == true)
        #expect(weekdayStandup.occurs(on: saturday, calendar: calendar) == false)

        let mondayKey = DayKeyFormatter.string(from: monday, calendar: calendar)
        let tuesdayKey = DayKeyFormatter.string(from: tuesday, calendar: calendar)

        weekdayStandup.toggleCompleted(on: mondayKey)
        #expect(weekdayStandup.isCompleted(on: mondayKey) == true)
        #expect(weekdayStandup.isCompleted(on: tuesdayKey) == false)

        weekdayStandup.excludedDayKeys.append(tuesdayKey)
        #expect(weekdayStandup.occurs(on: tuesday, calendar: calendar) == false)
    }

    @Test("JSON backup export and restore round-trips tasks and subtasks")
    @MainActor
    func jsonBackupRoundTrip() throws {
        let container = try ModelContainerFactory.makeModelContainer(inMemory: true)
        let context = container.mainContext

        let task = PlannerTask(
            title: "Prepare Demo",
            notes: "Check slides",
            iconName: "laptopcomputer",
            colorToken: TaskPaletteColor.sky.rawValue,
            dayKey: "2026-12-10",
            startMinuteOfDay: 600,
            durationMinutes: 45,
            energyImpact: .drainingMedium
        )
        task.subtasks.append(TaskSubtask(title: "Export screenshots", isCompleted: true, sortOrder: 0))
        context.insert(task)
        try context.save()

        let data = try BackupExportService.makeExportData(from: [task])
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("struct-test-backup.json")
        try data.write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let restoreContainer = try ModelContainerFactory.makeModelContainer(inMemory: true)
        let restoreContext = restoreContainer.mainContext
        try BackupExportService.restoreBackup(from: tempURL, into: restoreContext)

        let restored = try restoreContext.fetch(FetchDescriptor<PlannerTask>())
        #expect(restored.count == 1)
        #expect(restored.first?.title == "Prepare Demo")
        #expect(restored.first?.subtasks.count == 1)
        #expect(restored.first?.subtasks.first?.isCompleted == true)
    }

    @Test("AppPreferences emits observation notifications for stored flags")
    @MainActor
    func preferencesObservationTracking() {
        let prefs = AppPreferences.shared
        let initialOnboarding = prefs.hasCompletedOnboarding
        let initialDensity = prefs.densityMode
        defer {
            prefs.hasCompletedOnboarding = initialOnboarding
            prefs.densityMode = initialDensity
        }

        var didChangeOnboarding = false
        withObservationTracking {
            _ = prefs.hasCompletedOnboarding
        } onChange: {
            didChangeOnboarding = true
        }
        prefs.hasCompletedOnboarding = !initialOnboarding
        #expect(didChangeOnboarding == true)

        var didChangeDensity = false
        withObservationTracking {
            _ = prefs.densityMode
        } onChange: {
            didChangeDensity = true
        }
        prefs.densityMode = (initialDensity == .full) ? .minimal : .full
        #expect(didChangeDensity == true)
    }

    @Test("WidgetSnapshotStore persists and reloads timeline and inbox snapshots")
    func widgetSnapshotRoundTrip() {
        let taskID = UUID()
        let inboxID = UUID()
        let snapshot = WidgetDaySnapshot(
            upcomingBlocks: [
                WidgetTaskItem(
                    id: taskID,
                    title: "Architecture Spec",
                    iconName: "doc.text.fill",
                    colorToken: "coral",
                    startMinute: 570,
                    durationMinutes: 45,
                    isCompleted: false,
                    isAllDay: false
                )
            ],
            inboxItems: [
                WidgetTaskItem(
                    id: inboxID,
                    title: "Order adapters",
                    iconName: "shippingbox.fill",
                    colorToken: "sage",
                    startMinute: nil,
                    durationMinutes: 15,
                    isCompleted: false,
                    isAllDay: false
                )
            ],
            dailyEnergyUsed: 35,
            dailyEnergyLimit: 100,
            updatedAt: Date(timeIntervalSince1970: 1_765_000_000)
        )

        WidgetSnapshotStore.save(snapshot)
        let loaded = WidgetSnapshotStore.load()

        #expect(loaded.upcomingBlocks.first?.id == taskID)
        #expect(loaded.upcomingBlocks.first?.title == "Architecture Spec")
        #expect(loaded.inboxItems.first?.id == inboxID)
        #expect(loaded.dailyEnergyUsed == 35)
    }

    @Test("PendingIntentActionStore consumes queued intent deep links once")
    @MainActor
    func pendingIntentActionConsumeOnce() {
        let store = PendingIntentActionStore.shared
        _ = store.consume()

        let targetID = UUID()
        store.pendingAction = .openTask(targetID)
        #expect(store.consume() == .openTask(targetID))
        #expect(store.consume() == nil)
    }

    @Test("Timeline progress fraction interpolates accurately across today, past, future, and completed tasks")
    func timelineProgressFraction() {
        // 09:00 (540m) for 60 minutes -> 09:00..10:00 (32400s..36000s)
        let before = TimelineLayoutEngine.progressFraction(
            startMinute: 540, durationMinutes: 60, isCompleted: false, dayRelation: .today, secondOfDay: 30_000
        )
        #expect(before == 0.0)

        let halfway = TimelineLayoutEngine.progressFraction(
            startMinute: 540, durationMinutes: 60, isCompleted: false, dayRelation: .today, secondOfDay: 34_200
        )
        #expect(abs(halfway - 0.5) < 0.0001)

        let quarter = TimelineLayoutEngine.progressFraction(
            startMinute: 540, durationMinutes: 60, isCompleted: false, dayRelation: .today, secondOfDay: 33_300
        )
        #expect(abs(quarter - 0.25) < 0.0001)

        let after = TimelineLayoutEngine.progressFraction(
            startMinute: 540, durationMinutes: 60, isCompleted: false, dayRelation: .today, secondOfDay: 38_000
        )
        #expect(after == 1.0)

        let future = TimelineLayoutEngine.progressFraction(
            startMinute: 540, durationMinutes: 60, isCompleted: false, dayRelation: .future, secondOfDay: 34_200
        )
        #expect(future == 0.0)

        let completedFuture = TimelineLayoutEngine.progressFraction(
            startMinute: 540, durationMinutes: 60, isCompleted: true, dayRelation: .future, secondOfDay: 0
        )
        #expect(completedFuture == 1.0)

        let pastIncomplete = TimelineLayoutEngine.progressFraction(
            startMinute: 540, durationMinutes: 60, isCompleted: false, dayRelation: .past, secondOfDay: 0
        )
        #expect(pastIncomplete == 1.0)
    }

    @Test("DayRelation classifies yesterday, today, and tomorrow correctly")
    func dayRelationClassification() {
        let cal = Calendar(identifier: .gregorian)
        let today = cal.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12))!
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today)!

        #expect(TimelineLayoutEngine.dayRelation(for: yesterday, relativeTo: today, calendar: cal) == .past)
        #expect(TimelineLayoutEngine.dayRelation(for: today, relativeTo: today, calendar: cal) == .today)
        #expect(TimelineLayoutEngine.dayRelation(for: tomorrow, relativeTo: today, calendar: cal) == .future)
    }

    @Test("Overlap detection flags colliding intervals without flagging back-to-back blocks")
    func overlapDetection() {
        let blockA = TimelineRenderBlock(
            id: UUID(), taskID: UUID(), title: "Standup", notes: "",
            iconName: "person.2.fill", colorToken: "coral",
            startMinute: 540, durationMinutes: 60, // 09:00-10:00
            isCompleted: false, isBookendAnchor: false, isExternal: false,
            energyImpact: .neutral, subtaskCount: 0, completedSubtaskCount: 0,
            height: 99
        )
        let blockB = TimelineRenderBlock(
            id: UUID(), taskID: UUID(), title: "Sync Call", notes: "",
            iconName: "video.fill", colorToken: "sky",
            startMinute: 570, durationMinutes: 45, // 09:30-10:15 (overlaps A)
            isCompleted: false, isBookendAnchor: false, isExternal: true,
            energyImpact: .neutral, subtaskCount: 0, completedSubtaskCount: 0,
            height: 86
        )
        let blockC = TimelineRenderBlock(
            id: UUID(), taskID: UUID(), title: "Lunch", notes: "",
            iconName: "fork.knife", colorToken: "sage",
            startMinute: 615, durationMinutes: 45, // 10:15-11:00 (back-to-back with B)
            isCompleted: false, isBookendAnchor: false, isExternal: false,
            energyImpact: .rechargingLow, subtaskCount: 0, completedSubtaskCount: 0,
            height: 86
        )

        let marked = TimelineLayoutEngine.markOverlaps(in: [blockA, blockB, blockC])
        #expect(marked[0].isOverlapping == true)
        #expect(marked[1].isOverlapping == true)
        #expect(marked[2].isOverlapping == false)

        let slots = TimelineLayoutEngine.buildSlots(blocks: marked, includeGaps: false)
        #expect(slots.count == 2)
        if case .overlapCluster(let cluster) = slots[0] {
            #expect(cluster.placements.count == 2)
            #expect(cluster.placements[0].columnIndex == 0)
            #expect(cluster.placements[1].columnIndex == 1)
            #expect(cluster.placements[1].topOffset > 0)
        } else {
            Issue.record("Expected first slot to be an overlapCluster")
        }
        if case .task(let solo) = slots[1] {
            #expect(solo.title == "Lunch")
        } else {
            Issue.record("Expected second slot to be a solo task")
        }
    }

    @Test("Default icon suggestion uses checklist when title is empty or unmatched")
    func defaultChecklistIcon() {
        #expect(IconSuggestionEngine.suggestSymbol(for: "") == "checklist")
    }

    @Test("Pending widget completion toggles deduplicate and clear on consume")
    func widgetPendingCompletionToggles() {
        _ = WidgetSnapshotStore.consumePendingToggles()
        let taskID = UUID()

        WidgetSnapshotStore.recordPendingToggle(taskID: taskID, isCompleted: true, dayKey: "2026-12-11")
        WidgetSnapshotStore.recordPendingToggle(taskID: taskID, isCompleted: false, dayKey: "2026-12-11")

        let consumed = WidgetSnapshotStore.consumePendingToggles()
        #expect(consumed.count == 1)
        #expect(consumed.first?.taskID == taskID)
        #expect(consumed.first?.isCompleted == false)
        #expect(WidgetSnapshotStore.consumePendingToggles().isEmpty)
    }
}
