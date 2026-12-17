import Foundation
import SwiftData

enum AssignmentStatus: String, CaseIterable, Identifiable {
    case notStarted, scheduled, inProgress, readyToSubmit, awaitingGrade, graded

    var id: Self { self }
    var isComplete: Bool { self == .awaitingGrade || self == .graded }
}

struct AcademicPlan {
    let courses: [Course]
    let assignments: [AcademicAssignment]
    private let byCourse: [String: [AcademicAssignment]]

    init(courses: [Course], assignments: [AcademicAssignment]) {
        self.courses = courses.sorted {
            ($0.code, $0.title, $0.id) < ($1.code, $1.title, $1.id)
        }
        self.assignments = assignments.sorted { ($0.dueDate, $0.id) < ($1.dueDate, $1.id) }
        byCourse = Dictionary(grouping: self.assignments.compactMap { assignment in
            assignment.courseID.map { ($0, assignment) }
        }, by: { $0.0 }).mapValues { $0.map(\.1) }
    }

    func assignments(for courseID: String) -> [AcademicAssignment] {
        byCourse[courseID, default: []]
    }

    func sections(for courseID: String? = nil, now: Date) -> AssignmentSections {
        AssignmentSections(assignments: courseID.map { assignments(for: $0) } ?? assignments, now: now)
    }
}

struct AssignmentSections {
    var overdue: [AcademicAssignment] = []
    var upcoming: [AcademicAssignment] = []
    var completed: [AcademicAssignment] = []

    init(assignments: [AcademicAssignment], now: Date) {
        for assignment in assignments {
            if assignment.status.isComplete {
                completed.append(assignment)
            } else if assignment.dueDate < now {
                overdue.append(assignment)
            } else {
                upcoming.append(assignment)
            }
        }
    }
}

enum AcademicEditError: Error, Equatable {
    case requiredFields
    case missingCourse
    case invalidDeadline
    case recordUnavailable
    case recordChanged
    case submissionConfirmationRequired
}

struct CourseDraft: Equatable {
    var code = ""
    var title = ""

    init() {}

    init(_ record: LocalCourse) {
        code = record.code
        title = record.title
    }

    var isValid: Bool { !code.trimmed.isEmpty && !title.trimmed.isEmpty }

    @discardableResult
    func save(in context: ModelContext, id: UUID? = nil, original: Self? = nil) throws -> LocalCourse {
        guard isValid else { throw AcademicEditError.requiredFields }
        let record: LocalCourse
        if let id {
            guard let existing = try LocalCourse.lookup(id, in: context) else {
                throw AcademicEditError.recordUnavailable
            }
            if let original, Self(existing) != original { throw AcademicEditError.recordChanged }
            record = existing
            record.code = code.trimmed
            record.title = title.trimmed
        } else {
            record = LocalCourse(code: code.trimmed, title: title.trimmed)
            context.insert(record)
        }
        try LocalCalendarStore.commit(context)
        return record
    }
}

struct AssignmentDraft: Equatable {
    var title = ""
    var courseID: UUID?
    var dueDate: Date
    var status: AssignmentStatus = .notStarted

    init(courseID: UUID? = nil, dueDate: Date = .now) {
        self.courseID = courseID
        self.dueDate = dueDate
    }

    init(_ record: LocalAssignment) {
        title = record.title
        courseID = record.course?.id
        dueDate = record.dueDate
        status = record.workflowStatus
    }

    var isValid: Bool {
        !title.trimmed.isEmpty && courseID != nil && dueDate.timeIntervalSinceReferenceDate.isFinite
    }

    func requiresSubmissionConfirmation(previous: AssignmentStatus) -> Bool {
        status.isComplete && !previous.isComplete
    }

    @discardableResult
    func save(in context: ModelContext, id: UUID? = nil, original: Self? = nil,
              submissionConfirmed: Bool = false) throws -> LocalAssignment {
        guard !title.trimmed.isEmpty else { throw AcademicEditError.requiredFields }
        guard dueDate.timeIntervalSinceReferenceDate.isFinite else { throw AcademicEditError.invalidDeadline }
        guard let courseID, let course = try LocalCourse.lookup(courseID, in: context) else {
            throw AcademicEditError.missingCourse
        }

        let existing: LocalAssignment?
        if let id {
            guard let found = try LocalAssignment.lookup(id, in: context) else {
                throw AcademicEditError.recordUnavailable
            }
            if let original, Self(found) != original { throw AcademicEditError.recordChanged }
            existing = found
        } else {
            existing = nil
        }
        if requiresSubmissionConfirmation(previous: existing?.workflowStatus ?? .notStarted), !submissionConfirmed {
            throw AcademicEditError.submissionConfirmationRequired
        }

        let record: LocalAssignment
        if let existing {
            record = existing
            record.title = title.trimmed
            record.dueDate = dueDate
            record.course = course
        } else {
            record = LocalAssignment(title: title.trimmed, dueDate: dueDate, course: course)
            context.insert(record)
        }
        record.workflowStatus = status
        try LocalCalendarStore.commit(context)
        return record
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

extension LocalCourse {
    static func lookup(_ id: UUID, in context: ModelContext) throws -> LocalCourse? {
        var descriptor = FetchDescriptor<LocalCourse>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}

extension LocalAssignment {
    static func lookup(_ id: UUID, in context: ModelContext) throws -> LocalAssignment? {
        var descriptor = FetchDescriptor<LocalAssignment>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}
