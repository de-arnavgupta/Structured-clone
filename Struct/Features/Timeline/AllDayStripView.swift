import SwiftData
import SwiftUI

struct AllDayStripView: View {
    let date: Date
    let allDayTasks: [PlannerTask]
    let dragCoordinator: SpatialDragCoordinator
    let onTapTask: (PlannerTask) -> Void
    let onToggleComplete: (PlannerTask) -> Void
    let onDropComplete: ((ActiveDragPayload, DragDropTarget)) -> Void

    @Environment(\.colorScheme) private var colorScheme
    private var preferences: AppPreferences { .shared }

    var body: some View {
        let isDropTargeted = dragCoordinator.currentTarget == .allDay
        let accent = TaskColorStyle(token: preferences.defaultColorToken).badgeColor
        let dayKey = DayKeyFormatter.string(from: date)

        VStack(alignment: .leading, spacing: 6) {
            if !allDayTasks.isEmpty || isDropTargeted || dragCoordinator.isDragging {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Text("ALL-DAY")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(StructTheme.inkTertiary)
                            .padding(.trailing, 2)

                        ForEach(allDayTasks) { task in
                            let style = TaskColorStyle(token: task.colorToken)
                            let completed = task.isCompleted(on: dayKey)

                            HStack(spacing: 7) {
                                Image(systemName: task.iconName)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(style.badgeColor)

                                Text(task.title)
                                    .structText(.caption, weight: .semibold)
                                    .foregroundStyle(completed ? StructTheme.inkSecondary : StructTheme.inkPrimary)
                                    .strikethrough(completed, color: StructTheme.inkSecondary)
                                    .lineLimit(1)

                                Button {
                                    onToggleComplete(task)
                                } label: {
                                    Image(systemName: completed ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(completed ? style.badgeColor : StructTheme.inkTertiary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(
                                style.cardBackground(colorScheme: colorScheme, isCompleted: completed),
                                in: .capsule
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(style.cardBorder(colorScheme: colorScheme, isCompleted: completed), lineWidth: 1)
                            )
                            .onTapGesture {
                                onTapTask(task)
                            }
                            .gesture(
                                LongPressGesture(minimumDuration: 0.22)
                                    .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("plannerRoot")))
                                    .onChanged { value in
                                        if case .second(true, let drag) = value, let drag {
                                            if !dragCoordinator.isDragging {
                                                dragCoordinator.beginTaskDrag(task: task, at: drag.location)
                                            } else {
                                                dragCoordinator.updateDrag(to: drag.location, onSwitchDay: { _ in }, onOpenInbox: {})
                                            }
                                        }
                                    }
                                    .onEnded { value in
                                        if case .second(true, _) = value, let res = dragCoordinator.endDrag() {
                                            onDropComplete(res)
                                        } else {
                                            dragCoordinator.cancelDrag()
                                        }
                                    }
                            )
                        }

                        if isDropTargeted {
                            HStack(spacing: 5) {
                                Image(systemName: "plus.circle.dashed")
                                Text("Drop for All-Day")
                                    .structText(.caption, weight: .semibold)
                            }
                            .foregroundStyle(accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(accent.opacity(0.14), in: .capsule)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 6)
                }
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(isDropTargeted ? accent : Color.clear, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .padding(.horizontal, 12)
                )
            }
        }
        .frame(minHeight: (!allDayTasks.isEmpty || dragCoordinator.isDragging) ? 42 : 4)
        .animation(StructMotion.snappy, value: isDropTargeted)
        .animation(StructMotion.snappy, value: allDayTasks.count)
        .background {
            Color.clear.onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .named("plannerRoot"))
            } action: { newFrame in
                dragCoordinator.allDayZoneFrame = newFrame
            }
        }
    }
}
