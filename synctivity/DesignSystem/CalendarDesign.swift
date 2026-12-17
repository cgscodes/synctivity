import SwiftUI

enum CalendarDesign {
    static let canvas = Color("Canvas")
    static let surface = Color("Surface")
    static let secondary = Color("Secondary")
    static let text = Color("TextPrimary")
    static let secondaryText = Color("TextSecondary")
    static let rule = Color("Rule")
    static let selection = Color("Selection")
    static let prominentFill = Color(rgb: 0x306BD6)

    enum Space {
        static let xs: CGFloat = 4
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let standard: CGFloat = 16
        static let large: CGFloat = 24
        static let section: CGFloat = 32
    }

    enum Radius {
        static let event: CGFloat = 8
        static let card: CGFloat = 16
    }

    enum TypeScale {
        static let calendarTitle = Font.system(size: 21)
        static let eventTitle = Font.system(size: 12, weight: .medium)
        static let context = Font.system(size: 11)
    }
}

extension CalendarCategory {
    var label: LocalizedStringResource {
        switch self {
        case .classes: "Classes"
        case .study: "Study"
        case .work: "Work"
        case .personal: "Personal"
        case .studentOrganizations: "Organizations"
        }
    }

    private var assetStem: String {
        switch self {
        case .classes: "Class"
        case .study: "Study"
        case .work: "Work"
        case .personal: "Personal"
        case .studentOrganizations: "Organization"
        }
    }

    var sidebarDot: Image { Image("Sidebar\(assetStem)Dot") }
    var timelineDot: Image { Image("Timeline\(assetStem)Dot") }

    var eventStripe: Color {
        switch self {
        case .classes: Color(rgb: 0x3975E9)
        case .study: Color(rgb: 0x45A36B)
        case .work: Color(rgb: 0xE47B62)
        case .personal: Color(rgb: 0x429E9A)
        case .studentOrganizations: Color(rgb: 0x7B75C9)
        }
    }

    func eventSurface(in scheme: ColorScheme) -> Color {
        switch (self, scheme) {
        case (.classes, .dark): Color(rgb: 0x2D405C)
        case (.study, .dark): Color(rgb: 0x2B4436)
        case (.work, .dark): Color(rgb: 0x513830)
        case (.personal, .dark): Color(rgb: 0x294242)
        case (.studentOrganizations, .dark): Color(rgb: 0x3C3557)
        case (.classes, _): Color(rgb: 0xD8E8FF)
        case (.study, _): Color(rgb: 0xE5F4EA)
        case (.work, _): Color(rgb: 0xFFE5D1)
        case (.personal, _): Color(rgb: 0xE6F2F0)
        case (.studentOrganizations, _): Color(rgb: 0xE7DFFF)
        }
    }
}

extension CalendarEvent {
    var systemCalendarColor: Color? {
        guard let systemCalendar else { return nil }
        return systemCalendar.color.map { Color(cgColor: $0) } ?? .accentColor
    }

    var categoryOrSourceLabel: LocalizedStringResource {
        systemCalendar == nil ? category.label : "Read-only system calendar"
    }

    @ViewBuilder var timelineMarker: some View {
        if let color = systemCalendarColor {
            Circle().fill(color).frame(width: 9, height: 9)
        } else {
            category.timelineDot
        }
    }
}

private extension Color {
    init(rgb: UInt32) {
        self.init(
            .sRGB,
            red: Double((rgb >> 16) & 255) / 255,
            green: Double((rgb >> 8) & 255) / 255,
            blue: Double(rgb & 255) / 255
        )
    }
}

struct AssignmentRow: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    let assignment: AcademicAssignment
    let course: Course?
    var overdue = false

    var body: some View {
        VStack(alignment: .leading, spacing: CalendarDesign.Space.xs) {
            Text(assignment.title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(CalendarDesign.text)
            if let course {
                Text(course.code)
                    .font(.caption)
                    .foregroundStyle(CalendarDesign.secondaryText)
            }
            let formats = CalendarDateFormats(calendar: calendar, locale: locale)
            Text("Due \(assignment.dueDate, format: formats.dateTime.month(.abbreviated).day().hour().minute())")
                .font(.caption)
                .foregroundStyle(overdue ? Color.red : CalendarDesign.secondaryText)
            Text(assignment.status.label)
                .font(.caption)
                .foregroundStyle(CalendarDesign.secondaryText)
        }
        .accessibilityElement(children: .combine)
    }
}

struct EventInformation: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    let occurrence: CalendarEngine.DayEvent

    private var event: CalendarEvent { occurrence.event }
    private var formats: CalendarDateFormats { CalendarDateFormats(calendar: calendar, locale: locale) }

    var body: some View {
        VStack(alignment: .leading, spacing: CalendarDesign.Space.medium) {
            Text(event.title)
                .font(.title2.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let systemCalendar = event.systemCalendar {
                Label {
                    VStack(alignment: .leading, spacing: CalendarDesign.Space.xs) {
                        Text(systemCalendar.title)
                        Text("\(systemCalendar.sourceTitle) · Read-only")
                            .font(.caption)
                            .foregroundStyle(CalendarDesign.secondaryText)
                    }
                } icon: {
                    Image(systemName: "lock")
                        .foregroundStyle(event.systemCalendarColor ?? .accentColor)
                }
            } else {
                Label {
                    Text(event.category.label)
                } icon: {
                    event.timelineMarker
                }
            }
            Label {
                VStack(alignment: .leading, spacing: CalendarDesign.Space.xs) {
                    let interval = occurrence.fullInterval
                    if event.isAllDay {
                        Text("All day")
                        if let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end),
                           !calendar.isDate(interval.start, inSameDayAs: lastDay) {
                            Text(interval.start..<lastDay, format: formats.interval(date: .long, time: .omitted))
                        } else {
                            Text(interval.start, format: formats.dateTime.weekday(.wide).month(.wide).day())
                        }
                    } else if calendar.isDate(interval.start, inSameDayAs: interval.end) {
                        Text(interval.start, format: formats.dateTime.weekday(.wide).month(.wide).day())
                        Text(interval.start..<interval.end, format: formats.interval(date: .omitted, time: .shortened))
                    } else {
                        Text(interval.start..<interval.end, format: formats.interval(date: .abbreviated, time: .shortened))
                    }
                }
            } icon: {
                Image(systemName: event.isAllDay ? "calendar" : "clock")
            }
            if let location = event.location {
                Label(location, systemImage: "mappin")
            }
            if let notes = event.notes {
                Text(notes)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(CalendarDesign.text)
    }
}

struct CalendarDateFormats {
    let calendar: Calendar
    let locale: Locale

    var dateTime: Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
    }

    func interval(date: Date.IntervalFormatStyle.DateStyle,
                  time: Date.IntervalFormatStyle.TimeStyle) -> Date.IntervalFormatStyle {
        var style = Date.IntervalFormatStyle(date: date, time: time)
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        return style.locale(locale)
    }
}
