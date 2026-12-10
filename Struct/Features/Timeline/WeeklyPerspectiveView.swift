import SwiftUI

struct WeeklyPerspectiveView: View {
    let anchorDate: Date
    let allTasks: [PlannerTask]
    let onSelectDay: (Date) -> Void

    @Environment(\.colorScheme) private var colorScheme
    private var calendar: Calendar { .current }

    var body: some View {
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: anchorDate)?.start ?? calendar.startOfDay(for: anchorDate)
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekStart) }

        ScrollView {
            VStack(spacing: 12) {
                ForEach(days, id: \.self) { day in
                    let dayKey = DayKeyFormatter.string(from: day, calendar: calendar)
                    let isToday = calendar.isDateInToday(day)
                    let blocks = TimelineLayoutEngine.dayBlocks(from: allTasks, on: day, calendar: calendar)
                        .filter { !$0.isBookendAnchor }

                    Button {
                        onSelectDay(day)
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                                    .structText(.headline, weight: .bold)
                                    .foregroundStyle(isToday ? StructTheme.liveIndicator : StructTheme.inkPrimary)
                                Spacer()
                                Text("\(blocks.count) blocks")
                                    .structText(.caption, weight: .semibold, monospacedDigits: true)
                                    .foregroundStyle(StructTheme.inkSecondary)
                            }

                            if blocks.isEmpty {
                                Text("Open day — tap to plan")
                                    .structText(.caption)
                                    .foregroundStyle(StructTheme.inkTertiary)
                            } else {
                                FlowTagsView(blocks: blocks, dayKey: dayKey, colorScheme: colorScheme)
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(isToday ? StructTheme.liveIndicator.opacity(0.45) : StructTheme.spineLine.opacity(0.7), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 110)
        }
    }
}

private struct FlowTagsView: View {
    let blocks: [TimelineRenderBlock]
    let dayKey: String
    let colorScheme: ColorScheme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(blocks) { block in
                    let style = TaskColorStyle(token: block.colorToken)
                    HStack(spacing: 6) {
                        Image(systemName: block.iconName)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(style.badgeColor)
                        Text(block.title)
                            .structText(.caption, weight: .semibold)
                            .foregroundStyle(StructTheme.inkPrimary)
                            .strikethrough(block.isCompleted, color: StructTheme.inkSecondary)
                        Text(DayKeyFormatter.formatTime(minuteOfDay: block.startMinute))
                            .structText(.caption2, monospacedDigits: true)
                            .foregroundStyle(StructTheme.inkSecondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        style.cardBackground(colorScheme: colorScheme, isCompleted: block.isCompleted),
                        in: .capsule
                    )
                }
            }
        }
    }
}
