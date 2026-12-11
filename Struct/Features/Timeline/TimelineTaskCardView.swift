import SwiftUI

struct TimelineTaskCardView: View {
    let block: TimelineRenderBlock
    let task: PlannerTask?
    let dayKey: String
    let density: TimelineDensityMode
    let isActiveNow: Bool
    let progress: Double
    let isBeingDragged: Bool
    var isCompactClusterItem: Bool = false
    var overrideHeight: CGFloat? = nil
    let onTapCard: () -> Void
    let onToggleComplete: () -> Void
    let onToggleSubtask: (TaskSubtask) -> Void
    let onStartFocus: () -> Void
    let onDragChanged: (CGPoint) -> Void
    let onDragEnded: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false
    @State private var measuredCardHeight: CGFloat = 0

    var body: some View {
        let style = TaskColorStyle(token: block.colorToken)
        let subtasks = task?.sortedSubtasks ?? []
        let clampedProgress = max(0.0, min(1.0, progress))
        let targetHeight = overrideHeight ?? block.height
        let pillHeight = isCompactClusterItem ? targetHeight : max(targetHeight, measuredCardHeight)

        HStack(alignment: .top, spacing: 0) {
            // Left Timestamp Column (hidden in Minimal mode and compact cluster columns)
            if density != .minimal && !isCompactClusterItem {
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

            // Vertical Spine + Elongated Progress Pill
            elongatedSpinePill(
                style: style,
                height: pillHeight,
                pillWidth: isCompactClusterItem ? 28 : 42,
                showSpineLine: !isCompactClusterItem,
                progress: clampedProgress
            )
            .frame(width: isCompactClusterItem ? 32 : 48, height: pillHeight)
            .padding(.trailing, isCompactClusterItem ? 6 : 8)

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

                            if block.isOverlapping && !block.isCompleted {
                                HStack(spacing: 3) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .font(.system(size: 9, weight: .bold))
                                    Text("Overlap")
                                }
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(StructTheme.liveIndicator)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(StructTheme.liveIndicator.opacity(0.14), in: .capsule)
                            }
                        }
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 6) {
                        if !isCompactClusterItem && !block.isCompleted && !block.isBookendAnchor && (isActiveNow || block.durationMinutes >= 20) {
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
                            let checkSize: CGFloat = isCompactClusterItem ? 22 : 26
                            ZStack {
                                Circle()
                                    .strokeBorder(
                                        block.isCompleted ? style.badgeColor : style.badgeColor.opacity(0.65),
                                        lineWidth: 2
                                    )
                                    .background(
                                        Circle().fill(block.isCompleted ? style.badgeColor : Color.clear)
                                    )
                                    .frame(width: checkSize, height: checkSize)

                                if block.isCompleted {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: isCompactClusterItem ? 10 : 12, weight: .bold))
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
                if !isCompactClusterItem && !subtasks.isEmpty && density != .minimal {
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
            .padding(.horizontal, isCompactClusterItem ? 10 : 14)
            .padding(.vertical, isCompactClusterItem ? 8 : 12)
            .frame(
                maxWidth: .infinity,
                minHeight: targetHeight,
                maxHeight: isCompactClusterItem ? targetHeight : nil,
                alignment: .topLeading
            )
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { newHeight in
                if abs(measuredCardHeight - newHeight) > 0.5 {
                    measuredCardHeight = newHeight
                }
            }
            .background {
                ZStack(alignment: .top) {
                    style.cardBackground(colorScheme: colorScheme, isCompleted: block.isCompleted)

                    if clampedProgress > 0 && clampedProgress < 1 && !block.isCompleted {
                        GeometryReader { geo in
                            let elapsedHeight = geo.size.height * clampedProgress
                            VStack(spacing: 0) {
                                Rectangle()
                                    .fill(style.badgeColor.opacity(colorScheme == .dark ? 0.14 : 0.10))
                                    .frame(height: elapsedHeight)
                                Rectangle()
                                    .fill(style.badgeColor.opacity(0.26))
                                    .frame(height: 1)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
                .clipShape(.rect(cornerRadius: StructTheme.cardCornerRadius, style: .continuous))
            }
            .overlay(
                RoundedRectangle(cornerRadius: StructTheme.cardCornerRadius, style: .continuous)
                    .strokeBorder(
                        isActiveNow
                            ? style.badgeColor.opacity(0.65)
                            : (block.isOverlapping && !block.isCompleted
                                ? StructTheme.liveIndicator.opacity(0.45)
                                : style.cardBorder(colorScheme: colorScheme, isCompleted: block.isCompleted)),
                        lineWidth: isActiveNow ? 1.5 : (block.isOverlapping && !block.isCompleted ? 1.25 : 1)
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
        .padding(.trailing, isCompactClusterItem ? 0 : 16)
        .padding(.leading, isCompactClusterItem ? 0 : (density == .minimal ? 10 : 8))
    }

    @ViewBuilder
    private func elongatedSpinePill(
        style: TaskColorStyle,
        height: CGFloat,
        pillWidth: CGFloat,
        showSpineLine: Bool,
        progress: Double
    ) -> some View {
        let trackOpacity: Double = colorScheme == .dark ? 0.26 : 0.18
        let filledColor = style.badgeColor.opacity(block.isCompleted ? 0.68 : 1.0)
        let symbolSize: CGFloat = pillWidth < 34 ? 13 : (height >= 96 ? 18 : 16)

        ZStack {
            if showSpineLine {
                Rectangle()
                    .fill(StructTheme.spineLine)
                    .frame(width: 2, height: height)
            }

            GeometryReader { geo in
                let filledHeight = geo.size.height * progress

                ZStack {
                    // Opaque canvas mask so the vertical spine doesn't bleed inside translucent pills
                    Capsule()
                        .fill(StructTheme.paperCanvas)

                    // Remaining / unfilled track
                    Capsule()
                        .fill(style.badgeColor.opacity(block.isCompleted ? trackOpacity * 0.7 : trackOpacity))

                    // Top-down proportional elapsed fill
                    VStack(spacing: 0) {
                        Rectangle()
                            .fill(filledColor)
                            .frame(height: filledHeight)
                        Spacer(minLength: 0)
                    }

                    // Crisp boundary highlight during an active interval
                    if progress > 0.02 && progress < 0.98 && !block.isCompleted {
                        VStack(spacing: 0) {
                            Spacer()
                                .frame(height: max(0, filledHeight - 1))
                            Rectangle()
                                .fill(Color.white.opacity(0.65))
                                .frame(height: 1.5)
                            Spacer(minLength: 0)
                        }
                    }

                    // Dual-contrast centered SF Symbol (adapts seamlessly across fill line)
                    Image(systemName: block.iconName)
                        .font(.system(size: symbolSize, weight: .semibold))
                        .foregroundStyle(block.isCompleted ? .white : style.badgeColor)

                    Image(systemName: block.iconName)
                        .font(.system(size: symbolSize, weight: .semibold))
                        .foregroundStyle(.white)
                        .mask(alignment: .top) {
                            Rectangle()
                                .frame(height: filledHeight)
                        }
                }
                .clipShape(.capsule)
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isActiveNow && !block.isCompleted
                                ? style.badgeColor.opacity(0.85)
                                : style.badgeColor.opacity(colorScheme == .dark ? 0.42 : 0.32),
                            lineWidth: isActiveNow && !block.isCompleted ? 1.5 : 1
                        )
                )
                .shadow(
                    color: style.badgeColor.opacity(isActiveNow && !block.isCompleted ? 0.26 : 0.14),
                    radius: isActiveNow && !block.isCompleted ? 8 : 3,
                    y: 2
                )
                .animation(reduceMotion ? .none : .smooth(duration: 0.45), value: progress)
            }
            .frame(width: pillWidth, height: height)
        }
    }
}
