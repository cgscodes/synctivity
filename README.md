# Synctivity

Synctivity is a calendar-first personal planning app for macOS and iOS. It brings scheduling and academic context into a native Apple interface while existing productivity apps retain ownership of their data. Google Calendar provides the schedule and Notion provides academic context. Things 3 and Structured are planned for later task and daily execution workflows.

## Local setup

1. Clone the [Synctivity repository](https://github.com/cgscodes/synctivity) and open `synctivity.xcodeproj` in Xcode 27.2.
2. Select the `synctivity` scheme and choose My Mac or an iOS Simulator destination. Use a destination running the app's minimum OS version, 27.2, or later.
3. Build with Product → Build or launch with Product → Run. The starter app requires no provider accounts, credentials, or external packages.

## Technology

- Swift, SwiftUI, and Swift concurrency in one native Xcode project.
- Xcode 27.2 uses the Swift 6.4.2 compiler. The project currently selects Swift 5 language mode.
- Supabase PostgreSQL, Auth, the Supabase Swift SDK, and Edge Functions are planned. SwiftData is an option if local persistence becomes necessary.
- Git and GitHub for source control, Figma for design handoff, and Xcode or AltStore for eventual private iOS installation.

## Status

Phase 1 establishes the project foundation. The app currently opens the SwiftUI starter view. The project has Debug and Release configurations and application, unit test, and UI test targets. macOS, iOS, and visionOS are configured at 27.2. The product scope covers macOS and iOS, and visionOS is outside the MVP.

- [Development instructions](AGENTS.md)
- [Architecture and integration ownership](docs/ARCHITECTURE.md)
- [Design and Figma handoff](docs/DESIGN.md)
- [Roadmap and MVP scope](docs/ROADMAP.md)
- [Progress and build verification](docs/PROGRESS.md)
