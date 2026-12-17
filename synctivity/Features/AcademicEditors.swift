import OSLog
import SwiftData
import SwiftUI

extension AssignmentStatus {
    var label: LocalizedStringResource {
        switch self {
        case .notStarted: "Not started"
        case .scheduled: "Scheduled"
        case .inProgress: "In progress"
        case .readyToSubmit: "Ready to submit"
        case .awaitingGrade: "Awaiting grade"
        case .graded: "Graded"
        }
    }
}

struct CourseEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var draft: CourseDraft
    @State private var error: AcademicFormError?

    private let id: UUID?
    private let original: CourseDraft?

    init(course: LocalCourse? = nil) {
        id = course?.id
        original = course.map { CourseDraft($0) }
        _draft = State(initialValue: original ?? CourseDraft())
    }

    var body: some View {
        AcademicForm(title: id == nil ? "New course" : "Edit course", canSave: draft.isValid) {
            TextField("Course code", text: $draft.code)
            TextField("Course title", text: $draft.title)
        } save: {
            do {
                try draft.save(in: context, id: id, original: original)
                dismiss()
            } catch {
                self.error = AcademicFormError(error)
            }
        }
        .alert("Couldn’t save course", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            if let error { Text(error.message) }
        }
    }
}

struct AssignmentEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \LocalCourse.code) private var courses: [LocalCourse]
    @State private var draft: AssignmentDraft
    @State private var error: AcademicFormError?
    @State private var confirmingSubmission = false

    private let id: UUID?
    private let original: AssignmentDraft?

    init(assignment: LocalAssignment? = nil, courseID: UUID? = nil) {
        id = assignment?.id
        original = assignment.map { AssignmentDraft($0) }
        let now = Date.now
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        _draft = State(initialValue: original ?? AssignmentDraft(courseID: courseID, dueDate: tomorrow))
    }

    var body: some View {
        AcademicForm(title: id == nil ? "New assignment" : "Edit assignment", canSave: draft.isValid) {
            TextField("Assignment title", text: $draft.title)
            Picker("Course", selection: $draft.courseID) {
                Text("Choose a course").tag(nil as UUID?)
                ForEach(courses) { course in
                    Text("\(course.code) · \(course.title)").tag(Optional(course.id))
                }
            }
            DatePicker("Deadline", selection: $draft.dueDate)
            Picker("Status", selection: $draft.status) {
                ForEach(AssignmentStatus.allCases) { status in
                    Text(status.label).tag(status)
                }
            }
        } save: {
            if draft.requiresSubmissionConfirmation(previous: original?.status ?? .notStarted) {
                confirmingSubmission = true
            } else {
                save()
            }
        }
        .alert("Confirm submission", isPresented: $confirmingSubmission) {
            Button("Confirm submission") { save(submissionConfirmed: true) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Confirm that you submitted this assignment before changing its status.")
        }
        .alert("Couldn’t save assignment", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            if let error { Text(error.message) }
        }
    }

    private func save(submissionConfirmed: Bool = false) {
        do {
            try draft.save(in: context, id: id, original: original, submissionConfirmed: submissionConfirmed)
            dismiss()
        } catch {
            self.error = AcademicFormError(error)
        }
    }
}

private struct AcademicForm<Fields: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: LocalizedStringResource
    let canSave: Bool
    @ViewBuilder let fields: Fields
    let save: () -> Void

    var body: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding([.top, .horizontal], CalendarDesign.Space.large)
            form
            HStack {
                Spacer()
                cancelButton.keyboardShortcut(.cancelAction)
                saveButton.keyboardShortcut(.defaultAction)
            }
            .padding(CalendarDesign.Space.standard)
        }
        .frame(minWidth: 420, idealHeight: 330)
        #else
        NavigationStack {
            form
                .navigationTitle(Text(title))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { cancelButton }
                    ToolbarItem(placement: .confirmationAction) { saveButton }
                }
        }
        #endif
    }

    private var form: some View {
        Form { fields }.formStyle(.grouped)
    }

    private var cancelButton: some View { Button("Cancel", role: .cancel) { dismiss() } }
    private var saveButton: some View { Button("Save", action: save).disabled(!canSave) }
}

private struct AcademicFormError {
    let message: LocalizedStringResource

    init(_ error: Error) {
        switch error as? AcademicEditError {
        case .requiredFields: message = "Fill in the required fields."
        case .missingCourse: message = "Choose an existing course."
        case .invalidDeadline: message = "Choose a valid deadline."
        case .recordUnavailable: message = "This record is no longer available."
        case .recordChanged: message = "This record changed in another window. Reopen it to see the latest version."
        case .submissionConfirmationRequired: message = "Confirm that you submitted this assignment."
        case nil:
            message = "Your changes couldn’t be saved. Try again."
            let failure = error as NSError
            Logger(subsystem: "synctivity", category: "AcademicWorkspace")
                .error("Academic change failed (\(failure.domain, privacy: .private), \(failure.code))")
        }
    }
}
