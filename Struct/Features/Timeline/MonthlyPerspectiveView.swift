import SwiftUI

struct MonthlyPerspectiveView: View {
    let anchorDate: Date
    let allTasks: [PlannerTask]
    let onSelectDay: (Date) -> Void

    @State private var displayedMonthOffset = 0
    private var calendar: Calendar { .current }
    private var preferences: AppPreferences { .shared }

    var body: some View {
        let targetMonth = calendar.date(byAdding: .month, value: displayedMonthOffset, to: anchorDate) ?? anchorDate
        let monthInterval = calendar.dateInterval(of: .month, for: targetMonth)
        let firstOfMonth = monthInterval?.start ?? targetMonth
        let daysInMonth = calendar.range(of: .day, in: .month, for: firstOfMonth)?.count ?? 30
        let firstWeekday = (calendar.component(.weekday, from: firstOfMonth) - calendar.firstWeekday + 7) % 7
        let accent = TaskColorStyle(token: preferences.defaultColorToken).badgeColor

        ScrollView {
            VStack(spacing: 16) {
                HStack {
                    Button {
                        AudioHapticEngine.shared.playSelectionTick()
                        displayedMonthOffset -= 1
                    } label: {
                        Image(systemName: "chevron.left")
                            .frame(width: 34, height: 34)
                            .background(StructTheme.secondarySurface, in: .circle)
                    }

                    Spacer()

                    Text(firstOfMonth.formatted(.dateTime.month(.wide).year()))
                        .structText(.title3, weight: .bold)
                        .foregroundStyle(StructTheme.inkPrimary)

                    Spacer()

                    Button {
                        AudioHapticEngine.shared.playSelectionTick()
                        displayedMonthOffset += 1
                    } label: {
                        Image(systemName: "chevron.right")
                            .frame(width: 34, height: 34)
                            .background(StructTheme.secondarySurface, in: .circle)
                    }
                }
                .padding(.horizontal, 6)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 10) {
                    ForEach(calendar.veryShortWeekdaySymbols, id: \.self) { symbol in
                        Text(symbol.uppercased())
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(StructTheme.inkSecondary)
                    }

                    ForEach(0..<firstWeekday, id: \.self) { _ in
                        Color.clear.frame(height: 52)
                    }

                    ForEach(1...daysInMonth, id: \.self) { dayNumber in
                        if let dayDate = calendar.date(byAdding: .day, value: dayNumber - 1, to: firstOfMonth) {
                            let isSelected = calendar.isDate(dayDate, inSameDayAs: anchorDate)
                            let isToday = calendar.isDateInToday(dayDate)
                            let dots = dotColors(for: dayDate)

                            Button {
                                onSelectDay(dayDate)
                            } label: {
                                VStack(spacing: 4) {
                                    Text("\(dayNumber)")
                                        .structText(.subheadline, weight: isSelected || isToday ? .bold : .medium, monospacedDigits: true)
                                        .foregroundStyle(isSelected ? .white : (isToday ? accent : StructTheme.inkPrimary))

                                    HStack(spacing: 2) {
                                        ForEach(Array(dots.prefix(3).enumerated()), id: \.offset) { _, color in
                                            Circle()
                                                .fill(isSelected ? Color.white.opacity(0.85) : color)
                                                .frame(width: 4, height: 4)
                                        }
                                    }
                                    .frame(height: 5)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(
                                    isSelected ? accent : StructTheme.elevatedSurface,
                                    in: .rect(cornerRadius: 14, style: .continuous)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(14)
                .background(StructTheme.elevatedSurface.opacity(0.55), in: .rect(cornerRadius: 22, style: .continuous))
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 110)
        }
    }

    private func dotColors(for date: Date) -> [Color] {
        let items = allTasks.filter { !$0.isBookendAnchor && $0.occurs(on: date, calendar: calendar) }
        var seen: [String] = []
        for item in items where !seen.contains(item.colorToken) {
            seen.append(item.colorToken)
        }
        return seen.map { TaskColorStyle(token: $0).badgeColor }
    }
}
