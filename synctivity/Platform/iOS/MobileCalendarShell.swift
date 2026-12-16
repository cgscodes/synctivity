#if !os(macOS)
import SwiftUI

struct MobileCalendarShell: View {
    let schedule: SampleSchedule
    let today: Date

    var body: some View {
        TabView {
            Tab("Today", systemImage: "clock") {
                NavigationStack {
                    TodayScreen(schedule: schedule, today: today)
                        .toolbarVisibility(.hidden, for: .navigationBar)
                }
            }
            Tab("Calendar", systemImage: "calendar") {
                NavigationStack {
                    ContentUnavailableView(
                        "Calendar",
                        systemImage: "calendar",
                        description: Text("The monthly calendar will be available in a later milestone.")
                    )
                    .navigationTitle("Calendar")
                }
            }
            Tab("Assignments", systemImage: "checkmark") {
                NavigationStack {
                    List(schedule.assignments) { assignment in
                        AssignmentRow(
                            assignment: assignment,
                            course: schedule.courses.first { $0.id == assignment.courseID }
                        )
                    }
                    .navigationTitle("Assignments")
                }
            }
            Tab("Settings", systemImage: "gearshape") {
                NavigationStack {
                    Form {
                        Section("Synchronization") {
                            Label("Sample schedule", systemImage: "circle.dotted")
                        }
                    }
                    .navigationTitle("Settings")
                }
            }
        }
        .tabViewStyle(.tabBarOnly)
        .tint(.accentColor)
    }
}

private struct TodayScreen: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selectedDay: Date
    @State private var selectedEvent: CalendarEngine.DayEvent?
    @State private var showingNewEventNotice = false

    let schedule: SampleSchedule

    init(schedule: SampleSchedule, today: Date) {
        self.schedule = schedule
        _selectedDay = State(initialValue: today)
    }

    private var engine: CalendarEngine { CalendarEngine(calendar: calendar) }
    private var formats: CalendarDateFormats { CalendarDateFormats(calendar: calendar, locale: locale) }

    private var dayEvents: [CalendarEngine.DayEvent] {
        let events = engine.events(on: selectedDay, in: schedule.events)
        return events.filter(\.event.isAllDay) + events.filter { !$0.event.isAllDay }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CalendarDesign.Space.large) {
                header
                dateSelector
                    .padding(.horizontal, -CalendarDesign.Space.xs)
                timeline
                TodayAvailability(intervals: engine.availability(on: selectedDay, blockingEvents: schedule.events))
                assignments
            }
            .padding(.horizontal, CalendarDesign.Space.large)
            .padding(.top, CalendarDesign.Space.xs)
            .padding(.bottom, CalendarDesign.Space.large)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(CalendarDesign.canvas.ignoresSafeArea())
        .foregroundStyle(CalendarDesign.text)
        .sheet(item: $selectedEvent) { event in
            NavigationStack {
                ScrollView {
                    EventInformation(occurrence: event)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(CalendarDesign.Space.large)
                }
                .navigationTitle("Event")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { selectedEvent = nil }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .alert("Event creation is unavailable", isPresented: $showingNewEventNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This schedule uses sample events.")
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: CalendarDesign.Space.xs) {
                Text("Today")
                    .font(.title)
                    .accessibilityAddTraits(.isHeader)
                TimelineView(.everyMinute) { context in
                    Text(context.date, format: formats.dateTime.weekday(.wide).month(.wide).day())
                        .font(.subheadline)
                        .foregroundStyle(CalendarDesign.secondaryText)
                }
            }
            Spacer()
            Button {
                showingNewEventNotice = true
            } label: {
                Image(systemName: "plus")
                    .font(.title2)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(Color.accentColor)
            .buttonStyle(.plain)
            .accessibilityLabel("New event")
        }
    }

    private var dateSelector: some View {
        Group {
            if typeSize.isAccessibilitySize,
               let first = weekDays.first, let last = weekDays.last {
                VStack(alignment: .leading, spacing: CalendarDesign.Space.xs) {
                    Text("Schedule date")
                        .font(.caption)
                        .accessibilityHidden(true)
                    DatePicker("Schedule date", selection: $selectedDay, in: first...last, displayedComponents: .date)
                        .labelsHidden()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 0) {
                    ForEach(weekDays, id: \.self) { day in
                        dateButton(day)
                    }
                }
            }
        }
        .padding(.horizontal, CalendarDesign.Space.small)
        .padding(.vertical, CalendarDesign.Space.small)
        .background(CalendarDesign.surface, in: .rect(cornerRadius: CalendarDesign.Radius.card))
        .overlay {
            RoundedRectangle(cornerRadius: CalendarDesign.Radius.card)
                .strokeBorder(CalendarDesign.rule)
                .allowsHitTesting(false)
        }
    }

    private var weekDays: [Date] {
        engine.week(containing: selectedDay)
    }

    private func dateButton(_ day: Date) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: selectedDay)
        return Button {
            selectedDay = day
        } label: {
            VStack(spacing: CalendarDesign.Space.small) {
                Text(day, format: formats.dateTime.weekday(.narrow))
                    .font(.caption2)
                    .foregroundStyle(CalendarDesign.secondaryText)
                Text(day, format: formats.dateTime.day())
                    .font(.caption)
                    .padding(6)
                    .frame(minWidth: 28, minHeight: 28)
                    .background(isSelected ? CalendarDesign.prominentFill : .clear, in: .circle)
                    .foregroundStyle(isSelected ? Color.white : CalendarDesign.text)
            }
            .frame(maxWidth: .infinity, minHeight: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(day, format: formats.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: CalendarDesign.Space.large) {
            Text(selectedDay, format: formats.dateTime.weekday(.wide).month(.wide).day())
                .font(.callout)
                .accessibilityAddTraits(.isHeader)
            Rectangle()
                .fill(CalendarDesign.rule)
                .frame(height: 1)
                .accessibilityHidden(true)

            if dayEvents.isEmpty {
                Text("No events scheduled")
                    .font(.subheadline)
                    .foregroundStyle(CalendarDesign.secondaryText)
            } else {
                VStack(spacing: CalendarDesign.Space.xs) {
                    ForEach(dayEvents) { event in
                        Button {
                            selectedEvent = event
                        } label: {
                            TimelineEventRow(occurrence: event)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var assignments: some View {
        VStack(alignment: .leading, spacing: CalendarDesign.Space.medium) {
            Text("Upcoming assignments")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: CalendarDesign.Space.medium) {
                ForEach(schedule.assignments) { assignment in
                    AssignmentRow(
                        assignment: assignment,
                        course: schedule.courses.first { $0.id == assignment.courseID }
                    )
                    if assignment.id != schedule.assignments.last?.id {
                        Divider()
                    }
                }
            }
            .padding(CalendarDesign.Space.standard)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CalendarDesign.surface, in: .rect(cornerRadius: CalendarDesign.Radius.card))
        }
    }
}

private struct TimelineEventRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .caption) private var timeWidth = 46.0

    let occurrence: CalendarEngine.DayEvent

    private var event: CalendarEvent { occurrence.event }

    var body: some View {
        HStack(alignment: .top, spacing: CalendarDesign.Space.medium) {
            if !typeSize.isAccessibilitySize {
                time
                    .frame(width: timeWidth, alignment: .leading)
                    .padding(.top, CalendarDesign.Space.xs)
            }
            VStack(spacing: 6) {
                event.category.timelineDot
                Rectangle()
                    .fill(CalendarDesign.rule)
                    .frame(width: 2)
            }
            .padding(.top, CalendarDesign.Space.small)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: CalendarDesign.Space.xs) {
                if typeSize.isAccessibilitySize { time }
                Text(event.title)
                    .font(.callout)
                    .foregroundStyle(CalendarDesign.text)
                if let location = event.location {
                    Text(location)
                        .font(.caption)
                        .foregroundStyle(CalendarDesign.secondaryText)
                }
            }
            .padding(.bottom, CalendarDesign.Space.large)
            .frame(maxWidth: .infinity, minHeight: 80, alignment: .topLeading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(event.category.label))
    }

    private var time: some View {
        let format = CalendarDateFormats(calendar: calendar, locale: locale).dateTime
        let start = occurrence.dayInterval.start
        return Group {
            if event.isAllDay {
                Text("All day")
            } else {
                Text(start, format: format.hour(.defaultDigits(amPM: .omitted)).minute())
                    .lineLimit(1)
                    .accessibilityLabel(Text(start, format: format.hour().minute()))
            }
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(CalendarDesign.secondaryText)
    }
}

private struct TodayAvailability: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    let intervals: [DateInterval]

    var body: some View {
        DisclosureGroup {
            let format = CalendarDateFormats(calendar: calendar, locale: locale)
                .interval(date: .omitted, time: .shortened)
            if intervals.isEmpty {
                Text("No open time in the planning window")
                    .padding(.top, CalendarDesign.Space.xs)
            } else {
                ForEach(intervals, id: \.start) { interval in
                    Text(interval.start..<interval.end, format: format)
                        .padding(.top, CalendarDesign.Space.xs)
                }
            }
        } label: {
            Label("Open time", systemImage: "clock")
        }
        .font(.subheadline)
        .foregroundStyle(CalendarDesign.secondaryText)
    }
}

#Preview("Today") {
    ContentView()
}

#Preview("Today · Dark and large text") {
    ContentView()
        .preferredColorScheme(.dark)
        .environment(\.dynamicTypeSize, .accessibility2)
}
#endif
