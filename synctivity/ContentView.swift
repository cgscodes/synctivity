import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.calendar) private var calendar
    @Query private var localEvents: [LocalEvent]
    @Query(sort: \LocalCourse.code) private var localCourses: [LocalCourse]
    @Query(sort: \LocalAssignment.dueDate) private var localAssignments: [LocalAssignment]
    @State private var referenceDate: Date

    private let previewSchedule: SampleSchedule?

    init(referenceDate: Date = .now, previewSchedule: SampleSchedule? = nil) {
        _referenceDate = State(initialValue: referenceDate)
        self.previewSchedule = previewSchedule
    }

    var body: some View {
        let today = calendar.startOfDay(for: referenceDate)
        let events = localEvents.map { $0.event(in: calendar) } + (previewSchedule?.events ?? [])
        let courses = localCourses.map(\.course) + (previewSchedule?.courses ?? [])
        let assignments = localAssignments.map(\.assignment) + (previewSchedule?.assignments ?? [])
        #if os(macOS)
        MacCalendarShell(events: events, courses: courses, assignments: assignments, today: today)
        #else
        MobileCalendarShell(events: events, courses: courses, assignments: assignments, today: today)
        #endif
    }
}

struct CalendarPreview: View {
    @State private var referenceDate = Date.now
    @State private var store = Result { try LocalCalendarStore.makeContainer(inMemory: true) }

    var body: some View {
        switch store {
        case let .success(container):
            ContentView(referenceDate: referenceDate, previewSchedule: SampleSchedule(referenceDate: referenceDate))
                .modelContainer(container)
        case .failure:
            ContentUnavailableView("Preview storage unavailable", systemImage: "exclamationmark.circle")
        }
    }
}
