import Foundation
import SwiftData
import Testing
@testable import synctivity

@MainActor
struct AcademicWorkspaceTests {
    @Test func courseAndAssignmentReopenWithOriginalUUIDsAndRelationship() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Academic.store")
        let ids: (course: UUID, assignment: UUID)

        do {
            let container = try LocalCalendarStore.makeContainer(url: url)
            let context = container.mainContext
            let course = try makeCourse(code: " BIO 101 ", title: " Biology ", in: context)
            let assignment = try makeAssignment("Field notes", course: course, due: day(20), in: context)
            ids = (course.id, assignment.id)
        }

        let container = try LocalCalendarStore.makeContainer(url: url)
        let reopenedCourse = try #require(try LocalCourse.lookup(ids.course, in: container.mainContext))
        let reopenedAssignment = try #require(try LocalAssignment.lookup(ids.assignment, in: container.mainContext))
        #expect(reopenedCourse.code == "BIO 101")
        #expect(reopenedCourse.title == "Biology")
        #expect(reopenedAssignment.course?.id == ids.course)
        #expect(reopenedCourse.assignments.map(\.id) == [ids.assignment])
        #expect(reopenedAssignment.workflowStatus == .notStarted)
    }

    @Test func storedCoursesGenerateStableGroupsAndSortDeadlines() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let biology = try makeCourse(code: "BIO", title: "Biology", in: context)
        let math = try makeCourse(code: "MATH", title: "Mathematics", in: context)
        let empty = try makeCourse(code: "ART", title: "Art", in: context)
        let late = try makeAssignment("Later", course: biology, due: day(25), in: context)
        let early = try makeAssignment("Earlier", course: biology, due: day(23), in: context)
        let mathAssignment = try makeAssignment("Problem set", course: math, due: day(24), in: context)
        let readContext = ModelContext(container)
        let plan = AcademicPlan(
            courses: try readContext.fetch(FetchDescriptor<LocalCourse>()).map(\.course),
            assignments: try readContext.fetch(FetchDescriptor<LocalAssignment>()).map(\.assignment)
        )

        #expect(plan.courses.map(\.id) == [empty.id, biology.id, math.id].map(\.uuidString))
        #expect(plan.assignments(for: biology.id.uuidString).map(\.id) == [early.id, late.id].map(\.uuidString))
        #expect(plan.assignments(for: math.id.uuidString).map(\.id) == [mathAssignment.id.uuidString])
        #expect(plan.assignments(for: empty.id.uuidString).isEmpty)
        #expect(try plan.sections(now: day(21)).upcoming.map(\.id) ==
                [early.id, mathAssignment.id, late.id].map(\.uuidString))
    }

    @Test func overdueExcludesSubmittedAndGradedAssignmentsWithPastDeadlines() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let course = try makeCourse(code: "ENG", title: "Writing", in: context)
        let overdue = try makeAssignment("Draft", course: course, due: day(20), in: context)
        let future = try makeAssignment("Final", course: course, due: day(22), in: context)
        let submitted = try makeAssignment("Submitted", course: course, due: day(20), in: context)
        let graded = try makeAssignment("Graded", course: course, due: day(20), in: context)
        var submission = AssignmentDraft(submitted)
        submission.status = .awaitingGrade
        try submission.save(in: context, id: submitted.id, submissionConfirmed: true)
        var grading = AssignmentDraft(graded)
        grading.status = .graded
        try grading.save(in: context, id: graded.id, submissionConfirmed: true)

        let plan = AcademicPlan(courses: [course.course], assignments: course.assignments.map(\.assignment))
        let sections = try plan.sections(now: day(21))
        #expect(sections.overdue.map(\.id) == [overdue.id.uuidString])
        #expect(sections.upcoming.map(\.id) == [future.id.uuidString])
        #expect(Set(sections.completed.map(\.id)) == Set([submitted.id.uuidString, graded.id.uuidString]))
    }

    @Test func assignmentEditsMoveDeadlineAndCourseWithoutReplacingRecordOrStudySessions() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let first = try makeCourse(code: "ART", title: "Art", in: context)
        let second = try makeCourse(code: "HIS", title: "History", in: context)
        let oldDue = try day(20)
        let newDue = try day(21)
        let assignment = try makeAssignment("Original", course: first, due: oldDue, in: context)
        var sessionDraft = EventDraft(on: oldDue, calendar: calendar)
        sessionDraft.title = "Study session"
        let sessions = try (0..<2).map { _ in try sessionDraft.save(in: context, calendar: calendar) }
        for session in sessions { session.assignment = assignment }
        try LocalCalendarStore.commit(context)

        let original = AssignmentDraft(assignment)
        var edited = original
        edited.title = "Revised"
        edited.dueDate = newDue
        edited.courseID = second.id
        let editedRecord = try edited.save(in: context, id: assignment.id, original: original)
        let readContext = ModelContext(container)
        let retrieved = try #require(try LocalAssignment.lookup(assignment.id, in: readContext))

        #expect(editedRecord.id == assignment.id)
        #expect(retrieved.title == "Revised")
        #expect(retrieved.course?.id == second.id)
        #expect(Set(retrieved.studySessions.map(\.id)) == Set(sessions.map(\.id)))
        #expect(retrieved.workflowStatus == .notStarted)
        let engine = CalendarEngine(calendar: calendar)
        #expect(engine.assignments(dueOn: oldDue, in: [retrieved.assignment]).isEmpty)
        #expect(engine.assignments(dueOn: newDue, in: [retrieved.assignment]).map(\.id) == [assignment.id.uuidString])
        let availability = engine.availability(on: newDue, blockingEvents: [])
        #expect(availability.count == 1)
        #expect(availability.first?.duration == TimeInterval(14 * 3600))
    }

    @Test func requiresCourseAndExplicitSubmissionConfirmation() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let context = container.mainContext
        var draft = try AssignmentDraft(courseID: UUID(), dueDate: day(20))
        draft.title = "Paper"
        #expect(throws: AcademicEditError.missingCourse) { try draft.save(in: context) }
        let course = try makeCourse(code: "ENG", title: "Writing", in: context)
        draft.courseID = course.id
        let record = try draft.save(in: context)
        draft.status = .awaitingGrade
        #expect(throws: AcademicEditError.submissionConfirmationRequired) {
            try draft.save(in: context, id: record.id)
        }
        #expect(record.workflowStatus == .notStarted)
        try draft.save(in: context, id: record.id, submissionConfirmed: true)
        #expect(record.workflowStatus == .awaitingGrade)
    }

    @Test func courseEditKeepsAssignmentLinksAndValidatesRequiredFields() throws {
        let container = try LocalCalendarStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let course = try makeCourse(code: "BIO", title: "Biology", in: context)
        let assignment = try makeAssignment("Field notes", course: course, due: day(20), in: context)
        let original = CourseDraft(course)
        var edit = original
        edit.code = " "
        #expect(throws: AcademicEditError.requiredFields) { try edit.save(in: context, id: course.id) }
        edit.code = "BIO 201"
        edit.title = "Ecology"
        try edit.save(in: context, id: course.id, original: original)

        #expect(assignment.course?.id == course.id)
        #expect(assignment.course?.title == "Ecology")
        #expect(course.assignments.map(\.id) == [assignment.id])
    }

    private var calendar: Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = .gmt
        return result
    }

    private func day(_ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: 10)))
    }

    private func makeCourse(code: String, title: String, in context: ModelContext) throws -> LocalCourse {
        var draft = CourseDraft()
        draft.code = code
        draft.title = title
        return try draft.save(in: context)
    }

    private func makeAssignment(_ title: String, course: LocalCourse, due: Date,
                                in context: ModelContext) throws -> LocalAssignment {
        var draft = AssignmentDraft(courseID: course.id, dueDate: due)
        draft.title = title
        return try draft.save(in: context)
    }
}
