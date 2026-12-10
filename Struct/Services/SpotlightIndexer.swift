import CoreSpotlight
import Foundation
import UniformTypeIdentifiers

enum SpotlightIndexer {
    static let domainIdentifier = "com.structapp.tasks"

    @MainActor
    static func reindex(tasks: [PlannerTask]) async {
        let index = CSSearchableIndex.default()
        let items: [CSSearchableItem] = tasks
            .filter { !$0.isHiddenLocally }
            .prefix(200)
            .map { task in
                let attrs = CSSearchableItemAttributeSet(contentType: .item)
                attrs.title = task.title
                var subtitleParts: [String] = []
                if let start = task.startMinuteOfDay {
                    subtitleParts.append(DayKeyFormatter.formatTime(minuteOfDay: start))
                } else if task.isAllDay {
                    subtitleParts.append("All-Day")
                } else {
                    subtitleParts.append("Inbox")
                }
                subtitleParts.append(DayKeyFormatter.formatDuration(minutes: task.durationMinutes))
                if !task.notes.isEmpty {
                    subtitleParts.append(task.notes)
                }
                attrs.contentDescription = subtitleParts.joined(separator: " · ")

                return CSSearchableItem(
                    uniqueIdentifier: task.id.uuidString,
                    domainIdentifier: domainIdentifier,
                    attributeSet: attrs
                )
            }

        try? await index.deleteSearchableItems(withDomainIdentifiers: [domainIdentifier])
        if !items.isEmpty {
            try? await index.indexSearchableItems(items)
        }
    }
}
