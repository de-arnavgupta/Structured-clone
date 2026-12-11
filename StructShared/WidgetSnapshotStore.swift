import Foundation
import WidgetKit

nonisolated struct WidgetTaskItem: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    let title: String
    let iconName: String
    let colorToken: String
    let startMinute: Int?
    let durationMinutes: Int
    let isCompleted: Bool
    let isAllDay: Bool
}

nonisolated struct WidgetDaySnapshot: Codable, Equatable, Sendable {
    var upcomingBlocks: [WidgetTaskItem]
    var inboxItems: [WidgetTaskItem]
    var dailyEnergyUsed: Int
    var dailyEnergyLimit: Int
    var updatedAt: Date

    static let empty = WidgetDaySnapshot(
        upcomingBlocks: [],
        inboxItems: [],
        dailyEnergyUsed: 0,
        dailyEnergyLimit: 100,
        updatedAt: Date()
    )

    static let preview = WidgetDaySnapshot(
        upcomingBlocks: [
            WidgetTaskItem(
                id: UUID(),
                title: "Design Review",
                iconName: "laptopcomputer",
                colorToken: "coral",
                startMinute: 540,
                durationMinutes: 60,
                isCompleted: false,
                isAllDay: false
            ),
            WidgetTaskItem(
                id: UUID(),
                title: "Afternoon Walk",
                iconName: "figure.walk",
                colorToken: "sage",
                startMinute: 720,
                durationMinutes: 30,
                isCompleted: false,
                isAllDay: false
            ),
            WidgetTaskItem(
                id: UUID(),
                title: "Read Chapter 4",
                iconName: "book.fill",
                colorToken: "lavender",
                startMinute: 960,
                durationMinutes: 45,
                isCompleted: false,
                isAllDay: false
            )
        ],
        inboxItems: [
            WidgetTaskItem(
                id: UUID(),
                title: "Pick up coffee beans",
                iconName: "cup.and.saucer.fill",
                colorToken: "peach",
                startMinute: nil,
                durationMinutes: 15,
                isCompleted: false,
                isAllDay: false
            ),
            WidgetTaskItem(
                id: UUID(),
                title: "Reply to Alex",
                iconName: "envelope.fill",
                colorToken: "sky",
                startMinute: nil,
                durationMinutes: 15,
                isCompleted: false,
                isAllDay: false
            )
        ],
        dailyEnergyUsed: 45,
        dailyEnergyLimit: 100,
        updatedAt: Date()
    )
}

nonisolated struct PendingWidgetCompletionToggle: Codable, Equatable, Sendable {
    let taskID: UUID
    let isCompleted: Bool
    let dayKey: String
}

nonisolated enum WidgetSnapshotStore {
    private static let fileName = "widget_snapshot.json"
    private static let defaultsKey = "struct.widget.snapshot.v1"
    private static let pendingTogglesKey = "struct.widget.pendingToggles.v1"

    nonisolated static func save(_ snapshot: WidgetDaySnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        if let groupURL = SharedContainer.appGroupContainerURL() {
            let url = groupURL.appendingPathComponent(fileName)
            try? data.write(to: url, options: [.atomic])
        }
        SharedContainer.sharedDefaults.set(data, forKey: defaultsKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    nonisolated static func load() -> WidgetDaySnapshot {
        loadLive() ?? .preview
    }

    nonisolated static func loadLive() -> WidgetDaySnapshot? {
        if let groupURL = SharedContainer.appGroupContainerURL() {
            let url = groupURL.appendingPathComponent(fileName)
            if let data = try? Data(contentsOf: url),
               let decoded = try? JSONDecoder().decode(WidgetDaySnapshot.self, from: data) {
                return decoded
            }
        }
        if let data = SharedContainer.sharedDefaults.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode(WidgetDaySnapshot.self, from: data) {
            return decoded
        }
        return nil
    }

    nonisolated static func recordPendingToggle(taskID: UUID, isCompleted: Bool, dayKey: String) {
        var existing = loadPendingToggles()
        existing.removeAll { $0.taskID == taskID && $0.dayKey == dayKey }
        existing.append(PendingWidgetCompletionToggle(taskID: taskID, isCompleted: isCompleted, dayKey: dayKey))
        if let data = try? JSONEncoder().encode(existing) {
            SharedContainer.sharedDefaults.set(data, forKey: pendingTogglesKey)
        }
    }

    nonisolated static func consumePendingToggles() -> [PendingWidgetCompletionToggle] {
        let toggles = loadPendingToggles()
        if !toggles.isEmpty {
            SharedContainer.sharedDefaults.removeObject(forKey: pendingTogglesKey)
        }
        return toggles
    }

    private nonisolated static func loadPendingToggles() -> [PendingWidgetCompletionToggle] {
        guard let data = SharedContainer.sharedDefaults.data(forKey: pendingTogglesKey),
              let decoded = try? JSONDecoder().decode([PendingWidgetCompletionToggle].self, from: data) else {
            return []
        }
        return decoded
    }
}
