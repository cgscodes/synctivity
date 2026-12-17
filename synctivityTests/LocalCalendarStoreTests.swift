import Foundation
import SwiftData
import Testing
@testable import synctivity

@MainActor
struct LocalCalendarStoreTests {
    @Test func createsAndRetrievesEventWithStableID() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let calendar = makeCalendar()
        let context = container.mainContext
        let event = try makeDraft(in: calendar).save(in: context, calendar: calendar)
        let retrieved = try #require(records(in: container).first)

        #expect(retrieved.id == event.id)
        #expect(retrieved.event(in: calendar).id == event.id.uuidString)
        #expect(retrieved.title == "Study block")
        #expect(retrieved.notes == "Review notes")
        #expect(retrieved.category == .study)
    }

    @Test func editsEventAndPreservesID() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let calendar = makeCalendar()
        let original = try makeDraft(in: calendar)
        let id = try original.save(in: container.mainContext, calendar: calendar).id
        var edited = original
        edited.title = "Practice problems"
        edited.start = edited.start.addingTimeInterval(3600)
        edited.end = edited.end.addingTimeInterval(3600)
        edited.notes = " "
        _ = try edited.save(in: container.mainContext, calendar: calendar, replacing: id)

        let events = try records(in: container)
        #expect(events.count == 1)
        let event = try #require(events.first)
        #expect(event.id == id)
        #expect(event.title == edited.title)
        #expect(event.start == edited.start)
        #expect(event.end == edited.end)
        #expect(event.notes == nil)
    }

    @Test func deletesOnlyTheSpecifiedEvent() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let calendar = makeCalendar()
        let draft = try makeDraft(in: calendar)
        let first = try draft.save(in: container.mainContext, calendar: calendar).id
        let second = try draft.save(in: container.mainContext, calendar: calendar).id

        #expect(first != second)
        try EventDraft.delete(first, in: container.mainContext, calendar: calendar)
        #expect(try records(in: container).map(\.id) == [second])
    }

    @Test func diskStoreKeepsEditsAndDeletionsAcrossReopen() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "calendar.store")
        let calendar = makeCalendar()
        var draft = try makeDraft(in: calendar)
        let id: UUID

        do {
            let container = try LocalCalendarStore.makeContainer(url: url)
            #expect(try records(in: container).isEmpty)
            id = try draft.save(in: container.mainContext, calendar: calendar).id
        }
        do {
            let container = try LocalCalendarStore.makeContainer(url: url)
            #expect(try records(in: container).first?.id == id)
            draft.title = "New title"
            draft.start = draft.start.addingTimeInterval(2700)
            draft.end = draft.end.addingTimeInterval(2700)
            try draft.save(in: container.mainContext, calendar: calendar, replacing: id)
        }
        do {
            let container = try LocalCalendarStore.makeContainer(url: url)
            let event = try #require(records(in: container).first)
            #expect(event.id == id)
            #expect(event.title == draft.title)
            #expect(event.start == draft.start)
            #expect(event.end == draft.end)
            try EventDraft.delete(id, in: container.mainContext, calendar: calendar)
        }
        let reopened = try LocalCalendarStore.makeContainer(url: url)
        #expect(try records(in: reopened).isEmpty)
    }

    @Test func rejectsMissingTitleAndInvalidRangesBeforeInsertion() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let calendar = makeCalendar()
        var draft = try makeDraft(in: calendar)
        draft.title = " \n "
        #expect(throws: EventEditError.titleRequired) {
            try draft.save(in: container.mainContext, calendar: calendar)
        }

        draft.title = "Study"
        draft.end = draft.start
        #expect(throws: EventEditError.invalidDateRange) {
            try draft.save(in: container.mainContext, calendar: calendar)
        }

        draft.isAllDay = true
        draft.end = draft.start.addingTimeInterval(-86400)
        #expect(throws: EventEditError.invalidDateRange) {
            try draft.save(in: container.mainContext, calendar: calendar)
        }
        #expect(try records(in: container).isEmpty)
    }

    @Test func retrievedEventsDriveLayoutAndUnfilteredAvailability() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let calendar = makeCalendar()
        let draft = try makeDraft(in: calendar)
        let id = try draft.save(in: container.mainContext, calendar: calendar).id
        let events = try records(in: container).map { $0.event(in: calendar) }
        let engine = CalendarEngine(calendar: calendar)
        let occurrences = engine.events(on: draft.start, in: events)
        let placement = try #require(engine.placements(for: occurrences, on: draft.start, visibleHours: .fullDay).first)

        #expect(placement.id == id.uuidString)
        #expect(placement.startHour == 10)
        #expect(placement.endHour == 11)
        #expect(engine.events(on: draft.start, in: events, visibleCategories: [.personal]).isEmpty)
        let availability = engine.availability(on: draft.start, blockingEvents: events)
        #expect(availability.count == 2)
        #expect(availability.first?.end == draft.start)
        #expect(availability.last?.start == draft.end)
    }

    @Test func allDayCivilDatesSurviveTimeZoneChangeWithExclusiveEnd() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let calendar = makeCalendar()
        let first = try #require(calendar.date(from: DateComponents(year: 2027, month: 3, day: 13)))
        let last = try #require(calendar.date(byAdding: .day, value: 1, to: first))
        var draft = EventDraft(on: first, calendar: calendar)
        draft.title = "Reading days"
        draft.isAllDay = true
        draft.start = first
        draft.end = last
        let id = try draft.save(in: container.mainContext, calendar: calendar).id

        var displayCalendar = calendar
        displayCalendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let events = try records(in: container).map { $0.event(in: displayCalendar) }
        let engine = CalendarEngine(calendar: displayCalendar)
        let displayFirst = try #require(displayCalendar.date(from: DateComponents(year: 2027, month: 3, day: 13)))
        let displayLast = try #require(displayCalendar.date(byAdding: .day, value: 1, to: displayFirst))
        let nextDay = try #require(displayCalendar.date(byAdding: .day, value: 1, to: displayLast))
        #expect(engine.events(on: displayFirst, in: events).map(\.id) == [id.uuidString])
        #expect(engine.events(on: displayLast, in: events).map(\.id) == [id.uuidString])
        #expect(engine.events(on: nextDay, in: events).isEmpty)
        #expect(engine.availability(on: displayLast, blockingEvents: events).count == 1)
    }

    @Test func multipleStudySessionsLinkToOneAssignmentAndSurviveAssignmentDeletion() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let calendar = makeCalendar()
        let context = container.mainContext
        let draft = try makeDraft(in: calendar)
        let course = LocalCourse(code: "CS 101", title: "Computer Science")
        let assignment = LocalAssignment(title: "Problem set", dueDate: draft.end, course: course)
        context.insert(course)
        context.insert(assignment)
        try LocalCalendarStore.commit(context)
        for _ in 0..<2 {
            let event = try draft.save(in: context, calendar: calendar)
            event.course = course
            event.assignment = assignment
        }
        try LocalCalendarStore.commit(context)

        let readContext = ModelContext(container)
        let fetched = try #require(readContext.fetch(FetchDescriptor<LocalAssignment>()).first)
        #expect(fetched.assignment.courseID == course.course.id)
        #expect(fetched.studySessions.count == 2)
        #expect(Set(fetched.studySessions.map(\.id)).count == 2)
        #expect(fetched.studySessions.allSatisfy { $0.course?.id == course.id })

        context.delete(assignment)
        try LocalCalendarStore.commit(context)
        let remaining = try records(in: container)
        #expect(remaining.count == 2)
        #expect(remaining.allSatisfy { $0.assignment == nil && $0.course?.id == course.id })
    }

    @Test func rejectsStaleEditsAndDoesNotRecreateADeletedEvent() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let calendar = makeCalendar()
        let context = container.mainContext
        let draft = try makeDraft(in: calendar)
        let event = try draft.save(in: context, calendar: calendar)
        let id = event.id
        let occurrence = try #require(CalendarEngine(calendar: calendar)
            .events(on: draft.start, in: [event.event(in: calendar)]).first)
        let original = EventDraft(occurrence: occurrence, calendar: calendar)
        var firstEdit = original
        firstEdit.title = "Saved in another window"
        try firstEdit.save(in: context, calendar: calendar, replacing: id, original: original)
        #expect(throws: EventEditError.eventChanged) {
            try draft.save(in: context, calendar: calendar, replacing: id, original: original)
        }
        #expect(try records(in: container).first?.title == firstEdit.title)
        try EventDraft.delete(id, in: context, calendar: calendar)
        #expect(throws: EventEditError.eventUnavailable) {
            try draft.save(in: context, calendar: calendar, replacing: id, original: original)
        }
        #expect(try records(in: container).isEmpty)
    }

    private func records(in container: ModelContainer) throws -> [LocalEvent] {
        try ModelContext(container).fetch(FetchDescriptor<LocalEvent>())
    }

    private func makeCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func makeDraft(in calendar: Calendar) throws -> EventDraft {
        let day = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 20)))
        var draft = EventDraft(on: day, calendar: calendar, now: day)
        draft.title = "  Study block"
        draft.start = try #require(calendar.date(byAdding: .hour, value: 10, to: day))
        draft.end = draft.start.addingTimeInterval(3600)
        draft.category = .study
        draft.notes = " Review notes "
        return draft
    }
}
