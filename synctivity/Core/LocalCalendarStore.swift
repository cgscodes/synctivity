import Foundation
import SwiftData

@Model
final class LocalCourse {
    @Attribute(.unique) private(set) var id: UUID
    var code: String
    var title: String

    @Relationship(inverse: \LocalAssignment.course) var assignments: [LocalAssignment] = []
    @Relationship(inverse: \LocalEvent.course) var events: [LocalEvent] = []

    init(code: String, title: String) {
        id = UUID()
        self.code = code
        self.title = title
    }

    var course: Course { Course(id: id.uuidString, code: code, title: title) }
}

@Model
final class LocalAssignment {
    @Attribute(.unique) private(set) var id: UUID
    var title: String
    var dueDate: Date
    var workflowStatusRaw: String?
    var course: LocalCourse?

    @Relationship(inverse: \LocalEvent.assignment) var studySessions: [LocalEvent] = []

    init(title: String, dueDate: Date, course: LocalCourse) {
        id = UUID()
        self.title = title
        self.dueDate = dueDate
        self.course = course
    }

    var workflowStatus: AssignmentStatus {
        get { workflowStatusRaw.flatMap(AssignmentStatus.init(rawValue:)) ?? .notStarted }
        set { workflowStatusRaw = newValue == .notStarted ? nil : newValue.rawValue }
    }

    var assignment: AcademicAssignment {
        AcademicAssignment(id: id.uuidString, title: title, courseID: course?.id.uuidString,
                           dueDate: dueDate, status: workflowStatus)
    }
}

@Model
final class LocalEvent {
    @Attribute(.unique) private(set) var id: UUID
    var title: String
    var start: Date
    var end: Date
    var isAllDay: Bool
    var category: CalendarCategory
    var notes: String?
    var course: LocalCourse?
    var assignment: LocalAssignment?

    fileprivate init(title: String, start: Date, end: Date, isAllDay: Bool,
                     category: CalendarCategory, notes: String?) {
        id = UUID()
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.category = category
        self.notes = notes
    }

    func event(in calendar: Calendar) -> CalendarEvent {
        let timing: CalendarEvent.Timing = isAllDay
            ? .allDay(start: Self.displayDay(start, in: calendar), end: Self.displayDay(end, in: calendar))
            : .timed(start: start, end: end)
        return CalendarEvent(id: id.uuidString, title: title, category: category, timing: timing, notes: notes)
    }

    fileprivate static func find(_ id: UUID, in context: ModelContext) throws -> LocalEvent {
        var descriptor = FetchDescriptor<LocalEvent>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        guard let event = try context.fetch(descriptor).first, !event.isDeleted else {
            throw EventEditError.eventUnavailable
        }
        return event
    }

    // A UTC Gregorian midnight encodes a civil day. It is never displayed as an instant.
    fileprivate static let civilCalendar = gregorianCalendar(in: .gmt)
    private static let civilFields: Set<Calendar.Component> = [.era, .year, .month, .day, .isLeapMonth]

    fileprivate static func storedDay(_ date: Date, in calendar: Calendar) -> Date? {
        let local = gregorianCalendar(in: calendar.timeZone)
        let components = local.dateComponents(civilFields, from: date)
        return civilCalendar.date(from: components)
    }

    private static func displayDay(_ storedDay: Date, in calendar: Calendar) -> DateComponents {
        let components = civilCalendar.dateComponents(civilFields, from: storedDay)
        let local = gregorianCalendar(in: calendar.timeZone)
        guard let day = local.date(from: components),
              local.dateComponents(civilFields, from: day) == components else { return DateComponents() }
        return calendar.dateComponents(civilFields, from: day)
    }

    private static func gregorianCalendar(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}

@MainActor
enum LocalCalendarStore {
    static func makeContainer(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let schema = Schema([LocalEvent.self, LocalCourse.self, LocalAssignment.self])
        let configuration: ModelConfiguration
        if let url {
            configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        } else {
            configuration = ModelConfiguration(
                "Synctivity", schema: schema, isStoredInMemoryOnly: inMemory,
                groupContainer: .none, cloudKitDatabase: .none
            )
        }
        let container = try ModelContainer(for: schema, configurations: configuration)
        container.mainContext.autosaveEnabled = false
        return container
    }

    static func commit(_ context: ModelContext) throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

enum EventEditError: Error, Equatable {
    case titleRequired
    case invalidDateRange
    case eventUnavailable
    case eventChanged
}

struct EventDraft: Equatable {
    var title = ""
    var start: Date
    var end: Date
    var isAllDay = false
    var category: CalendarCategory = .personal
    var notes = ""

    init(on day: Date, calendar: Calendar, now: Date = .now) {
        let hour = calendar.isDate(day, inSameDayAs: now) ? min(calendar.component(.hour, from: now) + 1, 23) : 9
        start = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
        end = start.addingTimeInterval(3600)
    }

    init(occurrence: CalendarEngine.DayEvent, calendar: Calendar) {
        let event = occurrence.event
        let interval = occurrence.fullInterval
        title = event.title
        start = interval.start
        isAllDay = event.isAllDay
        end = isAllDay ? calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.start : interval.end
        category = event.category
        notes = event.notes ?? ""
    }

    func validationError(in calendar: Calendar) -> EventEditError? {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .titleRequired }
        return dates(in: calendar) == nil ? .invalidDateRange : nil
    }

    @discardableResult
    func save(in context: ModelContext, calendar: Calendar,
              replacing id: UUID? = nil, original: EventDraft? = nil) throws -> LocalEvent {
        if let error = validationError(in: calendar) { throw error }
        guard let dates = dates(in: calendar) else { throw EventEditError.invalidDateRange }

        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let storedNotes = cleanNotes.isEmpty ? nil : cleanNotes
        let record: LocalEvent
        if let id {
            record = try Self.currentRecord(id, original: original, in: context, calendar: calendar)
            record.title = cleanTitle
            record.start = dates.start
            record.end = dates.end
            record.isAllDay = isAllDay
            record.category = category
            record.notes = storedNotes
        } else {
            record = LocalEvent(title: cleanTitle, start: dates.start, end: dates.end,
                                isAllDay: isAllDay, category: category, notes: storedNotes)
            context.insert(record)
        }
        try LocalCalendarStore.commit(context)
        return record
    }

    static func delete(_ id: UUID, original: EventDraft? = nil, in context: ModelContext,
                       calendar: Calendar) throws {
        let record = try currentRecord(id, original: original, in: context, calendar: calendar)
        context.delete(record)
        try LocalCalendarStore.commit(context)
    }

    private static func currentRecord(_ id: UUID, original: EventDraft?, in context: ModelContext,
                                      calendar: Calendar) throws -> LocalEvent {
        let record = try LocalEvent.find(id, in: context)
        if let original {
            let event = record.event(in: calendar)
            let engine = CalendarEngine(calendar: calendar)
            guard let occurrence = engine.events(on: original.start, in: [event]).first,
                  EventDraft(occurrence: occurrence, calendar: calendar) == original else {
                throw EventEditError.eventChanged
            }
        }
        return record
    }

    private func dates(in calendar: Calendar) -> (start: Date, end: Date)? {
        guard start.timeIntervalSinceReferenceDate.isFinite, end.timeIntervalSinceReferenceDate.isFinite else {
            return nil
        }
        if isAllDay {
            guard let first = LocalEvent.storedDay(start, in: calendar),
                  let last = LocalEvent.storedDay(end, in: calendar),
                  first <= last,
                  let exclusiveEnd = LocalEvent.civilCalendar.date(byAdding: .day, value: 1, to: last) else {
                return nil
            }
            return (first, exclusiveEnd)
        }
        return start < end ? (start, end) : nil
    }
}
