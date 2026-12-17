# Synctivity

Synctivity is a local-first, calendar-first productivity app for macOS and iOS. Its first goal is to reduce duplicate academic administration for Spring 2027. Notion owns academic records, Google Calendar owns commitments and study sessions, and Things 3 owns assignment microtasks and checklists. Synctivity brings those records together for course organization, scheduling, daily planning, and progress coordination.

## Local setup

1. Clone the [Synctivity repository](https://github.com/cgscodes/synctivity) and open `synctivity.xcodeproj` in Xcode 27.2.
2. Select the `synctivity` scheme and choose My Mac or an iOS Simulator destination. Use a destination running the app's minimum OS version, 27.2, or later.
3. Build with Product → Build or launch with Product → Run. The current fixture-backed app requires no provider accounts, credentials, or external packages.

## Technology

- Swift, SwiftUI, and Swift concurrency in one native Xcode project.
- Xcode 27.2 uses the Swift 6.4.2 compiler. The project currently selects Swift 5 language mode.
- SwiftData is the first candidate for durable local storage. EventKit is the first candidate for access to configured Google calendars.
- Git and GitHub for source control, Figma for design handoff, and Xcode or AltStore for eventual private iOS installation.

## Status

The app has macOS week and day views, iOS Today and monthly calendar with a daily agenda, and shared calendar calculations using sample data. Phase 4.0 records the product and architecture decisions. Durable persistence, event editing, and provider integration are upcoming.

- [Development instructions](AGENTS.md)
- [Product vision and academic workflow](docs/PRODUCT_VISION.md)
- [Architecture and integration ownership](docs/ARCHITECTURE.md)
- [Design and Figma handoff](docs/DESIGN.md)
- [Roadmap and MVP scope](docs/ROADMAP.md)
- [Progress and build verification](docs/PROGRESS.md)
