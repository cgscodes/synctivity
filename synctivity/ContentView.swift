import SwiftUI

struct ContentView: View {
    private let referenceDate: Date
    private let schedule: SampleSchedule

    init(referenceDate: Date = .now) {
        self.referenceDate = referenceDate
        schedule = SampleSchedule(referenceDate: referenceDate)
    }

    var body: some View {
        #if os(macOS)
        MacCalendarShell(schedule: schedule, today: referenceDate)
        #else
        MobileCalendarShell(schedule: schedule, today: referenceDate)
        #endif
    }
}
