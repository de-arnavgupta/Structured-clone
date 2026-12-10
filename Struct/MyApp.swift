import SwiftData
import SwiftUI
import TipKit

@main
struct MyApp: App {
    private let sharedModelContainer: ModelContainer
    private let isDemoTimeline: Bool

    @State private var preferences = AppPreferences.shared

    init() {
        #if DEBUG
        let demo = ProcessInfo.processInfo.arguments.contains("-demoTimeline")
        #else
        let demo = false
        #endif
        self.isDemoTimeline = demo

        do {
            let container = try ModelContainerFactory.makeModelContainer(inMemory: demo)
            #if DEBUG
            if demo {
                Self.seedDemoData(into: container.mainContext)
            }
            #endif
            self.sharedModelContainer = container
        } catch {
            fatalError("Failed to initialize ModelContainer: \(error)")
        }

        try? Tips.configure([
            .displayFrequency(.immediate),
            .datastoreLocation(.applicationDefault)
        ])
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if isDemoTimeline || preferences.hasCompletedOnboarding {
                    RootShellView()
                        .transition(.opacity)
                } else {
                    OnboardingView()
                        .transition(.opacity)
                }
            }
            .animation(StructMotion.gentle, value: preferences.hasCompletedOnboarding)
        }
        .modelContainer(sharedModelContainer)
    }

    #if DEBUG
    private static func seedDemoData(into context: ModelContext) {
        let todayKey = DayKeyFormatter.string(from: Date())
        let rise = PlannerTask(
            title: "Rise & Shine",
            iconName: "sun.max.fill",
            colorToken: TaskPaletteColor.butter.rawValue,
            dayKey: todayKey,
            startMinuteOfDay: 450,
            durationMinutes: 30,
            isCompleted: true,
            isBookendAnchor: true,
            recurrence: .daily,
            energyImpact: .rechargingLow
        )
        rise.completedDayKeys = [todayKey]

        let deepWork = PlannerTask(
            title: "Design Struct Timeline",
            notes: "Polish spring curves & rounded cards",
            iconName: "laptopcomputer",
            colorToken: TaskPaletteColor.coral.rawValue,
            dayKey: todayKey,
            startMinuteOfDay: 540,
            durationMinutes: 90,
            energyImpact: .drainingHigh
        )
        deepWork.subtasks.append(TaskSubtask(title: "Warm ivory & espresso tokens", isCompleted: true, sortOrder: 0))
        deepWork.subtasks.append(TaskSubtask(title: "Draggable + FAB with trash morph", isCompleted: false, sortOrder: 1))

        let walk = PlannerTask(
            title: "Afternoon Walk & Coffee",
            iconName: "figure.walk",
            colorToken: TaskPaletteColor.sage.rawValue,
            dayKey: todayKey,
            startMinuteOfDay: 720,
            durationMinutes: 45,
            energyImpact: .rechargingHigh
        )

        let allDay = PlannerTask(
            title: "Water Plants",
            iconName: "leaf.fill",
            colorToken: TaskPaletteColor.sage.rawValue,
            dayKey: todayKey,
            isAllDay: true
        )

        let windDown = PlannerTask(
            title: "Wind Down",
            iconName: "moon.stars.fill",
            colorToken: TaskPaletteColor.lavender.rawValue,
            dayKey: todayKey,
            startMinuteOfDay: 1350,
            durationMinutes: 30,
            isBookendAnchor: true,
            recurrence: .daily,
            energyImpact: .rechargingHigh
        )

        for t in [allDay, rise, deepWork, walk, windDown] {
            context.insert(t)
        }
        try? context.save()
    }
    #endif
}
