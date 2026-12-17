#if !os(macOS)
import SwiftUI

struct MobileCalendarShell: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.scenePhase) private var scenePhase
    @State private var systemCalendars = SystemCalendarConnection()
    @State private var todayDay: Date
    @State private var calendarDay: Date
    @State private var visibleCategories = Set(CalendarCategory.allCases)

    let events: [CalendarEvent]
    let courses: [Course]
    let assignments: [AcademicAssignment]

    init(events: [CalendarEvent], courses: [Course], assignments: [AcademicAssignment], today: Date) {
        self.events = events
        self.courses = courses
        self.assignments = assignments
        _todayDay = State(initialValue: today)
        _calendarDay = State(initialValue: today)
    }

    private var scope: SystemCalendarConnection.Scope {
        .init(calendar: calendar, around: [todayDay, calendarDay])
    }

    var body: some View {
        let calendarEvents = events + systemCalendars.events
        TabView {
            Tab("Today", systemImage: "clock") {
                NavigationStack {
                    TodayScreen(selectedDay: $todayDay, events: calendarEvents, courses: courses,
                                assignments: assignments, visibleCategories: visibleCategories)
                        .toolbarVisibility(.hidden, for: .navigationBar)
                }
            }
            Tab("Calendar", systemImage: "calendar") {
                NavigationStack {
                    MonthlyCalendarScreen(
                        events: calendarEvents,
                        courses: courses,
                        assignments: assignments,
                        selectedDay: $calendarDay,
                        visibleCategories: $visibleCategories
                    )
                }
            }
            Tab("Assignments", systemImage: "checkmark") {
                NavigationStack {
                    AcademicWorkspaceView()
                }
            }
            Tab("Settings", systemImage: "gearshape") {
                NavigationStack {
                    Form {
                        Section("Calendar storage") {
                            Label("On this device", systemImage: "internaldrive")
                        }
                        SystemCalendarSettings(connection: systemCalendars, scope: scope)
                    }
                    .navigationTitle("Settings")
                }
            }
        }
        .tabViewStyle(.tabBarOnly)
        .tint(.accentColor)
        .task(id: scope) { systemCalendars.refresh(in: scope) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { systemCalendars.refresh(in: scope) }
        }
    }
}

private struct TodayScreen: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var selectedDay: Date
    @State private var creatingEvent = false

    let events: [CalendarEvent]
    let courses: [Course]
    let assignments: [AcademicAssignment]
    let visibleCategories: Set<CalendarCategory>

    private var engine: CalendarEngine { CalendarEngine(calendar: calendar) }
    private var formats: CalendarDateFormats { CalendarDateFormats(calendar: calendar, locale: locale) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CalendarDesign.Space.large) {
                header
                dateSelector
                    .padding(.horizontal, -CalendarDesign.Space.xs)
                timeline
                TodayAvailability(intervals: engine.availability(on: selectedDay, blockingEvents: events))
                TimelineView(.everyMinute) { timeline in
                    let upcoming = AcademicPlan(courses: courses, assignments: assignments)
                        .sections(now: timeline.date).upcoming
                    if !upcoming.isEmpty { upcomingAssignments(upcoming) }
                }
            }
            .padding(.horizontal, CalendarDesign.Space.large)
            .padding(.top, CalendarDesign.Space.xs)
            .padding(.bottom, CalendarDesign.Space.large)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(CalendarDesign.canvas.ignoresSafeArea())
        .foregroundStyle(CalendarDesign.text)
        .sheet(isPresented: $creatingEvent) {
            NavigationStack {
                EventEditor(draft: EventDraft(on: selectedDay, calendar: calendar))
            }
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
                creatingEvent = true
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

            MobileDayEvents(
                events: engine.events(on: selectedDay, in: events, visibleCategories: visibleCategories),
                emptyMessage: visibleCategories.count == CalendarCategory.allCases.count
                    ? "No events scheduled" : "No events to show"
            )
        }
    }

    private func upcomingAssignments(_ upcoming: [AcademicAssignment]) -> some View {
        VStack(alignment: .leading, spacing: CalendarDesign.Space.medium) {
            Text("Upcoming assignments")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: CalendarDesign.Space.medium) {
                ForEach(upcoming) { assignment in
                    AssignmentLink(
                        assignment: assignment,
                        course: courses.first { $0.id == assignment.courseID }
                    )
                    .buttonStyle(.plain)
                    if assignment.id != upcoming.last?.id {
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

struct MobileDayEvents: View {
    @Environment(\.calendar) private var calendar
    @State private var selectedEvent: CalendarEngine.DayEvent?

    let events: [CalendarEngine.DayEvent]
    var showsTimeRange = false
    var emptyMessage: LocalizedStringResource = "No events scheduled"

    var body: some View {
        VStack(spacing: CalendarDesign.Space.xs) {
            if events.isEmpty {
                Text(emptyMessage)
                    .font(.subheadline)
                    .foregroundStyle(CalendarDesign.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(events.filter(\.event.isAllDay) + events.filter { !$0.event.isAllDay }) { event in
                    Button {
                        selectedEvent = event
                    } label: {
                        TimelineEventRow(occurrence: event, showsTimeRange: showsTimeRange)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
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
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { selectedEvent = nil }
                    }
                    if let id = event.event.localRecordID {
                        ToolbarItem(placement: .primaryAction) {
                            NavigationLink("Edit") {
                                EventEditor(draft: EventDraft(occurrence: event, calendar: calendar), eventID: id) {
                                    selectedEvent = nil
                                }
                                .navigationBarBackButtonHidden()
                            }
                        }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }
}

private struct TimelineEventRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .caption) private var timeWidth = 46.0

    let occurrence: CalendarEngine.DayEvent
    let showsTimeRange: Bool

    private var event: CalendarEvent { occurrence.event }

    var body: some View {
        HStack(alignment: .top, spacing: CalendarDesign.Space.medium) {
            if !typeSize.isAccessibilitySize && !showsTimeRange {
                time
                    .frame(width: timeWidth, alignment: .leading)
                    .padding(.top, CalendarDesign.Space.xs)
            }
            VStack(spacing: 6) {
                event.timelineMarker
                Rectangle()
                    .fill(CalendarDesign.rule)
                    .frame(width: 2)
            }
            .padding(.top, CalendarDesign.Space.small)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: CalendarDesign.Space.xs) {
                if typeSize.isAccessibilitySize || showsTimeRange { time }
                Text(event.title)
                    .font(.callout)
                    .foregroundStyle(CalendarDesign.text)
                if let systemCalendar = event.systemCalendar {
                    Label(systemCalendar.title, systemImage: "lock")
                        .font(.caption)
                        .foregroundStyle(CalendarDesign.secondaryText)
                }
                if let location = event.location {
                    Text(location)
                        .font(.caption)
                        .foregroundStyle(CalendarDesign.secondaryText)
                }
            }
            .padding(.bottom, showsTimeRange ? CalendarDesign.Space.medium : CalendarDesign.Space.large)
            .frame(maxWidth: .infinity, minHeight: showsTimeRange ? 44 : 80, alignment: .topLeading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(event.categoryOrSourceLabel))
    }

    private var time: some View {
        let formats = CalendarDateFormats(calendar: calendar, locale: locale)
        let start = occurrence.dayInterval.start
        return Group {
            if event.isAllDay {
                Text("All day")
            } else if showsTimeRange {
                let interval = occurrence.fullInterval
                let sameDay = calendar.isDate(interval.start, inSameDayAs: interval.end)
                Text(interval.start..<interval.end,
                     format: formats.interval(date: sameDay ? .omitted : .abbreviated, time: .shortened))
            } else {
                Text(start, format: formats.dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                    .lineLimit(1)
                    .accessibilityLabel(Text(start, format: formats.dateTime.hour().minute()))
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
    CalendarPreview()
}

#Preview("Today · Dark and large text") {
    CalendarPreview()
        .preferredColorScheme(.dark)
        .environment(\.dynamicTypeSize, .accessibility2)
}
#endif
