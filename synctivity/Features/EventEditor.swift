import OSLog
import SwiftData
import SwiftUI

struct EventEditor: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var draft: EventDraft
    @State private var confirmingDeletion = false
    @State private var showingError = false
    @State private var errorMessage: LocalizedStringResource = "Your changes couldn’t be saved."

    private let eventID: UUID?
    private let original: EventDraft?
    private let onSave: (() -> Void)?

    init(draft: EventDraft, eventID: UUID? = nil, onSave: (() -> Void)? = nil) {
        _draft = State(initialValue: draft)
        self.eventID = eventID
        original = eventID == nil ? nil : draft
        self.onSave = onSave
    }

    private var title: LocalizedStringResource { eventID == nil ? "New event" : "Edit event" }
    private var endLabel: LocalizedStringResource { draft.isAllDay ? "Last day" : "Ends" }
    private var dateComponents: DatePickerComponents { draft.isAllDay ? .date : [.date, .hourAndMinute] }

    private var dateRangeMessage: LocalizedStringResource {
        draft.isAllDay ? "The last day must be on or after the start date." : "The end must be after the start."
    }

    var body: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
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
        .frame(minWidth: 440, idealHeight: 480)
        .modifier(EventEditorAlerts(
            confirmingDeletion: $confirmingDeletion, showingError: $showingError,
            errorMessage: errorMessage, delete: deleteEvent
        ))
        #else
        form
            .navigationTitle(Text(title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { cancelButton }
                ToolbarItem(placement: .confirmationAction) { saveButton }
            }
            .modifier(EventEditorAlerts(
                confirmingDeletion: $confirmingDeletion, showingError: $showingError,
                errorMessage: errorMessage, delete: deleteEvent
            ))
        #endif
    }

    private var form: some View {
        Form {
            Section {
                TextField("Title", text: $draft.title)
                Picker("Category", selection: $draft.category) {
                    ForEach(CalendarCategory.allCases) { category in
                        Text(category.label).tag(category)
                    }
                }
            }
            Section {
                Toggle("All day", isOn: $draft.isAllDay)
                DatePicker("Starts", selection: $draft.start, displayedComponents: dateComponents)
                DatePicker(selection: $draft.end, displayedComponents: dateComponents) {
                    Text(endLabel)
                }
            } footer: {
                if draft.validationError(in: calendar) == .invalidDateRange {
                    Text(dateRangeMessage)
                }
            }
            Section {
                TextField("Notes", text: $draft.notes, axis: .vertical)
                    .lineLimit(2...5)
            }
            if eventID != nil {
                Section {
                    Button("Delete event", role: .destructive) { confirmingDeletion = true }
                }
            }
        }
        .formStyle(.grouped)
        .onChange(of: draft.isAllDay) { _, isAllDay in
            if isAllDay, draft.start < draft.end, calendar.startOfDay(for: draft.end) == draft.end {
                draft.end = draft.end.addingTimeInterval(-1)
            } else if !isAllDay, draft.end <= draft.start {
                draft.end = draft.start.addingTimeInterval(3600)
            }
        }
    }

    private var cancelButton: some View {
        Button("Cancel", role: .cancel) { dismiss() }
    }

    private var saveButton: some View {
        Button("Save") {
            do {
                try draft.save(in: modelContext, calendar: calendar, replacing: eventID, original: original)
                finish()
            } catch {
                showError(error, fallback: "Your changes couldn’t be saved. Try again.")
            }
        }
        .disabled(draft.validationError(in: calendar) != nil)
    }

    private func deleteEvent() {
        guard let eventID else { return }
        do {
            try EventDraft.delete(eventID, original: original, in: modelContext, calendar: calendar)
            finish()
        } catch {
            showError(error, fallback: "The event couldn’t be deleted. Try again.")
        }
    }

    private func finish() {
        if let onSave { onSave() } else { dismiss() }
    }

    private func showError(_ error: Error, fallback: LocalizedStringResource) {
        switch error as? EventEditError {
        case .eventUnavailable:
            errorMessage = "This event is no longer available."
        case .eventChanged:
            errorMessage = "This event changed in another window. Close and reopen it to see the latest version."
        default:
            errorMessage = fallback
            let failure = error as NSError
            Logger(subsystem: "synctivity", category: "LocalCalendar")
                .error("Event change failed (\(failure.domain, privacy: .private), \(failure.code))")
        }
        showingError = true
    }
}

private struct EventEditorAlerts: ViewModifier {
    @Binding var confirmingDeletion: Bool
    @Binding var showingError: Bool
    let errorMessage: LocalizedStringResource
    let delete: () -> Void

    func body(content: Content) -> some View {
        content
            .alert("Delete event?", isPresented: $confirmingDeletion) {
                Button("Delete", role: .destructive, action: delete)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This event will be removed from your local calendar.")
            }
            .alert("Couldn’t update event", isPresented: $showingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
    }
}
