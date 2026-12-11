import AppIntents
import SwiftUI
import WidgetKit

struct StructTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetDaySnapshot
    let hasLiveSnapshot: Bool
}

struct StructSnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> StructTimelineEntry {
        StructTimelineEntry(date: Date(), snapshot: .preview, hasLiveSnapshot: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (StructTimelineEntry) -> Void) {
        if context.isPreview {
            completion(StructTimelineEntry(date: Date(), snapshot: .preview, hasLiveSnapshot: true))
        } else if let live = WidgetSnapshotStore.loadLive() {
            completion(StructTimelineEntry(date: Date(), snapshot: live, hasLiveSnapshot: true))
        } else {
            completion(StructTimelineEntry(date: Date(), snapshot: .empty, hasLiveSnapshot: false))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StructTimelineEntry>) -> Void) {
        let live = WidgetSnapshotStore.loadLive()
        let now = Date()
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        let entry = StructTimelineEntry(
            date: now,
            snapshot: live ?? .empty,
            hasLiveSnapshot: live != nil
        )
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct TimelineWidget: Widget {
    let kind = "StructTimelineWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StructSnapshotProvider()) { entry in
            TimelineWidgetView(entry: entry)
                .containerBackground(WidgetTheme.paperCanvas, for: .widget)
        }
        .configurationDisplayName("Timeline")
        .description("View your current and upcoming scheduled blocks.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct TimelineWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StructTimelineEntry

    var body: some View {
        let upcoming = entry.snapshot.upcomingBlocks.filter { !$0.isCompleted }
        let limit = family == .systemLarge ? 5 : (family == .systemMedium ? 3 : 2)

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("UPCOMING")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(WidgetTheme.inkSecondary)
                Spacer()
                Text(entry.date.formatted(.dateTime.weekday(.abbreviated).day()))
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(WidgetTheme.inkSecondary)
            }

            if !entry.hasLiveSnapshot {
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .foregroundStyle(WidgetTheme.badgeColor(for: "coral"))
                    Text("Open Struct to sync")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(WidgetTheme.inkPrimary)
                }
                Spacer()
            } else if upcoming.isEmpty {
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(WidgetTheme.badgeColor(for: "sage"))
                    Text("Clear for today")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(WidgetTheme.inkPrimary)
                }
                Spacer()
            } else {
                ForEach(upcoming.prefix(limit)) { item in
                    let color = WidgetTheme.badgeColor(for: item.colorToken)
                    HStack(spacing: 9) {
                        Circle()
                            .fill(color)
                            .frame(width: 26, height: 26)
                            .overlay {
                                Image(systemName: item.iconName)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white)
                            }

                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.title)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(WidgetTheme.inkPrimary)
                                .lineLimit(1)
                            if let start = item.startMinute {
                                Text("\(WidgetTheme.formatTime(minute: start)) · \(WidgetTheme.formatDuration(minutes: item.durationMinutes))")
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(WidgetTheme.inkSecondary)
                            }
                        }

                        Spacer(minLength: 2)

                        if family != .systemSmall {
                            Button(intent: ToggleWidgetTaskCompletionIntent(taskID: item.id)) {
                                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(color)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(color.opacity(0.14), in: .rect(cornerRadius: 12, style: .continuous))
                }
                Spacer(minLength: 0)
            }
        }
    }
}

struct SingleTaskWidget: Widget {
    let kind = "StructSingleTaskWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StructSnapshotProvider()) { entry in
            SingleTaskWidgetView(entry: entry)
                .containerBackground(WidgetTheme.paperCanvas, for: .widget)
        }
        .configurationDisplayName("Current Task")
        .description("Focus on the single task happening now or next.")
        .supportedFamilies([.systemSmall, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct SingleTaskWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StructTimelineEntry

    var body: some View {
        let nextItem = entry.snapshot.upcomingBlocks.first(where: { !$0.isCompleted })

        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: nextItem?.iconName ?? "checkmark")
                    .font(.system(size: 18, weight: .semibold))
            }
        case .accessoryInline:
            if let item = nextItem, let start = item.startMinute {
                Label("\(item.title) · \(WidgetTheme.formatTime(minute: start))", systemImage: item.iconName)
            } else {
                Label("Timeline Clear", systemImage: "checkmark.circle")
            }
        case .accessoryRectangular:
            if let item = nextItem {
                VStack(alignment: .leading, spacing: 2) {
                    Label(item.title, systemImage: item.iconName)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                    if let start = item.startMinute {
                        Text("\(WidgetTheme.formatTime(minute: start)) · \(WidgetTheme.formatDuration(minutes: item.durationMinutes))")
                            .font(.system(size: 12, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Label("All caught up", systemImage: "sparkles")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
            }
        default:
            if let item = nextItem {
                let color = WidgetTheme.badgeColor(for: item.colorToken)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Circle()
                            .fill(color)
                            .frame(width: 34, height: 34)
                            .overlay {
                                Image(systemName: item.iconName)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                        Spacer()
                        Button(intent: ToggleWidgetTaskCompletionIntent(taskID: item.id)) {
                            Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20))
                                .foregroundStyle(color)
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    Text(item.title)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(WidgetTheme.inkPrimary)
                        .lineLimit(2)

                    if let start = item.startMinute {
                        Text("\(WidgetTheme.formatTime(minute: start)) · \(WidgetTheme.formatDuration(minutes: item.durationMinutes))")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(color)
                    }
                }
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 24))
                        .foregroundStyle(WidgetTheme.badgeColor(for: "sage"))
                    Text("No upcoming blocks")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(WidgetTheme.inkSecondary)
                }
            }
        }
    }
}

struct InboxWidget: Widget {
    let kind = "StructInboxWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StructSnapshotProvider()) { entry in
            InboxWidgetView(entry: entry)
                .containerBackground(WidgetTheme.paperCanvas, for: .widget)
        }
        .configurationDisplayName("Inbox")
        .description("Quickly view and check off unscheduled Inbox tasks.")
        .supportedFamilies([.systemMedium])
    }
}

struct InboxWidgetView: View {
    let entry: StructTimelineEntry

    var body: some View {
        let items = entry.snapshot.inboxItems.filter { !$0.isCompleted }

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("INBOX", systemImage: "tray.fill")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(WidgetTheme.inkSecondary)
                Spacer()
                Text("\(items.count) open")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(WidgetTheme.inkSecondary)
            }

            if !entry.hasLiveSnapshot {
                Spacer()
                Text("Open Struct to sync Inbox")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(WidgetTheme.inkSecondary)
                Spacer()
            } else if items.isEmpty {
                Spacer()
                Text("Inbox is empty")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(WidgetTheme.inkSecondary)
                Spacer()
            } else {
                ForEach(items.prefix(3)) { item in
                    let color = WidgetTheme.badgeColor(for: item.colorToken)
                    HStack(spacing: 8) {
                        Image(systemName: item.iconName)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(color)
                        Text(item.title)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(WidgetTheme.inkPrimary)
                            .lineLimit(1)
                        Spacer()
                        Button(intent: ToggleWidgetTaskCompletionIntent(taskID: item.id)) {
                            Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 17))
                                .foregroundStyle(color)
                        }
                        .buttonStyle(.plain)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }
}
