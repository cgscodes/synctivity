#if os(macOS)
import SwiftUI

struct MacCalendarShell: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @State private var destination: Destination? = .calendar
    @State private var visibleCategories = Set(CalendarCategory.allCases)
    @State private var displayMode: CalendarDisplayMode = .week
    @State private var selectedDate: Date
    @State private var todayScrollRequest = 0
    @State private var search = ""
    @State private var showingNewEventNotice = false

    let schedule: SampleSchedule

    private var engine: CalendarEngine { CalendarEngine(calendar: calendar) }

    init(schedule: SampleSchedule, today: Date) {
        self.schedule = schedule
        _selectedDate = State(initialValue: today)
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 184, ideal: 224, max: 300)
        } detail: {
            detail
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 740, minHeight: 500)
        .tint(.accentColor)
        .alert("Event creation is unavailable", isPresented: $showingNewEventNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This schedule uses sample events.")
        }
    }

    private var sidebar: some View {
        List(selection: $destination) {
            Text("Synctivity")
                .font(.system(size: 16, weight: .medium))
                .listRowSeparator(.hidden)
                .padding(.vertical, CalendarDesign.Space.small)
                .accessibilityAddTraits(.isHeader)

            Section {
                sidebarLink(.today)
                sidebarLink(.calendar)
                sidebarLink(.assignments)
                sidebarLink(.courses)
            } header: {
                Text("Plan")
                    .foregroundStyle(CalendarDesign.secondaryText)
            }

            Section {
                ForEach(CalendarCategory.allCases) { category in
                    Toggle(isOn: categoryVisibility(category)) {
                        HStack(spacing: CalendarDesign.Space.small) {
                            category.sidebarDot
                                .opacity(visibleCategories.contains(category) ? 1 : 0.3)
                                .accessibilityHidden(true)
                            Text(category.label)
                        }
                    }
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                }
            } header: {
                Text("My Calendars")
                    .foregroundStyle(CalendarDesign.secondaryText)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: CalendarDesign.Space.medium) {
                Button {
                    destination = .settings
                } label: {
                    Label("Settings", systemImage: "gearshape")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(CalendarDesign.Space.small)
                        .background(destination == .settings ? CalendarDesign.selection : .clear, in: .rect(cornerRadius: CalendarDesign.Radius.event))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(destination == .settings ? .isSelected : [])
                Divider()
                SyncStatusIndicator()
                    .padding(.horizontal, CalendarDesign.Space.small)
            }
            .padding(CalendarDesign.Space.standard)
            .background(.bar)
        }
    }

    private func sidebarLink(_ item: Destination) -> some View {
        NavigationLink(value: item) {
            Label(item.title, systemImage: item.symbol)
        }
    }

    private func categoryVisibility(_ category: CalendarCategory) -> Binding<Bool> {
        Binding {
            visibleCategories.contains(category)
        } set: { visible in
            if visible {
                visibleCategories.insert(category)
            } else {
                visibleCategories.remove(category)
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch destination ?? .calendar {
        case .calendar:
            calendarWorkspace
                .searchable(text: $search, placement: .toolbar, prompt: "Search sample events")
                .navigationTitle("Synctivity")
                .toolbar {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Menu {
                            Button("Day") { displayMode = .day }
                            Button("Week") { displayMode = .week }
                            Button("Month · Upcoming") {}.disabled(true)
                        } label: {
                            Text(displayMode.label)
                        }
                        .accessibilityLabel("Calendar view")

                        Button("Today") {
                            displayMode = .week
                            selectedDate = calendar.startOfDay(for: .now)
                            todayScrollRequest += 1
                        }
                            .buttonStyle(.borderedProminent)
                            .tint(CalendarDesign.prominentFill)
                        Button("New event", systemImage: "plus") {
                            showingNewEventNotice = true
                        }
                        .help("New event")
                    }
                }

        case .today:
            List(engine.events(on: .now, in: schedule.events, visibleCategories: visibleCategories)) { occurrence in
                EventInformation(occurrence: occurrence)
                    .padding(.vertical, CalendarDesign.Space.small)
            }
            .navigationTitle("Today")

        case .assignments:
            List(schedule.assignments) { assignment in
                AssignmentRow(
                    assignment: assignment,
                    course: schedule.courses.first { $0.id == assignment.courseID }
                )
                .padding(.vertical, CalendarDesign.Space.small)
            }
            .navigationTitle("Assignments")

        case .courses:
            List(schedule.courses) { course in
                LabeledContent(course.code, value: course.title)
            }
            .navigationTitle("Courses")

        case .settings:
            Form {
                Section("Synchronization") {
                    SyncStatusIndicator()
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Settings")
        }
    }

    private var displayedDays: [Date] {
        switch displayMode {
        case .day: [calendar.startOfDay(for: selectedDate)]
        case .week: engine.week(containing: selectedDate)
        }
    }

    private var calendarWorkspace: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: CalendarDesign.Space.medium) {
                VStack(alignment: .leading, spacing: CalendarDesign.Space.xs) {
                    if displayMode == .week, let first = displayedDays.first, let last = displayedDays.last {
                        Text(first..<last, format: CalendarDateFormats(calendar: calendar, locale: locale).interval(date: .long, time: .omitted))
                            .font(CalendarDesign.TypeScale.calendarTitle)
                            .accessibilityAddTraits(.isHeader)
                        Text("Your week, at a glance")
                            .font(CalendarDesign.TypeScale.context)
                            .foregroundStyle(CalendarDesign.secondaryText)
                    } else {
                        Text(selectedDate, format: CalendarDateFormats(calendar: calendar, locale: locale).dateTime.weekday(.wide).month(.wide).day().year())
                            .font(CalendarDesign.TypeScale.calendarTitle)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                Spacer()
                HStack(spacing: CalendarDesign.Space.small) {
                    Button("Previous", systemImage: "chevron.left") { moveDate(by: -1) }
                    Button("Next", systemImage: "chevron.right") { moveDate(by: 1) }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)

                HStack(spacing: CalendarDesign.Space.small) {
                    ForEach(CalendarDisplayMode.allCases) { mode in
                        Button {
                            displayMode = mode
                        } label: {
                            modePill(mode.label, isSelected: mode == displayMode)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(mode == displayMode ? .isSelected : [])
                    }
                    Button {} label: {
                        modePill("Month", isSelected: false)
                    }
                    .buttonStyle(.plain)
                    .disabled(true)
                    .help("Month view will be available in a later milestone")
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, CalendarDesign.Space.large)
            Divider()
            WeeklyCalendarGrid(
                days: displayedDays,
                events: schedule.events.filter { event in
                    search.isEmpty || event.title.localizedStandardContains(search)
                        || event.location?.localizedStandardContains(search) == true
                },
                visibleCategories: visibleCategories,
                selectedDate: $selectedDate,
                engine: engine,
                todayScrollRequest: todayScrollRequest
            )
        }
        .foregroundStyle(CalendarDesign.text)
        .background(CalendarDesign.surface)
    }

    private func modePill(_ label: LocalizedStringResource, isSelected: Bool) -> some View {
        Text(label)
            .font(.subheadline)
            .padding(.horizontal, CalendarDesign.Space.standard)
            .frame(height: 26)
            .foregroundStyle(isSelected ? Color.accentColor : CalendarDesign.secondaryText)
            .background(isSelected ? CalendarDesign.selection : CalendarDesign.secondary, in: .capsule)
    }

    private func moveDate(by direction: Int) {
        selectedDate = engine.move(selectedDate, by: direction, in: displayMode == .week ? .weekOfYear : .day)
    }

    private enum Destination: Hashable {
        case today, calendar, assignments, courses, settings

        var title: LocalizedStringResource {
            switch self {
            case .today: "Today"
            case .calendar: "Calendar"
            case .assignments: "Assignments"
            case .courses: "Courses"
            case .settings: "Settings"
            }
        }

        var symbol: String {
            switch self {
            case .today: "clock"
            case .calendar: "calendar"
            case .assignments: "checkmark"
            case .courses: "command"
            case .settings: "gearshape"
            }
        }
    }
}

private enum CalendarDisplayMode: CaseIterable, Identifiable {
    case day, week

    var id: Self { self }

    var label: LocalizedStringResource {
        switch self {
        case .day: "Day"
        case .week: "Week"
        }
    }
}

private struct SyncStatusIndicator: View {
    var body: some View {
        Label("Sample schedule", systemImage: "circle.dotted")
            .font(CalendarDesign.TypeScale.context)
            .foregroundStyle(CalendarDesign.secondaryText)
            .help("Synchronization is unavailable for sample schedules")
    }
}

#Preview("Weekly calendar") {
    ContentView()
        .frame(width: 1200, height: 780)
}

#Preview("Weekly calendar · Compact dark") {
    ContentView()
        .frame(width: 850, height: 600)
        .preferredColorScheme(.dark)
}
#endif
