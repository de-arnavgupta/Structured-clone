import SwiftUI

struct OnboardingMiniTimelinePreview: View {
    let wakeMinute: Int
    let sleepMinute: Int
    let accentToken: String

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let accentStyle = TaskColorStyle(token: accentToken)
        let freeMinutes = max(60, sleepMinute - wakeMinute - 60)

        VStack(alignment: .leading, spacing: 10) {
            previewAnchorRow(
                time: DayKeyFormatter.formatTime(minuteOfDay: wakeMinute),
                title: "Rise & Shine",
                symbol: "sun.max.fill",
                token: TaskPaletteColor.butter.rawValue
            )

            HStack(spacing: 12) {
                Text("")
                    .frame(width: 48)
                ZStack {
                    Rectangle()
                        .fill(StructTheme.spineLine)
                        .frame(width: 2, height: 52)
                }
                .frame(width: 34)

                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(accentStyle.badgeColor)
                    Text("\(DayKeyFormatter.formatDuration(minutes: freeMinutes)) open space")
                        .structText(.subheadline, weight: .medium)
                        .foregroundStyle(StructTheme.inkSecondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    accentStyle.cardBackground(colorScheme: colorScheme, isCompleted: false),
                    in: .capsule
                )
            }

            previewAnchorRow(
                time: DayKeyFormatter.formatTime(minuteOfDay: sleepMinute),
                title: "Wind Down",
                symbol: "moon.stars.fill",
                token: TaskPaletteColor.lavender.rawValue
            )
        }
        .padding(18)
        .background(
            StructTheme.elevatedSurface,
            in: .rect(cornerRadius: 24, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(StructTheme.spineLine.opacity(0.8), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.25 : 0.05), radius: 16, y: 6)
    }

    private func previewAnchorRow(time: String, title: String, symbol: String, token: String) -> some View {
        let style = TaskColorStyle(token: token)
        return HStack(spacing: 12) {
            Text(time)
                .structText(.caption, weight: .medium, monospacedDigits: true)
                .foregroundStyle(StructTheme.inkSecondary)
                .frame(width: 48, alignment: .trailing)

            ZStack {
                Circle()
                    .fill(style.badgeColor)
                    .frame(width: 34, height: 34)
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
            }

            HStack {
                Text(title)
                    .structText(.subheadline, weight: .semibold)
                    .foregroundStyle(StructTheme.inkPrimary)
                Spacer()
                Text("30m")
                    .structText(.caption, weight: .medium, monospacedDigits: true)
                    .foregroundStyle(StructTheme.inkSecondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(
                style.cardBackground(colorScheme: colorScheme, isCompleted: false),
                in: .rect(cornerRadius: 16, style: .continuous)
            )
        }
    }
}
