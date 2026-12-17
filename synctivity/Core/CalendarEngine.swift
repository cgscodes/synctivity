import Foundation

struct CalendarEngine {
    struct Hours {
        let start: Int
        let end: Int

        static let fullDay = Hours(start: 0, end: 24)
        static let planning = Hours(start: 8, end: 22)

        var isValid: Bool { 0 <= start && start < end && end <= 24 }
    }

    struct DayEvent: Identifiable {
        let event: CalendarEvent
        let fullInterval: DateInterval
        let dayInterval: DateInterval

        var id: CalendarEvent.ID { event.id }
    }

    struct Placement: Identifiable {
        let occurrence: DayEvent
        let startHour: Double
        let endHour: Double
        let column: Int
        let columnCount: Int

        var id: CalendarEvent.ID { occurrence.id }
    }

    let calendar: Calendar

    init(calendar: Calendar = .current, firstWeekday: Int = 2) {
        var calendar = calendar
        calendar.firstWeekday = firstWeekday
        self.calendar = calendar
    }

    func week(containing date: Date) -> [Date] {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { return [] }
        return (0..<7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: start).map { calendar.startOfDay(for: $0) }
        }
    }

    func startOfMonth(containing date: Date) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    func weeksInMonth(containing date: Date) -> [[Date]] {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return [] }
        var weeks: [[Date]] = []
        var cursor = month.start
        while cursor < month.end,
              let weekInterval = calendar.dateInterval(of: .weekOfYear, for: cursor) {
            weeks.append(week(containing: cursor))
            cursor = weekInterval.end
        }
        return weeks
    }

    func assignments(dueOn date: Date, in assignments: [AcademicAssignment]) -> [AcademicAssignment] {
        assignments.filter { calendar.isDate($0.dueDate, inSameDayAs: date) }
            .sorted { ($0.dueDate, $0.id) < ($1.dueDate, $1.id) }
    }

    func day(containing date: Date) -> DateInterval? {
        calendar.dateInterval(of: .day, for: date)
    }

    func move(_ date: Date, by amount: Int, in component: Calendar.Component) -> Date {
        calendar.date(byAdding: component, value: amount, to: date)
            .map { calendar.startOfDay(for: $0) } ?? date
    }

    func events(on date: Date, in events: [CalendarEvent],
                visibleCategories: Set<CalendarCategory> = Set(CalendarCategory.allCases)) -> [DayEvent] {
        guard let day = day(containing: date) else { return [] }
        return events.compactMap { event -> DayEvent? in
            guard event.systemCalendar != nil || visibleCategories.contains(event.category),
                  let interval = interval(for: event),
                  let clipped = intersection(interval, day) else { return nil }
            return DayEvent(event: event, fullInterval: interval, dayInterval: clipped)
        }
        .sorted {
            ($0.fullInterval.start, $0.fullInterval.end, $0.id)
                < ($1.fullInterval.start, $1.fullInterval.end, $1.id)
        }
    }

    func placements(for occurrences: [DayEvent], on date: Date, visibleHours: Hours) -> [Placement] {
        guard visibleHours.isValid, let day = day(containing: date) else { return [] }
        let start = Double(visibleHours.start)
        let end = Double(visibleHours.end)
        var group: [(occurrence: DayEvent, start: Double, end: Double, column: Int)] = []
        var columnEnds: [Double] = []
        var result: [Placement] = []

        func finishGroup() {
            for item in group {
                result.append(Placement(occurrence: item.occurrence, startHour: item.start - start,
                                        endHour: item.end - start, column: item.column,
                                        columnCount: columnEnds.count))
            }
            group.removeAll(keepingCapacity: true)
            columnEnds.removeAll(keepingCapacity: true)
        }

        let sorted = occurrences.sorted {
            ($0.dayInterval.start, $0.fullInterval.end, $0.id)
                < ($1.dayInterval.start, $1.fullInterval.end, $1.id)
        }
        for occurrence in sorted where !occurrence.event.isAllDay {
            let lower = max(start, wallHour(at: occurrence.dayInterval.start, in: day))
            let upper = min(end, wallHour(at: occurrence.dayInterval.end, in: day))
            guard lower < upper else { continue }

            // An empty active set ends the connected overlap group.
            if columnEnds.allSatisfy({ $0 <= lower }) { finishGroup() }
            let column = columnEnds.firstIndex(where: { $0 <= lower }) ?? columnEnds.count
            if column == columnEnds.count {
                columnEnds.append(upper)
            } else {
                columnEnds[column] = upper
            }
            group.append((occurrence, lower, upper, column))
        }
        finishGroup()
        return result
    }

    func currentHour(at date: Date, on dayDate: Date, visibleHours: Hours) -> Double? {
        guard visibleHours.isValid, let day = day(containing: dayDate),
              day.start <= date, date < day.end else { return nil }
        let hour = wallHour(at: date, in: day)
        guard Double(visibleHours.start) <= hour, hour < Double(visibleHours.end) else { return nil }
        return hour - Double(visibleHours.start)
    }

    func availability(on date: Date, hours: Hours = .planning, blockingEvents: [CalendarEvent],
                      minimumDuration: TimeInterval = 0) -> [DateInterval] {
        guard hours.isValid, let day = day(containing: date),
              let start = boundary(at: hours.start, in: day),
              let end = boundary(at: hours.end, in: day), start < end else { return [] }
        return availability(in: DateInterval(start: start, end: end), blockingEvents: blockingEvents,
                            minimumDuration: minimumDuration)
    }

    func availability(in window: DateInterval, blockingEvents: [CalendarEvent],
                      minimumDuration: TimeInterval = 0) -> [DateInterval] {
        let busy = blockingEvents.compactMap { event -> DateInterval? in
            guard event.blocksTime, let interval = interval(for: event) else { return nil }
            return intersection(interval, window)
        }
        .sorted { $0.start < $1.start }

        var result: [DateInterval] = []
        var cursor = window.start

        func appendGap(endingAt end: Date) {
            if cursor < end, end.timeIntervalSince(cursor) >= minimumDuration {
                result.append(DateInterval(start: cursor, end: end))
            }
        }

        for interval in busy {
            appendGap(endingAt: interval.start)
            cursor = max(cursor, interval.end)
        }
        appendGap(endingAt: window.end)
        return result
    }

    func interval(for event: CalendarEvent) -> DateInterval? {
        switch event.timing {
        case let .timed(start, end):
            guard start < end else { return nil }
            return DateInterval(start: start, end: end)
        case let .allDay(start, end):
            guard let start = civilDay(start), let end = civilDay(end), start < end else { return nil }
            return DateInterval(start: start, end: end)
        }
    }

    private func civilDay(_ components: DateComponents) -> Date? {
        guard let year = components.year, let month = components.month, let day = components.day else { return nil }
        var civil = DateComponents(era: components.era, year: year, month: month, day: day)
        civil.isLeapMonth = components.isLeapMonth
        guard let date = calendar.date(from: civil) else { return nil }
        let resolved = calendar.dateComponents([.era, .year, .month, .day, .isLeapMonth], from: date)
        guard resolved.year == year, resolved.month == month, resolved.day == day,
              components.era == nil || components.era == resolved.era,
              components.isLeapMonth == nil || components.isLeapMonth == resolved.isLeapMonth else { return nil }
        return calendar.startOfDay(for: date)
    }

    private func intersection(_ first: DateInterval, _ second: DateInterval) -> DateInterval? {
        let start = max(first.start, second.start)
        let end = min(first.end, second.end)
        guard start < end else { return nil }
        return DateInterval(start: start, end: end)
    }

    private func boundary(at hour: Int, in day: DateInterval) -> Date? {
        if hour == 0 { return day.start }
        if hour == 24 { return day.end }
        guard let time = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day.start,
                                       matchingPolicy: .nextTime, repeatedTimePolicy: .first),
              time < day.end else { return nil }
        return time
    }

    private func wallHour(at date: Date, in day: DateInterval) -> Double {
        if date < day.start { return 0 }
        if date >= day.end { return 24 }

        let zone = calendar.timeZone
        let clock = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        let seconds = Double((clock.hour ?? 0) * 3600 + (clock.minute ?? 0) * 60 + (clock.second ?? 0))
            + Double(clock.nanosecond ?? 0) / 1_000_000_000

        // Keep the spring gap on the grid. Compress both occurrences of the repeated
        // autumn interval into one band so positions still increase in absolute time.
        if let transition = zone.nextDaylightSavingTimeTransition(after: day.start), transition < day.end {
            let fold = Double(zone.secondsFromGMT(for: transition.addingTimeInterval(-1))
                              - zone.secondsFromGMT(for: transition))
            if fold > 0 {
                let firstRepeatedTime = transition.addingTimeInterval(-fold)
                let elapsed = date.timeIntervalSince(firstRepeatedTime)
                if (0..<(2 * fold)).contains(elapsed) {
                    let clockAtStart = elapsed < fold ? seconds - elapsed : seconds - (elapsed - fold)
                    return (clockAtStart + elapsed / 2) / 3600
                }
            }
        }
        return seconds / 3600
    }
}
