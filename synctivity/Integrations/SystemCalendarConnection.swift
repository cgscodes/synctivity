import EventKit
import Foundation
import Observation

@MainActor
@Observable
final class SystemCalendarConnection {
    private(set) var authorization = EKEventStore.authorizationStatus(for: .event)
    private(set) var calendars: [SystemCalendar] = []
    private(set) var selectedIDs: Set<String> = []
    private(set) var events: [CalendarEvent] = []
    private(set) var isRequesting = false
    private(set) var requestFailed = false

    private let store = EKEventStore()

    struct Scope: Equatable {
        let calendar: Calendar
        let ranges: [DateInterval]

        init(calendar: Calendar, around dates: [Date]) {
            self.calendar = calendar
            let months = Set(dates.compactMap { calendar.dateInterval(of: .month, for: $0) })
            let padded = months.compactMap { month -> DateInterval? in
                guard let start = calendar.date(byAdding: .day, value: -7, to: month.start),
                      let end = calendar.date(byAdding: .day, value: 7, to: month.end) else { return nil }
                return DateInterval(start: start, end: end)
            }.sorted { $0.start < $1.start }

            // The week grid and adjacent-month dates can overlap two month queries.
            // Keep distant views in separate bounded queries.
            var merged: [DateInterval] = []
            for range in padded {
                if let previous = merged.last, previous.end >= range.start {
                    merged[merged.count - 1] = DateInterval(start: previous.start, end: max(previous.end, range.end))
                } else {
                    merged.append(range)
                }
            }
            ranges = merged
        }
    }

    func requestAccess(in scope: Scope) async {
        guard !isRequesting else { return }
        isRequesting = true
        requestFailed = false
        defer { isRequesting = false }
        do {
            _ = try await store.requestFullAccessToEvents()
        } catch {
            requestFailed = true
        }
        refresh(in: scope)
    }

    func refresh(in scope: Scope, refreshSources: Bool = false) {
        let status = EKEventStore.authorizationStatus(for: .event)
        if authorization != status { authorization = status }
        guard status == .fullAccess else {
            if !calendars.isEmpty { calendars = [] }
            if !events.isEmpty { events = [] }
            return
        }
        if requestFailed { requestFailed = false }
        if refreshSources { store.refreshSourcesIfNecessary() }

        let accessible = store.calendars(for: .event)
        calendars = accessible.map(SystemCalendar.init).sorted {
            ($0.sourceTitle, $0.title, $0.id) < ($1.sourceTitle, $1.title, $1.id)
        }
        let availableIDs = Set(calendars.map(\.id))
        if !selectedIDs.isSubset(of: availableIDs) { selectedIDs.formIntersection(availableIDs) }
        let selected = accessible.filter { selectedIDs.contains($0.calendarIdentifier) }
        guard !selected.isEmpty else {
            if !events.isEmpty { events = [] }
            return
        }
        let selectedCalendars = Dictionary(calendars.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let occurrences = scope.ranges.flatMap { range in
            let predicate = store.predicateForEvents(withStart: range.start, end: range.end, calendars: selected)
            return store.events(matching: predicate).compactMap { event -> SystemCalendarOccurrence? in
                guard let id = event.calendar?.calendarIdentifier,
                      let calendar = selectedCalendars[id] else { return nil }
                return SystemCalendarOccurrence(event, calendar: calendar)
            }
        }
        events = SystemCalendarOccurrence.map(occurrences, calendar: scope.calendar)
    }

    func select(_ calendarID: String, isSelected: Bool, in scope: Scope) {
        if isSelected {
            selectedIDs.insert(calendarID)
        } else {
            selectedIDs.remove(calendarID)
        }
        refresh(in: scope)
    }
}

private extension SystemCalendar {
    init(_ calendar: EKCalendar) {
        id = calendar.calendarIdentifier
        title = calendar.title
        if let source = calendar.source {
            sourceTitle = source.title
            sourceKind = switch source.sourceType {
            case .local: .local
            case .exchange: .exchange
            case .calDAV: .calDAV
            case .subscribed: .subscribed
            case .birthdays: .birthdays
            case .mobileMe: .mobileMe
            @unknown default: .other
            }
        } else {
            sourceTitle = String(localized: "Unknown source")
            sourceKind = .other
        }
        color = calendar.cgColor
    }
}

struct SystemCalendarOccurrence {
    let calendar: SystemCalendar
    let itemID: String
    let originalOccurrence: Date?
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let availability: EKEventAvailability
    let location: String?

    static func map(_ occurrences: [Self], calendar: Calendar, systemTimeZone: TimeZone = NSTimeZone.default) -> [CalendarEvent] {
        var seen = Set<String>()
        var systemCalendar = calendar
        systemCalendar.timeZone = systemTimeZone
        let fields: Set<Calendar.Component> = [.era, .year, .month, .day, .isLeapMonth]

        return occurrences.compactMap { occurrence in
            let start = occurrence.start
            let end = occurrence.end
            guard start < end, start.timeIntervalSinceReferenceDate.isFinite,
                  end.timeIntervalSinceReferenceDate.isFinite else { return nil }

            let timing: CalendarEvent.Timing
            if occurrence.isAllDay {
                let endDay = systemCalendar.startOfDay(for: end)
                let boundary: Date
                if end == endDay {
                    boundary = endDay
                } else {
                    guard let next = systemCalendar.date(byAdding: .day, value: 1, to: endDay) else { return nil }
                    boundary = next
                }
                timing = .allDay(start: systemCalendar.dateComponents(fields, from: start),
                                 end: systemCalendar.dateComponents(fields, from: boundary))
            } else {
                timing = .timed(start: start, end: end)
            }

            let id = occurrence.displayID
            guard seen.insert(id).inserted else { return nil }
            let blocksTime = switch occurrence.availability {
            case .free: false
            case .busy, .tentative, .unavailable: true
            case .notSupported: !occurrence.isAllDay
            @unknown default: !occurrence.isAllDay
            }
            return CalendarEvent(id: id, title: occurrence.title, category: .personal, timing: timing,
                                 location: occurrence.location, blocksTime: blocksTime, systemCalendar: occurrence.calendar)
        }
    }

    private var displayID: String {
        let calendarID = calendar.id
        let slot = originalOccurrence.map { String($0.timeIntervalSinceReferenceDate.bitPattern) } ?? ""
        // Length prefixes keep provider identifiers containing delimiters distinct.
        return "eventkit:\(calendarID.utf8.count):\(calendarID):\(itemID.utf8.count):\(itemID):\(slot)"
    }
}

private extension SystemCalendarOccurrence {
    init?(_ event: EKEvent, calendar: SystemCalendar) {
        guard event.status != .canceled, let start = event.startDate, let end = event.endDate else { return nil }
        let itemID = event.calendarItemIdentifier.isEmpty ? event.eventIdentifier : event.calendarItemIdentifier
        guard let itemID, !itemID.isEmpty else { return nil }
        self.init(
            calendar: calendar,
            itemID: itemID,
            originalOccurrence: event.occurrenceDate ?? (event.hasRecurrenceRules || event.isDetached ? start : nil),
            title: event.title.flatMap { $0.isEmpty ? nil : $0 } ?? String(localized: "Untitled event"),
            start: start, end: end, isAllDay: event.isAllDay,
            availability: event.availability, location: event.location
        )
    }
}
