import SwiftUI

struct TimelineTaskCardView: View {
    let block: TimelineRenderBlock
    let task: PlannerTask?
    let dayKey: String
    let density: TimelineDensityMode
    let isActiveNow: Bool
    let isBeingDragged: Bool
    let onTapCard: () -> Void
    let onToggleComplete: () -> Void
    let onToggleSubtask: (TaskSubtask) -> Void
    let onStartFocus: () -> Void
    let onDragChanged: (CGPoint) -> Void
    let onDragEnded: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false

    var body: some View {
        let style = TaskColorStyle(token: block.colorToken)
        let subtasks = task?.sortedSubtasks ?? []

        HStack(alignment: .top, spacing: 0) {
            // Left Timestamp Column (hidden in Minimal mode)
            if density != .minimal {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(DayKeyFormatter.formatTime(minuteOfDay: block.startMinute))
                        .structText(.caption, weight: isActiveNow ? .bold : .medium, monospacedDigits: true)
                        .foregroundStyle(isActiveNow ? StructTheme.liveIndicator : StructTheme.inkSecondary)

                    if block.durationMinutes >= 45 {
                        Text(DayKeyFormatter.formatDuration(minutes: block.durationMinutes))
                            .structText(.caption2, weight: .regular, monospacedDigits: true)
                            .foregroundStyle(StructTheme.inkTertiary)
                    }
                }
                .frame(width: 52, alignment: .trailing)
                .padding(.top, 14)
                .padding(.trailing, 8)
            }

            // Vertical Spine + Circular Icon Node
            ZStack(alignment: .top) {
                Rectangle()
                    .fill(StructTheme.spineLine)
                    .frame(width: 2)
                    .frame(maxHeight: .infinity)

                ZStack {
                    Circle()
                        .fill(style.badgeColor)
                        .frame(width: 40, height: 40)
                        .shadow(color: style.badgeColor.opacity(0.28), radius: isActiveNow ? 8 : 3, y: 2)

                    if isActiveNow && !block.isCompleted {
                        Circle()
                            .strokeBorder(StructTheme.liveIndicator, lineWidth: 2.5)
                            .frame(width: 46, height: 46)
                    }

                    Image(systemName: block.iconName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .padding(.top, 10)
            }
            .frame(width: 48)
            .padding(.trailing, 8)

            // Squircle Task Card
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(block.title)
                                .structText(.body, weight: .semibold)
                                .foregroundStyle(block.isCompleted ? StructTheme.inkSecondary : StructTheme.inkPrimary)
                                .overlay(alignment: .leading) {
                                    GeometryReader { geo in
                                        Rectangle()
                                            .fill(StructTheme.inkSecondary)
                                            .frame(height: 1.6)
                                            .frame(width: block.isCompleted ? geo.size.width : 0)
                                            .offset(y: geo.size.height * 0.52)
                                            .animation(reduceMotion ? .none : StructMotion.snappy, value: block.isCompleted)
                                    }
                                }
                                .lineLimit(2)

                            if block.isExternal {
                                Image(systemName: "calendar.badge.clock")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(StructTheme.inkSecondary)
                            }
                        }

                        HStack(spacing: 8) {
                            Text("\(DayKeyFormatter.formatTime(minuteOfDay: block.startMinute)) – \(DayKeyFormatter.formatTime(minuteOfDay: block.endMinute))")
                                .structText(.caption, weight: .medium, monospacedDigits: true)
                                .foregroundStyle(StructTheme.inkSecondary)

                            if block.energyImpact != .neutral {
                                HStack(spacing: 2) {
                                    Text(block.energyPoints > 0 ? "-\(block.energyPoints)" : "+\(abs(block.energyPoints))")
                                    Image(systemName: "bolt.fill")
                                        .font(.system(size: 9, weight: .bold))
                                }
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(block.energyPoints > 0 ? StructTheme.liveIndicator : StructTheme.energyRecharge)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    (block.energyPoints > 0 ? StructTheme.liveIndicator : StructTheme.energyRecharge).opacity(0.14),
                                    in: .capsule
                                )
                            }
                        }
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 8) {
                        if !block.isCompleted && !block.isBookendAnchor && (isActiveNow || block.durationMinutes >= 20) {
                            Button {
                                AudioHapticEngine.shared.playSelectionTick()
                                onStartFocus()
                            } label: {
                                Image(systemName: "timer")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(style.badgeColor)
                                    .frame(width: 28, height: 28)
                                    .background(style.badgeColor.opacity(0.14), in: .circle)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Focus on \(block.title)")
                        }

                        Button {
                            onToggleComplete()
                        } label: {
                            ZStack {
                                Circle()
                                    .strokeBorder(
                                        block.isCompleted ? style.badgeColor : style.badgeColor.opacity(0.65),
                                        lineWidth: 2
                                    )
                                    .background(
                                        Circle().fill(block.isCompleted ? style.badgeColor : Color.clear)
                                    )
                                    .frame(width: 26, height: 26)

                                if block.isCompleted {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.white)
                                        .transition(.scale.combined(with: .opacity))
                                }
                            }
                            .scaleEffect(block.isCompleted ? 1.0 : 0.96)
                            .animation(reduceMotion ? .none : StructMotion.bouncy, value: block.isCompleted)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(block.isCompleted ? "Mark \(block.title) incomplete" : "Mark \(block.title) complete")
                    }
                }

                // Inline Subtasks (Structured v4.4 signature feature)
                if !subtasks.isEmpty && density != .minimal {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(subtasks.prefix(4)) { sub in
                            Button {
                                AudioHapticEngine.shared.playSubtaskToggleFeedback()
                                onToggleSubtask(sub)
                            } label: {
                                HStack(spacing: 7) {
                                    Image(systemName: sub.isCompleted ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(sub.isCompleted ? style.badgeColor : StructTheme.inkTertiary)
                                    Text(sub.title)
                                        .structText(.caption, weight: .medium)
                                        .foregroundStyle(sub.isCompleted ? StructTheme.inkTertiary : StructTheme.inkPrimary)
                                        .strikethrough(sub.isCompleted, color: StructTheme.inkTertiary)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 2)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: block.height, alignment: .topLeading)
            .background(
                style.cardBackground(colorScheme: colorScheme, isCompleted: block.isCompleted),
                in: .rect(cornerRadius: StructTheme.cardCornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: StructTheme.cardCornerRadius, style: .continuous)
                    .strokeBorder(
                        isActiveNow ? style.badgeColor.opacity(0.65) : style.cardBorder(colorScheme: colorScheme, isCompleted: block.isCompleted),
                        lineWidth: isActiveNow ? 1.5 : 1
                    )
            )
            .opacity(isBeingDragged ? 0.28 : (block.isCompleted ? 0.65 : 1.0))
            .scaleEffect(isPressed ? 0.985 : 1.0)
            .animation(StructMotion.crispTap, value: isPressed)
            .onTapGesture {
                onTapCard()
            }
            .gesture(
                LongPressGesture(minimumDuration: 0.22)
                    .onChanged { pressing in
                        isPressed = pressing
                    }
                    .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("plannerRoot")))
                    .onChanged { value in
                        isPressed = false
                        if case .second(true, let drag) = value, let drag {
                            onDragChanged(drag.location)
                        }
                    }
                    .onEnded { value in
                        isPressed = false
                        if case .second(true, _) = value {
                            onDragEnded()
                        }
                    }
            )
            .accessibilityElement(children: .contain)
            .accessibilityHint("Tap to edit, or long-press and drag to reschedule or delete.")
        }
        .padding(.trailing, 16)
        .padding(.leading, density == .minimal ? 10 : 8)
    }
}
