import SwiftUI

struct ContentView: View {
    @Environment(\.calendar) private var calendar
    @State private var referenceDate: Date

    init(referenceDate: Date = .now) {
        _referenceDate = State(initialValue: referenceDate)
    }

    var body: some View {
        let today = calendar.startOfDay(for: referenceDate)
        let schedule = SampleSchedule(referenceDate: today, calendar: calendar)
        #if os(macOS)
        MacCalendarShell(schedule: schedule, today: today)
        #else
        MobileCalendarShell(schedule: schedule, today: today)
        #endif
    }
}
