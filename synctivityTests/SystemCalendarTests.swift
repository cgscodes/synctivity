import EventKit
import Foundation
import Testing
@testable import synctivity

@MainActor
struct SystemCalendarTests {
    @Test func timedEventsRetainAbsoluteDatesAndCalendarMetadata() throws {
        let calendar = makeCalendar()
        let day = try date(20, hour: 10, in: calendar)
        let input = occurrence(start: day, end: day.addingTimeInterval(3600))
        let event = try #require(SystemCalendarOccurrence.map([input], calendar: calendar).first)

        #expect(event.title == input.title)
        #expect(event.systemCalendar?.title == "Class calendar")
        #expect(event.systemCalendar?.sourceTitle == "Fixture account")
        #expect(event.localRecordID == nil)
        #expect(event.blocksTime)
        guard case let .timed(start, end) = event.timing else {
            Issue.record("Expected a timed event")
            return
        }
        #expect(start == input.start)
        #expect(end == input.end)
    }

    @Test func allDayEventsKeepCivilDatesAndExcludeTheEndDayAcrossTimeZones() throws {
        let sourceZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let sourceCalendar = makeCalendar(timeZone: sourceZone)
        let calendar = makeCalendar(timeZone: .gmt)
        let first = try date(13, month: 3, in: sourceCalendar)
        let end = try date(15, month: 3, in: sourceCalendar)
        let input = occurrence(start: first, end: end, isAllDay: true, availability: .notSupported)
        let events = SystemCalendarOccurrence.map([input], calendar: calendar, systemTimeZone: sourceZone)
        let engine = CalendarEngine(calendar: calendar)
        let event = try #require(events.first)
        let firstDisplayDay = try date(13, month: 3, in: calendar)
        let lastDisplayDay = try date(14, month: 3, in: calendar)
        let endDisplayDay = try date(15, month: 3, in: calendar)

        #expect(event.isAllDay)
        #expect(!event.blocksTime)
        #expect(engine.events(on: firstDisplayDay, in: events).map(\.id) == [event.id])
        #expect(engine.events(on: lastDisplayDay, in: events).map(\.id) == [event.id])
        #expect(engine.events(on: endDisplayDay, in: events).isEmpty)
    }

    @Test func timedMultiDayEventIsClippedByTheSharedEngine() throws {
        let calendar = makeCalendar()
        let start = try date(20, hour: 23, in: calendar)
        let midnight = try date(21, in: calendar)
        let end = try date(21, hour: 2, in: calendar)
        let events = SystemCalendarOccurrence.map([occurrence(start: start, end: end)], calendar: calendar)
        let engine = CalendarEngine(calendar: calendar)
        let first = try #require(engine.events(on: start, in: events).first)
        let last = try #require(engine.events(on: midnight, in: events).first)

        #expect(first.id == last.id)
        #expect(first.dayInterval == DateInterval(start: start, end: midnight))
        #expect(last.dayInterval == DateInterval(start: midnight, end: end))
    }

    @Test func originalRecurrenceSlotDistinguishesInstancesAndSurvivesMovingOne() throws {
        let calendar = makeCalendar()
        let first = try date(20, hour: 10, in: calendar)
        let next = try date(27, hour: 10, in: calendar)
        let moved = first.addingTimeInterval(7200)
        let initial = occurrence(start: first, end: first.addingTimeInterval(3600), originalOccurrence: first)
        let different = occurrence(start: next, end: next.addingTimeInterval(3600), originalOccurrence: next)
        let edited = occurrence(start: moved, end: moved.addingTimeInterval(3600), originalOccurrence: first)
        let snapshot = SystemCalendarOccurrence.map([initial, different], calendar: calendar)
        let refreshed = SystemCalendarOccurrence.map([edited, different], calendar: calendar)

        #expect(snapshot.count == 2)
        #expect(Set(snapshot.map(\.id)).count == 2)
        #expect(snapshot.map(\.id) == refreshed.map(\.id))
        guard case let .timed(start, _)? = refreshed.first?.timing else {
            Issue.record("Expected moved occurrence")
            return
        }
        #expect(start == moved)
    }

    @Test func repeatedResultsDeduplicateButCopiesOnOtherCalendarsRemain() throws {
        let calendar = makeCalendar()
        let start = try date(20, hour: 10, in: calendar)
        let end = start.addingTimeInterval(3600)
        let original = occurrence(start: start, end: end)
        let another = occurrence(calendarID: "second-calendar", start: start, end: end)
        let empty = occurrence(start: end, end: end)
        let mapped = SystemCalendarOccurrence.map([original, original, another, empty], calendar: calendar)

        #expect(mapped.count == 2)
        #expect(Set(mapped.map(\.id)).count == 2)
        #expect(mapped.map(\.systemCalendar?.id) == ["fixture-calendar", "second-calendar"])
    }

    @Test func localCategoryFilteringKeepsExternalEventsAndBothSourcesBlockAvailability() throws {
        let calendar = makeCalendar()
        let localStart = try date(20, hour: 10, in: calendar)
        let localEnd = try date(20, hour: 11, in: calendar)
        let externalStart = try date(20, hour: 12, in: calendar)
        let externalEnd = try date(20, hour: 13, in: calendar)
        let freeStart = try date(20, hour: 14, in: calendar)
        let freeEnd = try date(20, hour: 15, in: calendar)
        let local = CalendarEvent(id: UUID().uuidString, title: "Local work", category: .work,
                                  timing: .timed(start: localStart, end: localEnd))
        let external = SystemCalendarOccurrence.map([
            occurrence(start: externalStart, end: externalEnd),
            occurrence(itemID: "free", start: freeStart, end: freeEnd, availability: .free)
        ], calendar: calendar)
        let all = [local] + external
        let engine = CalendarEngine(calendar: calendar)
        let visible = engine.events(on: localStart, in: all, visibleCategories: [])
        let availability = engine.availability(on: localStart, blockingEvents: all)

        #expect(local.localRecordID != nil)
        #expect(visible.map(\.id) == external.map(\.id))
        #expect(availability.count == 3)
        #expect(availability.first?.end == localStart)
        #expect(availability.contains(DateInterval(start: localEnd, end: externalStart)))
        #expect(availability.last?.start == externalEnd)
        #expect(availability.last?.contains(freeStart) == true)
    }

    @Test func explicitBusyAllDayEventBlocksThePlanningWindow() throws {
        let calendar = makeCalendar()
        let start = try date(20, in: calendar)
        let end = try date(21, in: calendar)
        let external = SystemCalendarOccurrence.map([
            occurrence(start: start, end: end, isAllDay: true, availability: .busy)
        ], calendar: calendar, systemTimeZone: .gmt)

        #expect(external.first?.blocksTime == true)
        #expect(CalendarEngine(calendar: calendar).availability(on: start, blockingEvents: external).isEmpty)
    }

    @Test func distantDatesUseSeparateBoundedQueriesWithRoomForAdjacentGridDays() throws {
        let calendar = makeCalendar()
        let january = try date(20, in: calendar)
        let february = try date(15, month: 2, in: calendar)
        let june = try date(10, month: 6, in: calendar)
        let first = try date(25, month: 12, year: 2026, in: calendar)
        let final = try date(8, month: 7, in: calendar)
        let scope = SystemCalendarConnection.Scope(calendar: calendar, around: [january, february, june])

        #expect(scope.ranges.count == 2)
        #expect(scope.ranges.first?.start == first)
        #expect(scope.ranges.last?.end == final)
        #expect(scope.ranges.allSatisfy { $0.duration < 80 * 86400 })
    }

    private func occurrence(calendarID: String = "fixture-calendar", itemID: String = "item", start: Date,
                            end: Date, isAllDay: Bool = false, availability: EKEventAvailability = .busy,
                            originalOccurrence: Date? = nil) -> SystemCalendarOccurrence {
        SystemCalendarOccurrence(
            calendar: SystemCalendar(id: calendarID, title: "Class calendar", sourceTitle: "Fixture account",
                                     sourceKind: .calDAV, color: nil),
            itemID: itemID, originalOccurrence: originalOccurrence, title: "Fixture",
            start: start, end: end, isAllDay: isAllDay, availability: availability, location: nil
        )
    }

    private func makeCalendar(timeZone: TimeZone = .gmt) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    private func date(_ day: Int, month: Int = 1, year: Int = 2027, hour: Int = 0, in calendar: Calendar) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }
}
