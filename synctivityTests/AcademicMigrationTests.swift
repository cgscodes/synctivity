import Foundation
import SwiftData
import Testing
@testable import synctivity

@MainActor
struct AcademicMigrationTests {
    @Test func copiesPopulatedLegacyStoreAndMigratesWithoutLosingRecords() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let original = root.appending(path: "legacy")
        let copy = root.appending(path: "migration")
        try FileManager.default.createDirectory(at: original, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let originalURL = original.appending(path: "Synctivity.store")
        let ids = try autoreleasepool { try populateLegacyStore(at: originalURL) }

        // Copy the closed store directory so the migration includes any SQLite sidecars.
        try FileManager.default.copyItem(at: original, to: copy)
        let copyURL = copy.appending(path: "Synctivity.store")
        do {
            let container = try LocalCalendarStore.makeContainer(url: copyURL)
            let context = container.mainContext
            let course = try #require(try LocalCourse.lookup(ids.course, in: context))
            let assignment = try #require(try LocalAssignment.lookup(ids.assignment, in: context))
            let events = try context.fetch(FetchDescriptor<LocalEvent>())

            #expect(course.title == "Existing course")
            #expect(try context.fetchCount(FetchDescriptor<LocalCourse>()) == 1)
            #expect(try context.fetchCount(FetchDescriptor<LocalAssignment>()) == 1)
            #expect(assignment.title == "Existing assignment")
            #expect(assignment.course?.id == course.id)
            #expect(assignment.dueDate == ids.due)
            #expect(assignment.workflowStatusRaw == nil)
            #expect(assignment.workflowStatus == .notStarted)
            #expect(Set(events.map(\.id)) == Set(ids.events))
            #expect(events.contains { $0.isAllDay && $0.start == ids.due && $0.end == ids.due.addingTimeInterval(86400) })
            #expect(events.contains { !$0.isAllDay && $0.start == ids.due && $0.end == ids.due.addingTimeInterval(3600) })
            #expect(Set(assignment.studySessions.map(\.id)) == Set(ids.events))
            #expect(events.allSatisfy { $0.course?.id == course.id && $0.notes == "Legacy notes" })

            var draft = AssignmentDraft(assignment)
            draft.status = .inProgress
            try draft.save(in: context, id: assignment.id)
        }

        let reopened = try LocalCalendarStore.makeContainer(url: copyURL)
        #expect(try LocalAssignment.lookup(ids.assignment, in: reopened.mainContext)?.workflowStatus == .inProgress)
        let intact = try makeLegacyContainer(at: originalURL)
        #expect(try intact.mainContext.fetchCount(FetchDescriptor<Legacy.LocalAssignment>()) == 1)
    }

    private func populateLegacyStore(at url: URL) throws -> (course: UUID, assignment: UUID, events: [UUID], due: Date) {
        let container = try makeLegacyContainer(at: url)
        let context = container.mainContext
        let due = Date(timeIntervalSinceReferenceDate: 86400 * 9500)
        let course = Legacy.LocalCourse(code: "LEG", title: "Existing course")
        let assignment = Legacy.LocalAssignment(title: "Existing assignment", dueDate: due, course: course)
        let timed = Legacy.LocalEvent(title: "Timed session", start: due, end: due.addingTimeInterval(3600),
                                     isAllDay: false, category: .study, notes: "Legacy notes")
        let allDay = Legacy.LocalEvent(title: "All-day session", start: due, end: due.addingTimeInterval(86400),
                                      isAllDay: true, category: .study, notes: "Legacy notes")
        context.insert(course)
        context.insert(assignment)
        context.insert(timed)
        context.insert(allDay)
        for event in [timed, allDay] {
            event.course = course
            event.assignment = assignment
        }
        try context.save()
        return (course.id, assignment.id, [timed.id, allDay.id], due)
    }

    private func makeLegacyContainer(at url: URL) throws -> ModelContainer {
        let schema = Schema([Legacy.LocalEvent.self, Legacy.LocalCourse.self, Legacy.LocalAssignment.self])
        return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
    }

    // Phase 4.2 entity names and stored fields, kept as the migration fixture.
    enum Legacy {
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
        }

        @Model
        final class LocalAssignment {
            @Attribute(.unique) private(set) var id: UUID
            var title: String
            var dueDate: Date
            var course: LocalCourse?
            @Relationship(inverse: \LocalEvent.assignment) var studySessions: [LocalEvent] = []

            init(title: String, dueDate: Date, course: LocalCourse) {
                id = UUID()
                self.title = title
                self.dueDate = dueDate
                self.course = course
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

            init(title: String, start: Date, end: Date, isAllDay: Bool,
                 category: CalendarCategory, notes: String?) {
                id = UUID()
                self.title = title
                self.start = start
                self.end = end
                self.isAllDay = isAllDay
                self.category = category
                self.notes = notes
            }
        }
    }
}
