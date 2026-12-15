import Foundation

enum CalendarCategory: String, CaseIterable, Identifiable {
    case classes
    case study
    case work
    case personal
    case studentOrganizations

    var id: Self { self }
}

struct CalendarEvent: Identifiable {
    let id: String
    let title: String
    let category: CalendarCategory
    let start: Date
    let end: Date
    let location: String?
}

struct Course: Identifiable {
    let id: String
    let code: String
    let title: String
}

struct AcademicAssignment: Identifiable {
    let id: String
    let title: String
    let courseID: Course.ID
    let dueDate: Date
}
