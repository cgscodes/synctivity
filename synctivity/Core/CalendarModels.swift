import CoreGraphics
import Foundation

enum CalendarCategory: String, Codable, CaseIterable, Identifiable {
    case classes
    case study
    case work
    case personal
    case studentOrganizations

    var id: Self { self }
}

struct SystemCalendar: Identifiable {
    enum SourceKind {
        case local, exchange, calDAV, subscribed, birthdays, mobileMe, other
    }

    let id: String
    let title: String
    let sourceTitle: String
    let sourceKind: SourceKind
    let color: CGColor?
}

struct CalendarEvent: Identifiable {
    let id: String
    let title: String
    let category: CalendarCategory
    enum Timing {
        case timed(start: Date, end: Date)
        // Date components carry the civil dates, excluding the end date.
        case allDay(start: DateComponents, end: DateComponents)
    }

    let timing: Timing
    let location: String?
    let notes: String?
    let blocksTime: Bool
    let systemCalendar: SystemCalendar?

    var localRecordID: UUID? { systemCalendar == nil ? UUID(uuidString: id) : nil }

    init(id: String, title: String, category: CalendarCategory, timing: Timing,
         location: String? = nil, blocksTime: Bool? = nil, notes: String? = nil,
         systemCalendar: SystemCalendar? = nil) {
        self.id = id
        self.title = title
        self.category = category
        self.timing = timing
        self.location = location
        self.notes = notes
        self.systemCalendar = systemCalendar
        switch timing {
        case .timed: self.blocksTime = blocksTime ?? true
        case .allDay: self.blocksTime = blocksTime ?? false
        }
    }

    var isAllDay: Bool {
        if case .allDay = timing { return true }
        return false
    }
}

struct Course: Identifiable {
    let id: String
    let code: String
    let title: String
}

struct AcademicAssignment: Identifiable {
    let id: String
    let title: String
    let courseID: Course.ID?
    let dueDate: Date
    var status: AssignmentStatus = .notStarted
}
