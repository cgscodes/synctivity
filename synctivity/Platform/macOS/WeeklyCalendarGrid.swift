#if os(macOS)
import SwiftUI

struct WeeklyCalendarGrid: View {
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @State private var verticalPosition = ScrollPosition()

    let days: [Date]
    let events: [CalendarEvent]
    let assignments: [AcademicAssignment]
    let visibleCategories: Set<CalendarCategory>
    @Binding var selectedDate: Date
    let engine: CalendarEngine
    let todayScrollRequest: Int
    let onEdit: (CalendarEngine.DayEvent) -> Void
    let onSelectAssignment: (AcademicAssignment) -> Void

    private let visibleHours = CalendarEngine.Hours.fullDay
    private let timeGutter: CGFloat = 56
    private let minimumDayWidth: CGFloat = 96
    private let hourHeight: CGFloat = 58

    private var gridHeight: CGFloat {
        CGFloat(visibleHours.end - visibleHours.start) * hourHeight
    }

    private var formats: CalendarDateFormats {
        CalendarDateFormats(calendar: engine.calendar, locale: locale)
    }

    var body: some View {
        let occurrences = days.map { engine.events(on: $0, in: events, visibleCategories: visibleCategories) }
        let allDay = occurrences.map { $0.filter(\.event.isAllDay) }
        let deadlines = days.map { engine.assignments(dueOn: $0, in: assignments) }
        GeometryReader { viewport in
            let width = max(viewport.size.width, timeGutter + CGFloat(days.count) * minimumDayWidth)
            let dayWidth = (width - timeGutter) / CGFloat(max(days.count, 1))
            ScrollView(.horizontal) {
                VStack(spacing: 0) {
                    TimelineView(.everyMinute) { _ in
                        let now = Date.now
                        HStack(spacing: 0) {
                            Color.clear.frame(width: timeGutter)
                            ForEach(days, id: \.self) { day in
                                dayHeader(day, today: now)
                                    .frame(width: dayWidth)
                            }
                        }
                        .frame(height: 30)
                    }
                    .id(scenePhase)
                    if allDay.contains(where: { !$0.isEmpty }) {
                        AllDayCalendarRow(days: days, events: allDay, dayWidth: dayWidth, gutter: timeGutter, onEdit: onEdit)
                    }
                    if deadlines.contains(where: { !$0.isEmpty }) {
                        deadlineRow(deadlines, dayWidth: dayWidth)
                    }
                    ScrollView(.vertical) {
                        timedGrid(occurrences: occurrences, dayWidth: dayWidth)
                            .padding(.bottom, CalendarDesign.Space.section)
                    }
                    .scrollPosition($verticalPosition)
                    .onChange(of: days, initial: true) { scrollToUsefulHour() }
                    .onChange(of: todayScrollRequest) { scrollToUsefulHour() }
                }
                .frame(width: width, height: viewport.size.height, alignment: .top)
            }
        }
    }

    private func deadlineRow(_ deadlines: [[AcademicAssignment]], dayWidth: CGFloat) -> some View {
        HStack(spacing: 0) {
            Text("Due")
                .font(CalendarDesign.TypeScale.context)
                .foregroundStyle(CalendarDesign.secondaryText)
                .frame(width: timeGutter)
            ForEach(Array(zip(days, deadlines)), id: \.0) { day, due in
                Group {
                    if due.isEmpty {
                        Color.clear
                    } else {
                        Menu {
                            ForEach(due) { assignment in
                                Button(assignment.title) { onSelectAssignment(assignment) }
                            }
                        } label: {
                            Label {
                                Text(due.count, format: .number)
                            } icon: {
                                Image(systemName: "diamond.fill")
                            }
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        .accessibilityLabel(Text("Assignment deadlines, \(day, format: formats.dateTime.weekday(.wide).month().day())"))
                        .accessibilityValue(Text(due.count, format: .number))
                    }
                }
                .frame(width: dayWidth, height: 24)
            }
        }
    }

    private func timedGrid(occurrences: [[CalendarEngine.DayEvent]], dayWidth: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 0) {
            hourLabels
            ZStack(alignment: .topLeading) {
                hourRules
                HStack(spacing: 0) {
                    ForEach(Array(zip(days, occurrences)), id: \.0) { day, events in
                        dayColumn(day, events: events, width: dayWidth)
                            .frame(width: dayWidth)
                    }
                }
            }
            .frame(height: gridHeight, alignment: .top)
            .overlay(alignment: .topLeading) {
                TimelineView(.everyMinute) { _ in
                    let now = Date.now
                    HStack(spacing: 0) {
                        ForEach(days, id: \.self) { day in
                            Color.clear
                                .overlay(alignment: .topLeading) {
                                    if let hour = engine.currentHour(at: now, on: day, visibleHours: visibleHours) {
                                        currentTimeMarker.offset(y: hour * hourHeight)
                                    }
                                }
                                .frame(width: dayWidth, height: gridHeight)
                        }
                    }
                }
                .id(scenePhase)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }

    private func scrollToUsefulHour() {
        let now = Date.now
        let currentHour = days.lazy
            .compactMap { engine.currentHour(at: now, on: $0, visibleHours: visibleHours) }
            .first
        let offset = currentHour.map { max(0, $0 - 1) } ?? 8
        verticalPosition.scrollTo(y: offset * hourHeight)
    }

    private func dayHeader(_ day: Date, today: Date) -> some View {
        let isToday = engine.calendar.isDate(day, inSameDayAs: today)
        let isSelected = engine.calendar.isDate(day, inSameDayAs: selectedDate)
        return Button {
            selectedDate = day
        } label: {
            Text(day, format: formats.dateTime.weekday(.abbreviated).day())
                .font(CalendarDesign.TypeScale.context.weight(isToday ? .semibold : .regular))
                .foregroundStyle(isToday ? Color.accentColor : CalendarDesign.text)
                .padding(.horizontal, CalendarDesign.Space.small)
                .padding(.vertical, CalendarDesign.Space.xs)
                .background(isSelected ? CalendarDesign.selection : .clear, in: .capsule)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(day, format: formats.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityAddTraits(isSelected ? [.isHeader, .isSelected] : .isHeader)
    }

    private var hourLabels: some View {
        ZStack(alignment: .topTrailing) {
            ForEach(visibleHours.start...visibleHours.end, id: \.self) { hour in
                // Resolve the nominal clock label before SwiftUI applies the environment time zone.
                let time = Date(timeIntervalSinceReferenceDate: Double(hour) * 3600)
                let format = Date.FormatStyle(locale: locale, calendar: engine.calendar, timeZone: .gmt).hour()
                Text(verbatim: time.formatted(format))
                    .font(.system(size: 10))
                    .foregroundStyle(CalendarDesign.secondaryText)
                    .padding(.trailing, CalendarDesign.Space.small)
                    .offset(y: max(0, CGFloat(hour - visibleHours.start) * hourHeight - 6))
            }
        }
        .frame(width: timeGutter, height: gridHeight, alignment: .topTrailing)
        .accessibilityHidden(true)
    }

    private var hourRules: some View {
        ZStack(alignment: .top) {
            ForEach(visibleHours.start...visibleHours.end, id: \.self) { hour in
                Rectangle()
                    .fill(CalendarDesign.rule)
                    .frame(height: 1)
                    .offset(y: CGFloat(hour - visibleHours.start) * hourHeight)
            }
        }
        .accessibilityHidden(true)
    }

    private func dayColumn(_ day: Date, events: [CalendarEngine.DayEvent], width: CGFloat) -> some View {
        let placements = engine.placements(for: events, on: day, visibleHours: visibleHours)
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(CalendarDesign.rule)
                .frame(width: 1)
                .accessibilityHidden(true)

            ForEach(placements) { placement in
                let start = placement.startHour * hourHeight
                let end = placement.endHour * hourHeight
                let nextStart = placements.first { $0.startHour >= placement.endHour }?.startHour
                let heightLimit = nextStart.map { $0 * hourHeight } ?? gridHeight
                let height = min(max(18, end - start), heightLimit - start)
                let spacing = placement.columnCount == 1 ? 0 : 2.0
                let laneWidth = (width - 14) / CGFloat(placement.columnCount)
                let cardWidth = max(0, laneWidth - spacing)

                CalendarEventView(occurrence: placement.occurrence, height: height, onEdit: onEdit)
                    .frame(width: cardWidth, height: height, alignment: .top)
                    .offset(x: 7 + laneWidth * CGFloat(placement.column), y: start)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var currentTimeMarker: some View {
        Rectangle()
            .fill(Color.accentColor)
            .frame(height: 1.5)
            .overlay(alignment: .leading) {
                Circle()
                    .fill(Color.accentColor)
                    .frame(width: 8, height: 8)
                    .offset(x: -4)
            }
    }
}

private struct AllDayCalendarRow: View {
    let days: [Date]
    let events: [[CalendarEngine.DayEvent]]
    let dayWidth: CGFloat
    let gutter: CGFloat
    let onEdit: (CalendarEngine.DayEvent) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Text("All day")
                .font(CalendarDesign.TypeScale.context)
                .foregroundStyle(CalendarDesign.secondaryText)
                .frame(width: gutter)
                .padding(.top, CalendarDesign.Space.xs)
            ForEach(Array(zip(days, events)), id: \.0) { _, occurrences in
                VStack(spacing: 2) {
                    ForEach(occurrences) { occurrence in
                        CalendarEventView(occurrence: occurrence, height: 22, onEdit: onEdit)
                            .frame(height: 22)
                    }
                }
                .padding(.horizontal, 7)
                .padding(.bottom, CalendarDesign.Space.xs)
                .frame(width: dayWidth)
            }
        }
        .padding(.bottom, CalendarDesign.Space.xs)
    }
}

private struct CalendarEventView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var colorScheme
    @State private var isInspecting = false

    let occurrence: CalendarEngine.DayEvent
    let height: CGFloat
    let onEdit: (CalendarEngine.DayEvent) -> Void

    private var event: CalendarEvent { occurrence.event }

    var body: some View {
        let interval = occurrence.dayInterval
        let format = CalendarDateFormats(calendar: calendar, locale: locale)
            .interval(date: .omitted, time: .shortened)
        Button {
            isInspecting.toggle()
        } label: {
            VStack(alignment: .leading, spacing: CalendarDesign.Space.xs) {
                HStack(alignment: .firstTextBaseline, spacing: CalendarDesign.Space.xs) {
                    if event.systemCalendar != nil {
                        Image(systemName: "lock")
                            .accessibilityHidden(true)
                    }
                    Text(event.title)
                        .lineLimit(height >= 56 ? 2 : 1)
                        .layoutPriority(1)
                }
                .font(CalendarDesign.TypeScale.eventTitle)
                if height >= 45, !event.isAllDay {
                    Text(interval.start..<interval.end, format: format)
                        .font(CalendarDesign.TypeScale.context)
                        .foregroundStyle(CalendarDesign.secondaryText)
                        .lineLimit(1)
                }
            }
            .padding(.leading, height >= 45 ? CalendarDesign.Space.medium : 7)
            .padding(.trailing, CalendarDesign.Space.xs)
            .padding(.vertical, height >= 45 ? CalendarDesign.Space.small : 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(event.systemCalendar == nil ? event.category.eventSurface(in: colorScheme) : CalendarDesign.selection)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(event.systemCalendarColor ?? event.category.eventStripe)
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
        .accessibilityLabel(Text(event.title))
        .accessibilityValue(event.isAllDay ? Text("All day") : Text(interval.start..<interval.end, format: format))
        .accessibilityHint(Text(event.categoryOrSourceLabel))
        .help(event.title)
        .accessibilityAddTraits(isInspecting ? .isSelected : [])
        .popover(isPresented: $isInspecting, arrowEdge: .trailing) {
            VStack(alignment: .leading, spacing: CalendarDesign.Space.medium) {
                EventInformation(occurrence: occurrence)
                if event.localRecordID != nil {
                    Button("Edit") {
                        isInspecting = false
                        onEdit(occurrence)
                    }
                }
            }
            .frame(minWidth: 220, idealWidth: 260, maxWidth: 340, alignment: .leading)
            .padding(CalendarDesign.Space.standard)
        }
    }
}
#endif
