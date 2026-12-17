import SwiftData
import SwiftUI

struct AcademicWorkspaceView: View {
    enum Scope {
        case allAssignments, courses, course(String)

        var courseID: String? {
            if case let .course(id) = self { return id }
            return nil
        }
    }

    private enum Editor: String, Identifiable {
        case newCourse, editCourse, newAssignment
        var id: Self { self }
    }

    @Query private var courses: [LocalCourse]
    @Query private var assignments: [LocalAssignment]
    @State private var editor: Editor?

    var scope: Scope = .allAssignments

    private var plan: AcademicPlan {
        AcademicPlan(courses: courses.map(\.course), assignments: assignments.map(\.assignment))
    }

    private var selectedCourse: LocalCourse? {
        courses.first { $0.id.uuidString == scope.courseID }
    }

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let plan = plan
            switch scope {
            case .allAssignments:
                List {
                    assignmentSections(plan, now: timeline.date)
                    courseLinks(plan)
                }
                .navigationTitle("All assignments")
            case .courses:
                if plan.courses.isEmpty {
                    ContentUnavailableView("No courses yet", systemImage: "books.vertical",
                                           description: Text("Add a course to organize your assignments."))
                        .navigationTitle("Courses")
                } else {
                    List { courseLinks(plan) }
                        .navigationTitle("Courses")
                }
            case .course:
                if let course = selectedCourse {
                    List {
                        Section {
                            LabeledContent("Course code", value: course.code)
                            LabeledContent("Assignments", value: plan.assignments(for: course.id.uuidString).count.formatted())
                        }
                        assignmentSections(plan, now: timeline.date)
                    }
                    .navigationTitle(course.title)
                } else {
                    ContentUnavailableView("Course unavailable", systemImage: "books.vertical")
                }
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if selectedCourse != nil {
                    Button("Edit course") { editor = .editCourse }
                }
                Menu("Add", systemImage: "plus") {
                    Button("New course") { editor = .newCourse }
                    Button("New assignment") { editor = .newAssignment }
                        .disabled(courses.isEmpty)
                }
            }
        }
        .sheet(item: $editor) { editor in
            switch editor {
            case .newCourse:
                CourseEditor()
            case .editCourse:
                if let selectedCourse { CourseEditor(course: selectedCourse) }
            case .newAssignment:
                AssignmentEditor(courseID: selectedCourse?.id ?? (courses.count == 1 ? courses.first?.id : nil))
            }
        }
    }

    @ViewBuilder private func assignmentSections(_ plan: AcademicPlan, now: Date) -> some View {
        let sections = plan.sections(for: scope.courseID, now: now)
        if !sections.overdue.isEmpty {
            Section("Overdue") {
                assignmentLinks(sections.overdue, courses: plan.courses, overdue: true)
            }
        }
        Section("Upcoming") {
            if sections.upcoming.isEmpty {
                Text(plan.courses.isEmpty ? "Add a course to create an assignment." : "No upcoming assignments.")
                    .foregroundStyle(.secondary)
            } else {
                assignmentLinks(sections.upcoming, courses: plan.courses)
            }
        }
        if !sections.completed.isEmpty {
            Section {
                NavigationLink {
                    CompletedAssignmentsView(courseID: scope.courseID)
                } label: {
                    LabeledContent("Completed", value: sections.completed.count.formatted())
                }
            }
        }
    }

    @ViewBuilder private func courseLinks(_ plan: AcademicPlan) -> some View {
        Section("Courses") {
            if plan.courses.isEmpty {
                Text("No courses yet").foregroundStyle(.secondary)
            }
            ForEach(plan.courses) { course in
                NavigationLink {
                    AcademicWorkspaceView(scope: .course(course.id))
                } label: {
                    LabeledContent {
                        Text(plan.assignments(for: course.id).count, format: .number)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(course.title)
                            Text(course.code).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func assignmentLinks(_ assignments: [AcademicAssignment], courses: [Course], overdue: Bool = false) -> some View {
        ForEach(assignments) { assignment in
            AssignmentLink(assignment: assignment, course: courses.first { $0.id == assignment.courseID }, overdue: overdue)
        }
    }
}

private struct CompletedAssignmentsView: View {
    @Query private var courses: [LocalCourse]
    @Query private var assignments: [LocalAssignment]

    let courseID: String?

    var body: some View {
        let plan = AcademicPlan(courses: courses.map(\.course), assignments: assignments.map(\.assignment))
        let completed = plan.sections(for: courseID, now: .now).completed
        List {
            if completed.isEmpty {
                ContentUnavailableView("No completed assignments", systemImage: "checkmark.circle")
            }
            ForEach(completed) { assignment in
                AssignmentLink(assignment: assignment, course: plan.courses.first { $0.id == assignment.courseID })
            }
        }
        .navigationTitle("Completed")
    }
}

struct AssignmentLink: View {
    let assignment: AcademicAssignment
    let course: Course?
    var overdue = false
    var showsDeadlineMarker = false

    var body: some View {
        NavigationLink {
            AssignmentDetailView(assignment: assignment, course: course)
        } label: {
            HStack(alignment: .top, spacing: CalendarDesign.Space.small) {
                if showsDeadlineMarker {
                    Image(systemName: "diamond.fill")
                        .font(.caption2)
                        .foregroundStyle(CalendarDesign.secondaryText)
                        .padding(.top, CalendarDesign.Space.xs)
                        .accessibilityHidden(true)
                }
                AssignmentRow(assignment: assignment, course: course, overdue: overdue)
            }
        }
    }
}

struct AssignmentDetailView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var records: [LocalAssignment]
    @State private var isEditing = false

    let assignment: AcademicAssignment
    let course: Course?

    init(assignment: AcademicAssignment, course: Course?) {
        self.assignment = assignment
        self.course = course
        let id = UUID(uuidString: assignment.id) ?? UUID()
        _records = Query(filter: #Predicate<LocalAssignment> { $0.id == id })
    }

    var body: some View {
        let record = records.first
        let details = record?.assignment ?? assignment
        let formats = CalendarDateFormats(calendar: calendar, locale: locale)
        Group {
            if record == nil, UUID(uuidString: assignment.id) != nil {
                ContentUnavailableView("Assignment unavailable", systemImage: "checklist")
            } else {
                Form {
                    Section("Assignment") {
                        LabeledContent("Course") {
                            if let related = record == nil ? course : record?.course?.course {
                                Text("\(related.code) · \(related.title)")
                            } else {
                                Text("No course")
                            }
                        }
                        LabeledContent("Deadline") {
                            Text(details.dueDate, format: formats.dateTime.year().month().day().hour().minute())
                        }
                        LabeledContent("Status") { Text(details.status.label) }
                        if !details.status.isComplete, details.dueDate < .now {
                            Label("Overdue", systemImage: "exclamationmark.circle")
                                .foregroundStyle(.red)
                        }
                    }
                    Section("Study sessions") {
                        if let record, !record.studySessions.isEmpty {
                            let sessions = record.studySessions.map { $0.event(in: calendar) }
                            let engine = CalendarEngine(calendar: calendar)
                            let occurrences = sessions.compactMap { session -> CalendarEngine.DayEvent? in
                                guard let interval = engine.interval(for: session) else { return nil }
                                return .init(event: session, fullInterval: interval, dayInterval: interval)
                            }.sorted { ($0.fullInterval.start, $0.id) < ($1.fullInterval.start, $1.id) }
                            ForEach(occurrences) { occurrence in
                                EventInformation(occurrence: occurrence)
                            }
                        } else {
                            Text("No linked study sessions").foregroundStyle(.secondary)
                        }
                    }
                }
                .formStyle(.grouped)
            }
        }
        .navigationTitle(details.title)
        .toolbar {
            if record != nil {
                ToolbarItem(placement: .primaryAction) {
                    Button("Edit assignment") { isEditing = true }
                }
            }
        }
        .sheet(isPresented: $isEditing) {
            if let record { AssignmentEditor(assignment: record) }
        }
    }
}
