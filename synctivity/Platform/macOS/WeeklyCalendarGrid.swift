#if os(macOS)
import SwiftUI

struct WeeklyCalendarGrid: View {
    @Environment(\.calendar) private var calendar

    let days: [Date]
    let events: [CalendarEvent]
    let today: Date

    private let firstHour = 8
    private let lastHour = 20
    private let timeGutter: CGFloat = 56
    private let minimumDayWidth: CGFloat = 96
    private let hourHeight: CGFloat = 58

    private var gridHeight: CGFloat {
        CGFloat(lastHour - firstHour) * hourHeight
    }

    var body: some View {
        GeometryReader { viewport in
            let width = max(viewport.size.width, timeGutter + CGFloat(days.count) * minimumDayWidth)
            let dayWidth = (width - timeGutter) / CGFloat(max(days.count, 1))
            ScrollView([.horizontal, .vertical]) {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        Color.clear.frame(width: timeGutter)
                        ForEach(days, id: \.self) { day in
                            CalendarDayHeader(day: day, isToday: calendar.isDate(day, inSameDayAs: today))
                                .frame(width: dayWidth)
                        }
                    }
                    .frame(height: 30)
                    HStack(alignment: .top, spacing: 0) {
                        hourLabels
                        ZStack(alignment: .topLeading) {
                            hourRules
                            HStack(spacing: 0) {
                                ForEach(days, id: \.self) { day in
                                    dayColumn(day)
                                        .frame(width: dayWidth)
                                }
                            }
                            TimelineView(.everyMinute) { context in
                                currentTimeMarker(at: context.date)
                            }
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                        }
                        .frame(height: gridHeight, alignment: .top)
                    }
                    .padding(.bottom, CalendarDesign.Space.section)
                }
                .frame(width: width)
            }
        }
    }

    private var hourLabels: some View {
        ZStack(alignment: .topTrailing) {
            ForEach(firstHour...lastHour, id: \.self) { hour in
                if let day = days.first,
                   let time = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) {
                    Text(time, format: .dateTime.hour())
                        .font(.system(size: 10))
                        .foregroundStyle(CalendarDesign.secondaryText)
                        .padding(.trailing, CalendarDesign.Space.small)
                        .offset(y: CGFloat(hour - firstHour) * hourHeight - 6)
                }
            }
        }
        .frame(width: timeGutter, height: gridHeight, alignment: .topTrailing)
        .accessibilityHidden(true)
    }

    private var hourRules: some View {
        ZStack(alignment: .top) {
            ForEach(firstHour...lastHour, id: \.self) { hour in
                Rectangle()
                    .fill(CalendarDesign.rule)
                    .frame(height: 1)
                    .offset(y: CGFloat(hour - firstHour) * hourHeight)
            }
        }
        .accessibilityHidden(true)
    }

    private func dayColumn(_ day: Date) -> some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(CalendarDesign.rule)
                .frame(width: 1)
                .accessibilityHidden(true)

            ForEach(events.filter { calendar.isDate($0.start, inSameDayAs: day) }) { event in
                let start = verticalOffset(for: event.start)
                let end = min(verticalOffset(for: event.end), gridHeight)
                // The sample events occupy distinct slots within the displayed hours.
                if start >= 0, end > start {
                    CalendarEventView(event: event)
                        .frame(height: end - start, alignment: .top)
                        .padding(.horizontal, 7)
                        .offset(y: start)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func currentTimeMarker(at date: Date) -> some View {
        let offset = verticalOffset(for: date)
        if days.contains(where: { calendar.isDate($0, inSameDayAs: date) }),
           offset >= 0, offset < gridHeight {
            Rectangle()
                .fill(Color.accentColor)
                .frame(height: 1.5)
                .overlay(alignment: .leading) {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 8, height: 8)
                        .offset(x: -4)
                }
                .offset(y: offset)
        }
    }

    private func verticalOffset(for date: Date) -> CGFloat {
        let time = calendar.dateComponents([.hour, .minute], from: date)
        return (CGFloat((time.hour ?? firstHour) - firstHour) + CGFloat(time.minute ?? 0) / 60) * hourHeight
    }
}

private struct CalendarDayHeader: View {
    let day: Date
    let isToday: Bool

    var body: some View {
        Text(day, format: .dateTime.weekday(.abbreviated).day())
            .font(CalendarDesign.TypeScale.context.weight(isToday ? .semibold : .regular))
            .foregroundStyle(isToday ? Color.accentColor : CalendarDesign.text)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text(day, format: .dateTime.weekday(.wide).month(.wide).day()))
            .accessibilityAddTraits(.isHeader)
    }
}

private struct CalendarEventView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var isInspecting = false

    let event: CalendarEvent

    var body: some View {
        Button {
            isInspecting.toggle()
        } label: {
            VStack(alignment: .leading, spacing: CalendarDesign.Space.xs) {
                Text(event.title)
                    .font(CalendarDesign.TypeScale.eventTitle)
                    .lineLimit(2)
                    .layoutPriority(1)
                Text(event.start..<event.end, format: Date.IntervalFormatStyle(date: .omitted, time: .shortened))
                    .font(CalendarDesign.TypeScale.context)
                    .foregroundStyle(CalendarDesign.secondaryText)
                    .lineLimit(1)
            }
            .padding(.leading, CalendarDesign.Space.medium)
            .padding(.trailing, CalendarDesign.Space.xs)
            .padding(.vertical, CalendarDesign.Space.small)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(event.category.eventSurface(in: colorScheme))
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(event.category.eventStripe)
                    .frame(width: CalendarDesign.Space.xs)
            }
            .clipShape(.rect(cornerRadius: CalendarDesign.Radius.event))
            .overlay {
                if isInspecting {
                    RoundedRectangle(cornerRadius: CalendarDesign.Radius.event)
                        .strokeBorder(Color.accentColor, lineWidth: 2)
                }
            }
            .contentShape(.rect(cornerRadius: CalendarDesign.Radius.event))
        }
        .buttonStyle(.plain)
        .help(event.title)
        .accessibilityAddTraits(isInspecting ? .isSelected : [])
        .popover(isPresented: $isInspecting, arrowEdge: .trailing) {
            EventInformation(event: event)
                .frame(minWidth: 220, alignment: .leading)
                .padding(CalendarDesign.Space.standard)
        }
    }
}
#endif
