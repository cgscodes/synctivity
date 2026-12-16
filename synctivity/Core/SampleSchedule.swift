import Foundation

struct SampleSchedule {
    let courses: [Course]
    let events: [CalendarEvent]
    let assignments: [AcademicAssignment]

    init(referenceDate: Date = .now, calendar: Calendar = .current) {
        let interactionDesign = Course(
            id: "interaction-design",
            code: "CS 310",
            title: "Software Engineering"
        )
        let dataStructures = Course(
            id: "data-structures",
            code: "CS 220",
            title: "Computational Science"
        )
        courses = [interactionDesign, dataStructures]

        func date(_ dayOffset: Int, at hour: Int, minute: Int = 0) -> Date? {
            let referenceDay = calendar.startOfDay(for: referenceDate)
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: referenceDay) else {
                return nil
            }
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
        }

        func event(
            _ id: String,
            _ title: String,
            category: CalendarCategory,
            day: Int,
            hour: Int,
            minute: Int = 0,
            duration: Int,
            location: String? = nil
        ) -> CalendarEvent? {
            guard let start = date(day, at: hour, minute: minute) else { return nil }
            return CalendarEvent(
                id: id,
                title: title,
                category: category,
                timing: .timed(start: start, end: start.addingTimeInterval(TimeInterval(duration) * 60)),
                location: location
            )
        }

        func allDayEvent() -> CalendarEvent? {
            guard let start = date(0, at: 12), let end = date(2, at: 12) else { return nil }
            let fields: Set<Calendar.Component> = [.era, .year, .month, .day, .isLeapMonth]
            return CalendarEvent(
                id: "campus-exhibition",
                title: "Campus design exhibition",
                category: .studentOrganizations,
                timing: .allDay(start: calendar.dateComponents(fields, from: start),
                                end: calendar.dateComponents(fields, from: end))
            )
        }

        events = [
            allDayEvent(),
            event("campus-shift", "Campus café shift", category: .work, day: -2, hour: 14,
                  duration: 180, location: "Student Union"),
            event("data-structures", dataStructures.title, category: .classes, day: -1, hour: 10,
                  duration: 75, location: "Engineering Hall 204"),
            event("interaction-design", interactionDesign.title, category: .classes, day: 0, hour: 8,
                  minute: 30, duration: 75, location: "Room 204"),
            event("wireframe-study", "Open study time", category: .study, day: 0, hour: 10,
                  minute: 30, duration: 65, location: "Main Library"),
            event("group-project", "Group project meeting", category: .classes, day: 0, hour: 12,
                  duration: 85, location: "Library • CS 310"),
            event("advising", "Academic advising", category: .personal, day: 0, hour: 12,
                  minute: 45, duration: 30, location: "Student services"),
            event("gym", "Gym", category: .personal, day: 0, hour: 14,
                  minute: 15, duration: 70, location: "Student recreation center"),
            event("student-design-club", "Organization meeting", category: .studentOrganizations,
                  day: 0, hour: 16, duration: 60, location: "Engineering Society"),
            event("coffee-with-maya", "Coffee with Maya", category: .personal, day: 1, hour: 12,
                  minute: 30, duration: 45),
            event("algorithms-review", "Statistics review", category: .study, day: 2, hour: 13,
                  duration: 105, location: "Main Library"),
            event("work-shift", "Library desk shift", category: .work, day: 3, hour: 12,
                  duration: 120, location: "Main Library")
        ].compactMap { $0 }

        func assignment(
            _ id: String,
            _ title: String,
            course: Course,
            dueIn days: Int
        ) -> AcademicAssignment? {
            guard let dueDate = date(days, at: 23, minute: 59) else { return nil }
            return AcademicAssignment(id: id, title: title, courseID: course.id, dueDate: dueDate)
        }

        assignments = [
            assignment("prototype-critique", "Prototype critique", course: interactionDesign, dueIn: 1),
            assignment("graph-traversal", "Graph traversal problem set", course: dataStructures, dueIn: 3),
            assignment("usability-plan", "Usability test plan", course: interactionDesign, dueIn: 5)
        ].compactMap { $0 }
    }
}
