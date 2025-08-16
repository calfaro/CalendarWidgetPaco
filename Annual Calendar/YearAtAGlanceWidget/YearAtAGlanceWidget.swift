import WidgetKit
import SwiftUI

// MARK: - Timeline

struct YearEntry: TimelineEntry {
    let date: Date
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> YearEntry { YearEntry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (YearEntry) -> Void) {
        completion(YearEntry(date: Date()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<YearEntry>) -> Void) {
        // Update at midnight
        let now = Date()
        let cal = Calendar.current
        let next = cal.nextDate(after: now, matching: DateComponents(hour: 0, minute: 1), matchingPolicy: .nextTimePreservingSmallerComponents) ?? now.addingTimeInterval(3600*6)
        completion(Timeline(entries: [YearEntry(date: now)], policy: .after(next)))
    }
}

// MARK: - Views

struct YearWidgetEntryView: View {
    let entry: YearEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemLarge:
            YearGridView(referenceDate: entry.date)
                .padding(8)
                .background(Color.clear)
        case .systemMedium, .systemSmall:
            // Fallback: show current quarter so it’s still useful
            QuarterGridView(referenceDate: entry.date)
                .padding(8)
        default:
            YearGridView(referenceDate: entry.date)
                .padding(8)
        }
    }
}

// 3×4 months (full year)
struct YearGridView: View {
    let referenceDate: Date
    private let cal = Calendar.current

    var months: [Date] {
        let y = cal.component(.year, from: referenceDate)
        return (1...12).compactMap { m in
            cal.date(from: DateComponents(year: y, month: m, day: 1))
        }
    }

    var body: some View {
        let cols = Array(repeating: GridItem(.flexible(minimum: 10), spacing: 6), count: 3)
        LazyVGrid(columns: cols, spacing: 6) {
            ForEach(months, id: \.self) { monthStart in
                MonthMiniView(monthStart: monthStart, today: referenceDate)
                    .padding(4)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(monthStart.isSameMonth(as: referenceDate, cal: cal) ? Color.secondary : Color .clear, lineWidth: 1)
                    )
            }
        }
    }
}

// Fallback for medium/small: show the current quarter (2×2)
struct QuarterGridView: View {
    let referenceDate: Date
    private let cal = Calendar.current

    var months: [Date] {
        let y = cal.component(.year, from: referenceDate)
        let q = (cal.component(.month, from: referenceDate) - 1) / 3
        let startM = q*3 + 1
        return (startM..<(startM+3)).compactMap { m in
            cal.date(from: DateComponents(year: y, month: m, day: 1))
        }
    }

    var body: some View {
        let cols = Array(repeating: GridItem(.flexible(minimum: 10), spacing: 10), count: 3)
        LazyVGrid(columns: cols, spacing: 10) {
            ForEach(months, id: \.self) { monthStart in
                MonthMiniView(monthStart: monthStart, today: referenceDate)
            }
        }
    }
}

// One tiny month (weekday row + compact grid)
struct MonthMiniView: View {
    let monthStart: Date
    let today: Date
    private let cal = Calendar.current
    @Environment(\.locale) var locale

    var body: some View {
        VStack(spacing: 3) {
            // Month label (e.g., “AUG”)
            Text(monthAbbrev(monthStart))
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .lineLimit(1)

            // Weekday headers (S M T W T F S), locale-aware first weekday
            WeekdayHeader(firstWeekday: cal.firstWeekday, symbols: cal.shortWeekdaySymbols(locale: locale))
                .font(.system(size: 7, weight: .medium, design: .monospaced))

            // Days grid
            DaysGrid(monthStart: monthStart, today: today, cal: cal)
        }
    }

    private func monthAbbrev(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.setLocalizedDateFormatFromTemplate("MMM")
        return f.string(from: d).uppercased()
    }
}

struct WeekdayHeader: View {
    let firstWeekday: Int // 1=Sunday (US), 2=Monday (EU) … per Calendar
    let symbols: [String]

    var ordered: [String] {
        let idx = (firstWeekday - 1) % 7
        return Array(symbols[idx...] + symbols[..<idx])
    }

    var body: some View {
        HStack(spacing: 1) {
            ForEach(ordered, id: \.self) { s in
                Text(String(s.prefix(1))) // single-letter
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

struct DaysGrid: View {
    let monthStart: Date
    let today: Date
    let cal: Calendar

    var model: (leading: Int, days: Int) {
        let range = cal.range(of: .day, in: .month, for: monthStart) ?? 1..<29
        let daysInMonth = range.count
        let weekdayOfFirst = cal.component(.weekday, from: monthStart) // 1..7, relative to US calendar base
        // Normalize to calendar’s firstWeekday
        let shift = (7 + weekdayOfFirst - cal.firstWeekday) % 7
        return (leading: shift, days: daysInMonth)
    }

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(minimum: 8), spacing: 1), count: 7)
        LazyVGrid(columns: columns, spacing: 1) {
            // Leading blanks
            ForEach(0..<model.leading, id: \.self) { _ in Text(" ").frame(maxWidth: .infinity) }

            // Days
            ForEach(1...model.days, id: \.self) { day in
                let date = cal.date(byAdding: .day, value: day - 1, to: monthStart)!
                let isToday = cal.isDate(date, inSameDayAs: today)

                Text("\(day)")
                    .font(.system(size: 8, weight: isToday ? .bold : .regular, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 1)
                    .background(
                        Group {
                            if isToday {
                                Capsule().fill(Color.primary.opacity(0.12))
                            } else { Color.clear }
                        }
                    )
                    .clipShape(Capsule())
            }
        }
    }
}

// Utilities
fileprivate extension Date {
    func isSameMonth(as other: Date, cal: Calendar) -> Bool {
        cal.component(.year, from: self) == cal.component(.year, from: other) &&
        cal.component(.month, from: self) == cal.component(.month, from: other)
    }
}

fileprivate extension Calendar {
    func shortWeekdaySymbols(locale: Locale) -> [String] {
        let f = DateFormatter()
        f.locale = locale
        return f.shortWeekdaySymbols
    }
}

// MARK: - Widget

@main
struct YearAtAGlanceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YearAtAGlanceWidget", provider: Provider()) { entry in
            YearWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Year at a Glance")
        .description("Tiny 12-month calendar in a large widget.")
        .supportedFamilies([.systemLarge])
    }
}
