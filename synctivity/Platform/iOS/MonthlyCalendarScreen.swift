#if !os(macOS)
import SwiftUI

struct MonthlyCalendarScreen: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var creatingEvent = false

    let events: [CalendarEvent]
    let courses: [Course]
    let assignments: [AcademicAssignment]
    @Binding var selectedDay: Date
    @Binding var visibleCategories: Set<CalendarCategory>

    private var engine: CalendarEngine { CalendarEngine(calendar: calendar) }
    private var formats: CalendarDateFormats { CalendarDateFormats(calendar: calendar, locale: locale) }
    private var monthStart: Date { engine.startOfMonth(containing: selectedDay) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CalendarDesign.Space.large) {
                VStack(spacing: CalendarDesign.Space.small) {
                    monthHeader
                        .padding(.horizontal, CalendarDesign.Space.standard)
                    monthGrid
                        .padding(.horizontal, CalendarDesign.Space.xs)
                }
                agenda
                    .padding(.horizontal, CalendarDesign.Space.large)
            }
            .padding(.vertical, CalendarDesign.Space.standard)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(CalendarDesign.canvas.ignoresSafeArea())
        .foregroundStyle(CalendarDesign.text)
        .navigationTitle("Calendar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    selectedDay = calendar.startOfDay(for: .now)
                } label: {
                    Text("Today", comment: "Jump to today's date in the monthly calendar")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                filters
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("New event", systemImage: "plus") { creatingEvent = true }
            }
        }
        .sheet(isPresented: $creatingEvent) {
            NavigationStack {
                EventEditor(draft: EventDraft(on: selectedDay, calendar: calendar))
            }
        }
    }

    private var monthHeader: some View {
        HStack(spacing: CalendarDesign.Space.small) {
            Text(monthStart, format: formats.dateTime.month(.wide).year())
                .font(.title2)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)

            monthButton(-1, title: "Previous month", symbol: "chevron.backward")
            monthButton(1, title: "Next month", symbol: "chevron.forward")
        }
    }

    private func monthButton(_ offset: Int, title: LocalizedStringResource, symbol: String) -> some View {
        Button {
            selectedDay = engine.startOfMonth(containing: engine.move(monthStart, by: offset, in: .month))
        } label: {
            Image(systemName: symbol)
                .font(.body.weight(.medium))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
        .accessibilityLabel(Text(title))
    }

    private var filters: some View {
        Menu {
            ForEach(CalendarCategory.allCases) { category in
                Toggle(isOn: Binding(
                    get: { visibleCategories.contains(category) },
                    set: { isVisible in
                        if isVisible {
                            visibleCategories.insert(category)
                        } else {
                            visibleCategories.remove(category)
                        }
                    }
                )) {
                    Text(category.label)
                }
            }
        } label: {
            Label("Calendar filters", systemImage: visibleCategories.count == CalendarCategory.allCases.count
                  ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
        }
    }

    private var monthGrid: some View {
        let weeks = engine.weeksInMonth(containing: selectedDay)
        let columns = Array(repeating: GridItem(.flexible(minimum: 0), spacing: 0), count: 7)
        return TimelineView(.everyMinute) { context in
            LazyVGrid(columns: columns, spacing: CalendarDesign.Space.xs) {
                ForEach(Array((weeks.first ?? []).enumerated()), id: \.offset) { _, day in
                    Text(day, format: formats.dateTime.weekday(typeSize.isAccessibilitySize ? .short : .abbreviated))
                        .font(.caption2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .padding(.horizontal, CalendarDesign.Space.xs)
                        .foregroundStyle(CalendarDesign.secondaryText)
                        .accessibilityHidden(true)
                }
                ForEach(weeks.flatMap { $0 }, id: \.self) { day in
                    dateButton(for: day, today: context.date)
                }
            }
        }
    }

    private func dateButton(for day: Date, today: Date) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: selectedDay)
        let isToday = calendar.isDate(day, inSameDayAs: today)
        let isInMonth = calendar.isDate(day, equalTo: selectedDay, toGranularity: .month)
        let hasEvents = !events(on: day).isEmpty
        let hasDeadlines = !deadlines(on: day).isEmpty
        let date = Text(day, format: formats.dateTime.weekday(.wide).month(.wide).day().year())

        return Button {
            selectedDay = day
        } label: {
            VStack(spacing: 2) {
                Text(day, format: formats.dateTime.day())
                    .font(.callout.weight(isToday || isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .padding(.horizontal, 4)
                    .frame(minWidth: 28, minHeight: 28)
                    .foregroundStyle(isSelected ? Color.white : isInMonth ? CalendarDesign.text : CalendarDesign.secondaryText)
                    .background(isSelected ? CalendarDesign.prominentFill : .clear, in: .capsule)
                    .overlay {
                        if isToday {
                            Capsule().strokeBorder(isSelected ? Color.white : Color.accentColor, lineWidth: 1.5)
                        }
                    }

                HStack(spacing: CalendarDesign.Space.xs) {
                    if hasEvents {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 4, height: 4)
                    }
                    if hasDeadlines {
                        Image(systemName: "diamond.fill")
                            .font(.system(size: 6))
                            .foregroundStyle(CalendarDesign.secondaryText)
                    }
                }
                .frame(height: 8)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isToday ? Text("Today, \(date)") : date)
        .accessibilityValue(Text(indicatorDescription(hasEvents: hasEvents, hasDeadlines: hasDeadlines)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func indicatorDescription(hasEvents: Bool, hasDeadlines: Bool) -> LocalizedStringResource {
        switch (hasEvents, hasDeadlines) {
        case (true, true): "Events and assignment deadlines"
        case (true, false): "Events"
        case (false, true): "Assignment deadlines"
        case (false, false): ""
        }
    }

    private var agenda: some View {
        let deadlines = deadlines(on: selectedDay)
        return VStack(alignment: .leading, spacing: CalendarDesign.Space.medium) {
            Divider()
            Text(selectedDay, format: formats.dateTime.weekday(.wide).month(.wide).day())
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            MobileDayEvents(
                events: events(on: selectedDay),
                showsTimeRange: true,
                emptyMessage: "No events to show"
            )

            if !deadlines.isEmpty {
                Text("Assignment deadlines")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)

                ForEach(deadlines) { assignment in
                    HStack(alignment: .top, spacing: CalendarDesign.Space.small) {
                        Image(systemName: "diamond.fill")
                            .font(.caption2)
                            .foregroundStyle(CalendarDesign.secondaryText)
                            .padding(.top, CalendarDesign.Space.xs)
                            .accessibilityHidden(true)
                        AssignmentRow(
                            assignment: assignment,
                            course: courses.first { $0.id == assignment.courseID }
                        )
                    }
                }
            }
        }
    }

    private func events(on day: Date) -> [CalendarEngine.DayEvent] {
        engine.events(on: day, in: events, visibleCategories: visibleCategories)
    }

    private func deadlines(on day: Date) -> [AcademicAssignment] {
        engine.assignments(dueOn: day, in: assignments)
    }
}
#endif
