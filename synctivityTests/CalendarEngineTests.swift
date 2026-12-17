import Foundation
import Testing
@testable import synctivity

@MainActor
struct CalendarEngineTests {
    @Test func `Weeks contain seven days and default to Monday`() throws {
        let engine = try makeEngine()
        let date = try makeDate(2026, 12, 16, using: engine)
        let days = engine.week(containing: date)
        #expect(days.count == 7)
        #expect(days.first == (try makeDate(2026, 12, 14, using: engine)))
        #expect(days.last == (try makeDate(2026, 12, 20, using: engine)))
        let sundayFirst = CalendarEngine(calendar: engine.calendar, firstWeekday: 1)
        #expect(sundayFirst.week(containing: date).first == (try makeDate(2026, 12, 13, using: engine)))
    }

    @Test func `Week navigation crosses months and years in both directions`() throws {
        let engine = try makeEngine()
        let december = try makeDate(2026, 12, 30, using: engine)
        let january = try makeDate(2027, 1, 6, using: engine)
        #expect(engine.move(december, by: 1, in: .weekOfYear) == january)
        #expect(engine.move(january, by: -1, in: .weekOfYear) == december)
        #expect(engine.week(containing: december).last == (try makeDate(2027, 1, 3, using: engine)))
        let august = try makeDate(2026, 8, 28, using: engine)
        #expect(engine.move(august, by: 1, in: .weekOfYear) == (try makeDate(2026, 9, 4, using: engine)))
    }

    @Test func `Leap day is generated and supports day navigation`() throws {
        let engine = try makeEngine()
        let leapDay = try makeDate(2024, 2, 29, using: engine)
        let march = try makeDate(2024, 3, 1, using: engine)
        #expect(engine.week(containing: march).contains(leapDay))
        #expect(engine.move(leapDay, by: 1, in: .day) == march)
    }

    @Test(arguments: [
        (2024, 2, 29, 2, 5),
        (2026, 2, 28, 1, 4),
        (2026, 8, 31, 2, 6),
        (2026, 3, 31, 2, 6)
    ])
    func `Month grids include every local date and fill complete weeks`(
        year: Int, month: Int, length: Int, firstWeekday: Int, weekCount: Int
    ) throws {
        let local = try makeEngine("America/New_York")
        let engine = CalendarEngine(calendar: local.calendar, firstWeekday: firstWeekday)
        let first = try makeDate(year, month, 1, using: engine)
        let last = try makeDate(year, month, length, using: engine)
        let weeks = engine.weeksInMonth(containing: last)
        let dates = weeks.flatMap { $0 }
        let inMonth = dates.filter { engine.calendar.isDate($0, equalTo: first, toGranularity: .month) }

        #expect(weeks.count == weekCount)
        #expect(weeks.allSatisfy { $0.count == 7 })
        #expect(inMonth.map { engine.calendar.component(.day, from: $0) } == Array(1...length))
        #expect(dates.first == engine.week(containing: first).first)
        #expect(dates.last == engine.week(containing: last).last)
        #expect(zip(dates, dates.dropFirst()).allSatisfy {
            engine.move($0.0, by: 1, in: .day) == $0.1
        })
    }

    @Test func `Month navigation and grid spillover cross the year boundary`() throws {
        let engine = try makeEngine()
        let selected = try makeDate(2026, 12, 31, using: engine)
        let december = try makeDate(2026, 12, 1, using: engine)
        let january = try makeDate(2027, 1, 1, using: engine)

        #expect(engine.startOfMonth(containing: selected) == december)
        #expect(engine.move(december, by: 1, in: .month) == january)
        #expect(engine.move(january, by: -1, in: .month) == december)
        #expect(engine.weeksInMonth(containing: december).first?.first ==
                (try makeDate(2026, 11, 30, using: engine)))
        #expect(engine.weeksInMonth(containing: december).last?.last ==
                (try makeDate(2027, 1, 3, using: engine)))
        #expect(engine.weeksInMonth(containing: january).first?.first ==
                (try makeDate(2026, 12, 28, using: engine)))
    }

    @Test func `Selected dates use the same anchored sample schedule across months`() throws {
        let engine = try makeEngine("America/New_York")
        let reference = try makeDate(2026, 12, 31, using: engine)
        let schedule = SampleSchedule(referenceDate: reference, calendar: engine.calendar)
        let january = engine.move(engine.startOfMonth(containing: reference), by: 1, in: .month)

        #expect(engine.events(on: january, in: schedule.events).map(\.id) ==
                ["campus-exhibition", "coffee-with-maya"])
        #expect(engine.events(on: engine.move(january, by: 1, in: .day), in: schedule.events).map(\.id) ==
                ["algorithms-review"])
        #expect(engine.events(on: january, in: schedule.events, visibleCategories: [.personal]).map(\.id) ==
                ["coffee-with-maya"])
        #expect(engine.events(on: engine.move(january, by: 1, in: .month), in: schedule.events).isEmpty)
    }

    @Test func `Assignment deadlines match and sort by their local due date`() throws {
        let utc = try makeEngine()
        let local = try makeEngine("America/New_York")
        let earlier = try makeDate(2027, 1, 1, hour: 1, using: utc)
        let later = try makeDate(2027, 1, 1, hour: 4, using: utc)
        let nextDay = try makeDate(2027, 1, 1, hour: 5, using: utc)
        let assignments = [
            AcademicAssignment(id: "later", title: "Later", courseID: "course", dueDate: later),
            AcademicAssignment(id: "earlier", title: "Earlier", courseID: "course", dueDate: earlier),
            AcademicAssignment(id: "midnight", title: "Midnight", courseID: "course", dueDate: nextDay)
        ]
        let december = try makeDate(2026, 12, 31, using: local)
        let january = try makeDate(2027, 1, 1, using: local)

        #expect(local.assignments(dueOn: december, in: assignments).map(\.id) == ["earlier", "later"])
        #expect(local.assignments(dueOn: january, in: assignments).map(\.id) == ["midnight"])
        #expect(utc.assignments(dueOn: january, in: assignments).map(\.id) == ["earlier", "later", "midnight"])
    }

    @Test(arguments: [
        (9, 0, 60, 1.0, 2.0),
        (9, 30, 30, 1.5, 2.0),
        (10, 15, 150, 2.25, 4.75),
        (7, 30, 60, 0.0, 0.5),
        (19, 45, 60, 11.75, 12.0)
    ])
    func `Timed placements use actual minutes and clip to the grid`(
        hour: Int, minute: Int, duration: Int, expectedStart: Double, expectedEnd: Double
    ) throws {
        let engine = try makeEngine()
        let day = try makeDate(2026, 12, 16, using: engine)
        let event = try timed("event", on: day, hour: hour, minute: minute, duration: duration, using: engine)
        let placement = try #require(layout([event], on: day, using: engine).first)
        #expect(placement.startHour == expectedStart)
        #expect(placement.endHour == expectedEnd)
        #expect(placement.occurrence.fullInterval.duration == Double(duration) * 60)
    }

    @Test func `Events outside the grid and invalid intervals produce no placements`() throws {
        let engine = try makeEngine()
        let day = try makeDate(2026, 12, 16, using: engine)
        let events = try [
            timed("early", on: day, hour: 7, duration: 60, using: engine),
            timed("late", on: day, hour: 20, duration: 60, using: engine),
            timed("empty", on: day, hour: 10, duration: 0, using: engine),
            timed("reversed", on: day, hour: 11, duration: -15, using: engine)
        ]
        #expect(engine.events(on: day, in: events).map(\.id) == ["early", "late"])
        #expect(layout(events, on: day, using: engine).isEmpty)
    }

    @Test func `Overnight events retain their ID and clip at midnight`() throws {
        let engine = try makeEngine()
        let day = try makeDate(2026, 12, 16, using: engine)
        let tomorrow = engine.move(day, by: 1, in: .day)
        let overnight = try timed("overnight", on: day, hour: 19, duration: 14 * 60, using: engine)
        let endingAtMidnight = try timed("ends", on: day, hour: 23, duration: 60, using: engine)
        let first = try #require(engine.events(on: day, in: [overnight]).first)
        let second = try #require(engine.events(on: tomorrow, in: [endingAtMidnight, overnight]).first)
        #expect(first.id == second.id)
        #expect(first.dayInterval.end == tomorrow)
        #expect(second.dayInterval.start == tomorrow)
        #expect(engine.events(on: tomorrow, in: [endingAtMidnight]).isEmpty)
        #expect(layout([overnight], on: day, using: engine).first?.endHour == 12)
        #expect(layout([overnight], on: tomorrow, using: engine).first?.startHour == 0)
        #expect(layout([overnight], on: tomorrow, using: engine).first?.endHour == 1)
    }

    @Test func `Overlap groups reuse the lowest free column and reset across gaps`() throws {
        let engine = try makeEngine()
        let day = try makeDate(2026, 12, 16, using: engine)
        let events = try [
            timed("a", on: day, hour: 9, duration: 60, using: engine),
            timed("b", on: day, hour: 9, minute: 30, duration: 60, using: engine),
            timed("c", on: day, hour: 10, duration: 60, using: engine),
            timed("d", on: day, hour: 11, duration: 60, using: engine),
            timed("e", on: day, hour: 14, duration: 60, using: engine)
        ]
        let placements = layout(events, on: day, using: engine)
        #expect(placements.map(\.id) == ["a", "b", "c", "d", "e"])
        #expect(placements.map(\.column) == [0, 1, 0, 0, 0])
        #expect(placements.map(\.columnCount) == [2, 2, 2, 1, 1])
    }

    @Test func `Identical starts use stable tie breakers and three columns`() throws {
        let engine = try makeEngine()
        let day = try makeDate(2026, 12, 16, using: engine)
        let events = try ["z", "a", "m"].map { try timed($0, on: day, hour: 9, duration: 60, using: engine) }
        let placements = layout(events, on: day, using: engine)
        let reversed = layout(Array(events.reversed()), on: day, using: engine)
        #expect(placements.map(\.id) == ["a", "m", "z"])
        #expect(placements.map(\.column) == [0, 1, 2])
        #expect(placements.map(\.columnCount) == [3, 3, 3])
        #expect(placements.map(\.id) == reversed.map(\.id))
        #expect(placements.map(\.column) == reversed.map(\.column))
        #expect(layout(Array(events.prefix(2)), on: day, using: engine).map(\.columnCount) == [2, 2])
    }

    @Test func `Availability handles an empty or completely occupied window`() throws {
        let engine = try makeEngine()
        let day = try makeDate(2026, 12, 16, using: engine)
        let busy = try timed("full", on: day, hour: 7, duration: 16 * 60, using: engine)
        let expected = try windows([(8, 22)], on: day, using: engine)
        #expect(engine.availability(on: day, blockingEvents: []) == expected)
        #expect(engine.availability(on: day, blockingEvents: [busy]).isEmpty)
    }

    @Test func `Availability sorts, merges and clips busy intervals`() throws {
        let engine = try makeEngine()
        let day = try makeDate(2026, 12, 16, using: engine)
        let events = try [
            timed("after", on: day, hour: 22, duration: 75, using: engine),
            timed("late", on: day, hour: 20, duration: 180, using: engine),
            timed("adjacent", on: day, hour: 11, duration: 60, using: engine),
            timed("overlap", on: day, hour: 10, duration: 60, using: engine),
            timed("morning", on: day, hour: 9, duration: 90, using: engine),
            timed("before", on: day, hour: 6, duration: 60, using: engine),
            timed("invalid", on: day, hour: 14, duration: 0, using: engine)
        ]
        let expected = try windows([(8, 9), (12, 20)], on: day, using: engine)
        #expect(engine.availability(on: day, blockingEvents: events) == expected)
        #expect(engine.availability(on: day, blockingEvents: events, minimumDuration: 3601) == Array(expected.dropFirst()))
        #expect(engine.availability(on: day, hours: .init(start: 12, end: 20), blockingEvents: events) == Array(expected.dropFirst()))
        #expect(engine.availability(on: day, hours: .init(start: 20, end: 12), blockingEvents: events).isEmpty)
    }

    @Test func `Visibility does not remove blocking events from availability`() throws {
        let engine = try makeEngine()
        let day = try makeDate(2026, 12, 16, using: engine)
        let hidden = try timed("hidden", on: day, hour: 9, duration: 60, using: engine)
        let nonblocking = try timed("deadline", on: day, hour: 10, duration: 60, blocksTime: false, using: engine)
        let events = [hidden, nonblocking]
        let categories: Set<CalendarCategory> = [.personal, .study]
        #expect(engine.events(on: day, in: events, visibleCategories: categories).isEmpty)
        #expect(engine.availability(on: day, blockingEvents: events) == (try windows([(8, 9), (10, 22)], on: day, using: engine)))
    }

    @Test func `Multi-day all-day events use exclusive civil dates across time zones`() throws {
        let event = CalendarEvent(id: "all-day", title: "All day", category: .study,
                                  timing: .allDay(start: DateComponents(year: 2026, month: 3, day: 7),
                                                  end: DateComponents(year: 2026, month: 3, day: 9)))
        for zone in ["America/New_York", "Asia/Tokyo"] {
            let engine = try makeEngine(zone)
            let saturday = try makeDate(2026, 3, 7, using: engine)
            let sunday = try makeDate(2026, 3, 8, using: engine)
            let monday = try makeDate(2026, 3, 9, using: engine)
            #expect(engine.events(on: saturday, in: [event]).map(\.id) == ["all-day"])
            #expect(engine.events(on: sunday, in: [event]).map(\.id) == ["all-day"])
            #expect(engine.events(on: monday, in: [event]).isEmpty)
            #expect(layout([event], on: sunday, using: engine).isEmpty)
            #expect(engine.availability(on: sunday, blockingEvents: [event]) == (try windows([(8, 22)], on: sunday, using: engine)))
            let blocking = CalendarEvent(id: "blocking", title: "Blocking", category: .work,
                                         timing: event.timing, blocksTime: true)
            #expect(engine.availability(on: sunday, blockingEvents: [blocking]).isEmpty)
        }
    }

    @Test func `A timed instant lands on the correct local day and wall hour`() throws {
        let utc = try makeEngine()
        let newYork = try makeEngine("America/New_York")
        let day = try makeDate(2026, 12, 16, using: utc)
        let event = try timed("zoned", on: day, hour: 2, duration: 60, using: utc)
        let localDay = try makeDate(2026, 12, 15, using: newYork)
        #expect(utc.events(on: day, in: [event]).map(\.id) == ["zoned"])
        #expect(newYork.events(on: localDay, in: [event]).map(\.id) == ["zoned"])
        #expect(newYork.events(on: newYork.move(localDay, by: 1, in: .day), in: [event]).isEmpty)
        let instant = try makeDate(2026, 12, 16, hour: 15, using: utc)
        #expect(newYork.currentHour(at: instant, on: instant, visibleHours: .init(start: 8, end: 20)) == 2)
        #expect(newYork.currentHour(at: instant, on: localDay, visibleHours: .init(start: 8, end: 20)) == nil)
        #expect(newYork.currentHour(at: instant, on: instant, visibleHours: .init(start: 11, end: 20)) == nil)
    }

    @Test func `Spring transition preserves the clock gap and elapsed availability`() throws {
        let engine = try makeEngine("America/New_York")
        let day = try makeDate(2026, 3, 8, using: engine)
        let interval = try #require(engine.day(containing: day))
        #expect(interval.duration == 23 * 3600)
        let event = try timed("spring", on: day, hour: 1, minute: 30, duration: 60, using: engine)
        let placements = layout([event], on: day, hours: .init(start: 0, end: 24), using: engine)
        #expect(placements.first?.startHour == 1.5)
        #expect(placements.first?.endHour == 3.5)
        let free = engine.availability(on: day, hours: .init(start: 1, end: 4), blockingEvents: [event])
        #expect(free.map(\.duration) == [1800, 1800])
        let previous = engine.move(day, by: -1, in: .weekOfYear)
        #expect(engine.move(previous, by: 1, in: .weekOfYear) == day)
        #expect(engine.week(containing: day).last == day)
    }

    @Test func `Autumn transition orders repeated times and keeps actual durations`() throws {
        let engine = try makeEngine("America/New_York")
        let day = try makeDate(2026, 11, 1, using: engine)
        let interval = try #require(engine.day(containing: day))
        #expect(interval.duration == 25 * 3600)
        let first = try timed("first", on: day, hour: 1, minute: 30, duration: 30, using: engine)
        let utc = try makeEngine()
        let secondStart = try makeDate(2026, 11, 1, hour: 6, using: utc)
        let second = CalendarEvent(id: "second", title: "Second", category: .work,
                                   timing: .timed(start: secondStart, end: secondStart.addingTimeInterval(1800)))
        let placements = layout([second, first], on: day, hours: .init(start: 0, end: 24), using: engine)
        #expect(placements.map(\.id) == ["first", "second"])
        #expect(placements.map(\.startHour) == [1.25, 1.5])
        #expect(placements.map(\.endHour) == [1.5, 1.75])
        #expect(placements.map(\.columnCount) == [1, 1])
        #expect(engine.availability(on: day, hours: .init(start: 0, end: 24),
                                    blockingEvents: [first, second]).map(\.duration).reduce(0, +) == 24 * 3600)
    }

    @Test func `A skipped midnight starts the grid at the first valid wall time`() throws {
        let engine = try makeEngine("America/Sao_Paulo")
        let date = try makeDate(2018, 11, 4, hour: 12, using: engine)
        let day = try #require(engine.day(containing: date))
        let hours = CalendarEngine.Hours(start: 0, end: 24)
        let event = CalendarEvent(id: "early", title: "Early", category: .work,
                                  timing: .timed(start: day.start, end: day.start.addingTimeInterval(3600)))
        #expect(day.duration == 23 * 3600)
        #expect(engine.currentHour(at: day.start, on: date, visibleHours: hours) == 1)
        let placement = try #require(layout([event], on: date, hours: hours, using: engine).first)
        #expect(placement.startHour == 1)
        #expect(placement.endHour == 2)
    }

    @Test(arguments: [
        (0, 0, 0.0),
        (2, 15, 2.25),
        (8, 30, 8.5),
        (15, 45, 15.75),
        (23, 30, 23.5)
    ])
    func `Full-day events and the time marker share the same clock position`(
        hour: Int, minute: Int, expected: Double
    ) throws {
        let engine = try makeEngine("America/New_York")
        let day = try makeDate(2026, 12, 16, using: engine)
        let event = try timed("event", on: day, hour: hour, minute: minute, duration: 30, using: engine)
        let placement = try #require(layout([event], on: day, hours: .fullDay, using: engine).first)
        let now = placement.occurrence.fullInterval.start
        #expect(placement.startHour == expected)
        #expect(placement.endHour == expected + 0.5)
        #expect(engine.currentHour(at: now, on: day, visibleHours: .fullDay) == placement.startHour)
    }

    @Test func `Following midnight starts a new grid day`() throws {
        let engine = try makeEngine("America/New_York")
        let day = try makeDate(2026, 12, 16, using: engine)
        let tomorrow = engine.move(day, by: 1, in: .day)
        let event = try timed("overnight", on: day, hour: 23, minute: 45, duration: 45, using: engine)
        #expect(layout([event], on: day, hours: .fullDay, using: engine).first?.endHour == 24)
        #expect(layout([event], on: tomorrow, hours: .fullDay, using: engine).first?.startHour == 0)
        #expect(layout([event], on: tomorrow, hours: .fullDay, using: engine).first?.endHour == 0.5)
        #expect(engine.currentHour(at: tomorrow, on: day, visibleHours: .fullDay) == nil)
        #expect(engine.currentHour(at: tomorrow, on: tomorrow, visibleHours: .fullDay) == 0)
    }

    @Test func `The time marker belongs only to its local date and displayed week`() throws {
        let utc = try makeEngine()
        let engine = try makeEngine("America/New_York")
        let now = try #require(utc.calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 4, minute: 45)))
        let sunday = try makeDate(2026, 12, 13, using: engine)
        let monday = engine.move(sunday, by: 1, in: .day)
        let currentWeek = engine.week(containing: sunday)
        let nextWeek = engine.week(containing: monday)
        #expect(currentWeek.compactMap { engine.currentHour(at: now, on: $0, visibleHours: .fullDay) } == [23.75])
        #expect(nextWeek.allSatisfy { engine.currentHour(at: now, on: $0, visibleHours: .fullDay) == nil })
    }

    @Test func `The spring-forward marker follows the same wall clock as events`() throws {
        let engine = try makeEngine("America/New_York")
        let day = try makeDate(2026, 3, 8, using: engine)
        let event = try timed("spring", on: day, hour: 1, minute: 45, duration: 30, using: engine)
        let placement = try #require(layout([event], on: day, hours: .fullDay, using: engine).first)
        let interval = placement.occurrence.fullInterval
        #expect(engine.currentHour(at: interval.start, on: day, visibleHours: .fullDay) == 1.75)
        #expect(engine.currentHour(at: interval.end, on: day, visibleHours: .fullDay) == 3.25)
        #expect(placement.endHour == 3.25)
    }

    @Test func `The repeated autumn hour keeps event and marker positions in order`() throws {
        let utc = try makeEngine()
        let engine = try makeEngine("America/New_York")
        let day = try makeDate(2026, 11, 1, using: engine)
        let repeated = try [5, 6].map { hour in
            try #require(utc.calendar.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: hour, minute: 30)))
        }
        let events = repeated.enumerated().map { index, start in
            CalendarEvent(id: "autumn-\(index)", title: "Autumn", category: .work,
                          timing: .timed(start: start, end: start.addingTimeInterval(900)))
        }
        let markers = repeated.compactMap { engine.currentHour(at: $0, on: day, visibleHours: .fullDay) }
        #expect(markers == [1.25, 1.75])
        #expect(layout(events, on: day, hours: .fullDay, using: engine).map(\.startHour) == markers)
    }

    @Test func `Full-day display leaves availability within its own planning window`() throws {
        let engine = try makeEngine()
        let day = try makeDate(2026, 12, 16, using: engine)
        let events = try [
            timed("early", on: day, hour: 2, duration: 30, using: engine),
            timed("late", on: day, hour: 23, duration: 30, using: engine)
        ]
        #expect(layout(events, on: day, hours: .fullDay, using: engine).map(\.startHour) == [2, 23])
        let defaultAvailability = try windows([(8, 22)], on: day, using: engine)
        let customAvailability = try windows([(9, 17)], on: day, using: engine)
        #expect(engine.availability(on: day, blockingEvents: events) == defaultAvailability)
        #expect(engine.availability(on: day, hours: .init(start: 9, end: 17), blockingEvents: events) == customAvailability)
    }

    private func makeEngine(_ zone: String = "UTC") throws -> CalendarEngine {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = try #require(TimeZone(identifier: zone))
        return CalendarEngine(calendar: calendar)
    }

    private func makeDate(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, using engine: CalendarEngine) throws -> Date {
        try #require(engine.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    private func timed(_ id: String, on day: Date, hour: Int, minute: Int = 0, duration: Int,
                       blocksTime: Bool = true, using engine: CalendarEngine) throws -> CalendarEvent {
        let start = try #require(engine.calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day,
                                                     matchingPolicy: .strict, repeatedTimePolicy: .first))
        return CalendarEvent(id: id, title: id, category: .work,
                             timing: .timed(start: start, end: start.addingTimeInterval(Double(duration) * 60)),
                             blocksTime: blocksTime)
    }

    private func layout(_ events: [CalendarEvent], on day: Date, hours: CalendarEngine.Hours = .init(start: 8, end: 20),
                        using engine: CalendarEngine) -> [CalendarEngine.Placement] {
        engine.placements(for: engine.events(on: day, in: events), on: day, visibleHours: hours)
    }

    private func windows(_ hours: [(Int, Int)], on day: Date, using engine: CalendarEngine) throws -> [DateInterval] {
        try hours.map { startHour, endHour in
            let start = try #require(engine.calendar.date(bySettingHour: startHour, minute: 0, second: 0, of: day))
            let end = try #require(engine.calendar.date(bySettingHour: endHour, minute: 0, second: 0, of: day))
            return DateInterval(start: start, end: end)
        }
    }
}
