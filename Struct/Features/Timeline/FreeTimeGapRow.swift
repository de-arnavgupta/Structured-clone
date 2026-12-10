import SwiftUI

struct FreeTimeGapRow: View {
    let gap: FreeTimeGap
    let density: TimelineDensityMode
    let accentColor: Color
    let onTapGap: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isPressed = false

    var body: some View {
        HStack(spacing: 0) {
            if density != .minimal {
                Spacer().frame(width: 60)
            }

            // Dashed vertical spine across free time
            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: 24, y: 0))
                    path.addLine(to: CGPoint(x: 24, y: gap.height))
                }
                .stroke(
                    StructTheme.spineLine,
                    style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 5])
                )
            }
            .frame(width: 48, height: gap.height)
            .padding(.trailing, 8)

            if density == .full {
                Button {
                    AudioHapticEngine.shared.playSelectionTick()
                    onTapGap()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(accentColor)

                        Text("\(DayKeyFormatter.formatDuration(minutes: gap.durationMinutes)) free")
                            .structText(.caption, weight: .medium, monospacedDigits: true)
                            .foregroundStyle(StructTheme.inkSecondary)

                        Spacer()

                        Text(DayKeyFormatter.formatTime(minuteOfDay: gap.startMinute))
                            .structText(.caption2, weight: .regular, monospacedDigits: true)
                            .foregroundStyle(StructTheme.inkTertiary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        StructTheme.secondarySurface.opacity(colorScheme == .dark ? 0.72 : 0.8),
                        in: .capsule
                    )
                    .scaleEffect(isPressed ? 0.97 : 1.0)
                }
                .buttonStyle(.plain)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in isPressed = true }
                        .onEnded { _ in isPressed = false }
                )
                .accessibilityLabel("Schedule task in \(DayKeyFormatter.formatDuration(minutes: gap.durationMinutes)) free time starting at \(DayKeyFormatter.formatTime(minuteOfDay: gap.startMinute))")
            } else {
                Spacer()
            }
        }
        .frame(height: gap.height)
        .padding(.trailing, 16)
        .padding(.leading, density == .minimal ? 10 : 8)
    }
}
