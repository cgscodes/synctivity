import EventKit
import SwiftUI

struct SystemCalendarSettings: View {
    let connection: SystemCalendarConnection
    let scope: SystemCalendarConnection.Scope

    var body: some View {
        Section("System calendars") {
            switch connection.authorization {
            case .fullAccess:
                Text("Selected calendars appear as read-only events and contribute to open-time calculations.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if connection.calendars.isEmpty {
                    Text("No event calendars are available.")
                }
                ForEach(connection.calendars) { calendar in
                    Toggle(isOn: Binding(
                        get: { connection.selectedIDs.contains(calendar.id) },
                        set: { connection.select(calendar.id, isSelected: $0, in: scope) }
                    )) {
                        HStack {
                            Circle()
                                .fill(calendar.color.map { Color(cgColor: $0) } ?? Color.accentColor)
                                .frame(width: 9, height: 9)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading) {
                                Text(calendar.title)
                                Text("\(calendar.sourceTitle) · \(Text(calendar.sourceKind.label))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Button("Refresh system calendars", systemImage: "arrow.clockwise") {
                    connection.refresh(in: scope, refreshSources: true)
                }
            case .notDetermined, .writeOnly:
                Text("EventKit requires Full Access to read events. Synctivity displays only the calendars you select.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Connect system calendars") {
                    Task { await connection.requestAccess(in: scope) }
                }
                .disabled(connection.isRequesting)
            case .denied:
                #if os(macOS)
                Text("Allow Synctivity in System Settings → Privacy & Security → Calendars.")
                #else
                Text("Allow Full Access for Synctivity in Settings → Privacy & Security → Calendars.")
                #endif
            case .restricted:
                Text("This device restricts access to system calendars.")
            @unknown default:
                Text("Calendar access is unavailable.")
            }
            if connection.requestFailed {
                Text("Calendar access couldn’t be requested. Check the device’s calendar privacy settings.")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private extension SystemCalendar.SourceKind {
    var label: LocalizedStringResource {
        switch self {
        case .local: "Local"
        case .exchange: "Exchange"
        case .calDAV: "CalDAV"
        case .subscribed: "Subscribed"
        case .birthdays: "Birthdays"
        case .mobileMe: "Apple account"
        case .other: "Other"
        }
    }
}
