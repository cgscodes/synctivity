# Progress

## 2026-12-17 · Phase 4.3 functional academic workspace

- Added All Assignments, course counts, and course detail on macOS and iOS. The Mac sidebar generates links for stored courses. iOS keeps course drill-down within Assignments. Overdue, Upcoming, and Completed use persisted deadlines and status. Assignment detail reads the existing study-session relationships.
- Added validated local course and assignment forms. The only schema change is optional `LocalAssignment.workflowStatusRaw`. Existing records display Not started, and submission requires explicit confirmation before setting Awaiting Grade or directly setting Graded. Assignment descriptions and notes remain outside the current schema.
- Deadlines remain separate from scheduled events. Day agendas and month indicators use assignment due dates, and the Mac grid shows a dedicated deadline row. Selecting a deadline opens assignment detail. Availability continues to consume only blocking calendar events.
- **My Mac** and **iPhone 17 Simulator (iOS 27.3)** each built successfully and passed all 62 unit cases, including the 55 existing cases and seven new academic and migration cases. The migration opened a disposable copy of a populated Phase 4.2 store and preserved UUIDs, timestamps, courses, assignments, and both timed and all-day study-session links. The source fixture remained readable with the old schema.
- Live iPhone simulator verification created two courses and assignments, checked counts and deadline order, opened details from the agenda, moved a deadline and observed both calendar indicators update, and force-quit and relaunched. A deadline left availability unchanged, while a local timed event split the planning window. Confirming submission moved the assignment into Completed. The isolated scratch files were removed.
- A Mac Xcode preview showed generated sidebar links and deadline indicators alongside the existing event grid. Live desktop interaction was outside this verification. Google-backed EventKit access and physical iPhone verification remain open from Phase 4.2.
- Next, define the Notion import contract for stable source-scoped IDs, course resolution, deadline semantics, descriptions, and status ownership. Verify a repeatable upsert against disposable data before connecting an account. Preserve local UUIDs and linked study sessions.

## 2026-12-17 · Phase 4.2 read-only EventKit feasibility

- Added a system-calendar selector and explicit refresh in Settings. The adapter combines an in-memory snapshot of selected calendars with the local SwiftData events. System events show their source and are read-only. The production schema is unchanged.
- Verified the calendar usage description in the Mac and simulator bundles and the calendar entitlement in the signed sandboxed Mac app. EventKit requires Full Access for event reads. Synctivity uses read operations and handles authorization states before accessing calendars.
- **My Mac** and **iPhone 17 Simulator (iOS 27.3)** both built successfully. Each passed 55 unit cases, including all 47 existing cases and eight fixture-based EventKit mapping, identity, range, and availability cases. The Mac app launched. Desktop authorization and source discovery were outside the available interaction access.
- Live iPhone 17 (iOS 27.3 Simulator) granted Full Access and listed Local, Subscribed, and Birthdays sources. Only the simulator-local calendar was used to verify event contents. A synthetic timed event appeared alongside a local SwiftData event in Today and the monthly agenda, showed the read-only source, and blocked open time. An outside edit appeared after the app returned to the foreground. Explicit refresh preserved one updated row, and deselecting the calendar removed that row and restored open time.
- A configured Google source and physical iPhone remain unverified. The simulator pass covered granted access and timed events. Denied and restricted states and live external all-day and recurring events remain open. Both synthetic fixtures were removed. Follow the [physical-device and Google checklist](ARCHITECTURE.md#verify-with-a-physical-iphone-and-google-calendar). The [migration plan](ARCHITECTURE.md#future-writes-and-schema-migration) keeps the first schema upgrade on a disposable store copy.
- Investigate Google calendar visibility, provider identity, and writable calendars on Mac and a physical iPhone before implementing external writes. Direct Google Calendar API work depends on whether that verification exposes a concrete gap.

## 2026-12-17 · Phase 4.1 local persistence and event management

- Added a device-local SwiftData store for events, courses, and assignments. Each record has a stable UUID. An assignment can link to multiple study sessions. The app displays a retryable store-open error and leaves existing files in place. Failed writes roll back pending changes.
- Connected the macOS calendar and iOS Today, Calendar, and agenda to stored records. The shared editor validates date ranges and titles, supports notes and categories, and requires confirmation for deletion. The calendar engine and its tests are unchanged. Availability still uses all blocking events, regardless of display filters.
- Production stores begin empty. Previews use an in-memory container and display the existing fixtures without seeding. Persistence tests use isolated in-memory stores and a unique temporary disk store.
- **My Mac** built successfully. All 47 unit cases passed, including 37 existing calendar cases, nine new persistence cases, and the existing example. The standalone app launched after a rebuild cleared a signing error. Light and dark Xcode previews showed the week grid, all-day row, and current-time line. Live desktop editing, scrolling, and current-time positioning remain unverified.
- **iPhone 17 Simulator (iOS 27.3)** built successfully. The same 47 unit cases passed. Live interaction verified timed-event creation, Today and monthly agenda placement, category filtering without changing availability, month navigation, editing and relaunch, confirmed deletion, and a second relaunch. The temporary event was removed.
- The desktop interaction checklist is in [ARCHITECTURE.md](ARCHITECTURE.md#manual-verification). The two XCTest UI smoke tests were outside the completed unit runs. Schema upgrades, provider identity mapping, and physical-device verification remain open. The Mac and iPhone stores are independent.
- Next is Phase 4.2. Verify EventKit permissions, calendar selection, identity, and timed and all-day mapping with a configured Google calendar on macOS and physical iOS hardware before enabling provider writes.

## 2026-12-17 · Phase 4.0 product and architecture realignment

- Completed the documentation milestone. Synctivity is local-first with a shared calendar engine and device-local storage as the next implementation step. Evaluate SwiftData first and investigate EventKit before custom Google infrastructure. A backend requires a demonstrated need. Cross-device storage evaluation follows confirmed requirements and signing capabilities.
- Defined provider ownership and the academic workflow in [PRODUCT_VISION.md](PRODUCT_VISION.md) and [ARCHITECTURE.md](ARCHITECTURE.md). Multiple study sessions can link to one assignment. Things completion informs work progress, and Awaiting Grade requires explicit submission confirmation before Notion writeback.
- Verified the existing working tree with the `synctivity` scheme. My Mac build passed. iPhone 17 (iOS 27.3 Simulator) build passed. No app runs or tests were performed for this documentation milestone. Phase 4A verification below is historical.
- Open verification includes persistence and date semantics, provider identity and retry behavior, EventKit permissions and writable Google calendars, physical iOS signing, Things completion retrieval, and background synchronization.
- Next milestone is the Dec 17–20 local calendar foundation. Evaluate SwiftData, move production calendar reads off the sample schedule behind a shared local data boundary, add durable local event editing, then verify EventKit on physical hardware. This sequence supersedes the earlier next-step note about a standalone Phase 4B. Course and assignment presentation now expands with the Notion milestone. See the [roadmap](ROADMAP.md).

## 2026-12-16 · Phase 4A iOS monthly calendar and daily agenda

- The Calendar tab now shows a Monday-first month grid with adjacent-month dates, event and deadline indicators, previous and next controls, and Today. Month navigation selects the first day of the destination month. The selected day and category filters persist across tab switches. The sample schedule stays anchored to the window's opening date.
- The selected-day agenda lists all-day events first, then timed events with their start and end times, and assignments due that day. Calendar and Today share event rows and the native detail sheet. Category filters affect both event lists and the month indicators. Open time still uses every blocking event.
- The `synctivity` scheme built on My Mac and iPhone 17 (iOS 27.3 Simulator). All 37 calendar engine cases passed on each destination, covering month layout, leap years, year transitions, sample event lookup, and local deadline matching.
- The iPhone app launched. Simulator interaction verified month navigation across New Year, selecting dates from both the current and adjacent months, Today, populated and empty agendas, opening and closing event details, tab state, and filtering without changing open time. Light and dark screenshots confirmed safe-area layout. The largest accessibility text setting kept all seven date columns and weekday headers readable.
- The supplied Figma field was a placeholder. The implementation follows the documented design system. Phase 4B, the expanded mobile Assignments screen, remains the next milestone.

## 2026-12-16 · Phase 3.1 full-day desktop calendar

- The desktop grid was explicitly limited to 8 AM–8 PM. Its hour labels passed UTC placeholder dates into SwiftUI date rendering, which applied the local offset and made that range look like 3 AM–3 PM. Offscreen rendering reproduced the old 8 AM placeholder drawing as 3 AM in New York. The same range suppressed the current-time marker outside those hours, and Today updated the date without requesting a scroll.
- The desktop grid now uses a midnight-to-midnight range independent of the availability window. It formats nominal hour labels before rendering and places the minute-updated marker in the same scrolling day column geometry as events. Day headers and the all-day row stay above vertical scrolling and move together with the grid horizontally.
- Opening a displayed week that includes today or clicking Today starts roughly an hour before the current local time. Other weeks start at 8 AM. Minute updates and app activation refresh the marker without changing the scroll position.
- The `synctivity` scheme built on My Mac and iPhone 17 (iOS 27.3 Simulator). All 30 calendar cases passed on each destination, including the 20 existing cases. The macOS app launched successfully. Desktop accessibility and screen-capture permissions are unavailable, so live scrolling, marker alignment, activation, and Today positioning still require the checks below.
- Manual desktop follow-up
  1. Launch in Week view and scroll from the first midnight to the following midnight. Confirm the weekday headers and all-day row remain in place, and that labels, rules, and events move together. Narrow the window and confirm the headers still follow horizontal scrolling.
  2. For events near both ends of the day, temporarily add timed fixtures for 2:15 AM and 11:30 PM to day zero in `SampleSchedule.swift`. Give the late event a 60-minute duration. Confirm the late event clips at midnight and continues in the next day's first row, then remove the temporary fixtures.
  3. Compare today's line with the system clock, scroll around it, and switch away and back across a minute change. Confirm the line updates without snapping the viewport. Go to the previous or next week to check the 8 AM starting position and absence of the line, then click Today to restore the current week and its time context.

## 2026-12-16 · Phase 3 functional calendar

- Added shared Foundation-based calendar calculations for Monday-first weeks, day clipping, deterministic overlap groups, availability, and all-day civil dates with exclusive ends. macOS uses the engine for week and day navigation, category filtering, the all-day row, and the minute-updated current-time line. iOS Today uses the same day lookup and exposes open time in a disclosure row.
- Kept the sample schedule anchored to the window's opening date. Added two overlapping timed commitments and a two-day all-day fixture to make the layout visible during development. Availability uses every blocking event regardless of display visibility. Assignments stay separate.
- The `synctivity` scheme built successfully on My Mac and iPhone 17 (iOS 27.3 Simulator). The final calendar suite ran all 20 cases on each destination, with zero failures or skips. Coverage includes navigation, time zones and daylight-saving transitions, clipping, overlap, and availability.
- The macOS app launched. Desktop accessibility and screen-capture permissions are unavailable in this session, so live navigation, filtering, inspection, and resizing could not be verified. Xcode's desktop preview timed out on both attempts.
- On iPhone 17, the app launched and the Today light-mode screenshots and interactions confirmed the four native tabs, selected-date changes, chronological events, the all-day event's exclusive end, the open-time disclosure, and opening and dismissing event details.
- Next milestone is the iOS monthly calendar and daily agenda, followed by the mobile Assignments interface. The shared calendar engine is available for those views.

## 2026-12-15 · Phase 2 native application shell

- Replaced the starter view with native platform shells. macOS opens the weekly grid with a resizable and collapsible sidebar, sample calendar filters, date controls, search, and event popovers. iOS opens the Today timeline with a selectable week strip, upcoming assignments, a read-only event sheet, and native tabs.
- Both platforms share calendar and academic models, a sample schedule, and semantic styling. Day and week navigation are available on macOS. The monthly calendar and event creation are labeled as unavailable in the shell.
- Figma MCP returned design context and screenshots for all three linked frames. The requests returned no bound variables. The app uses the design's layer colors, locally bundled category dots, and native system controls.
- The `synctivity` scheme built and launched on My Mac and iPhone 17 (iOS 27.2 Simulator). Both final builds passed.
- Simulator interaction verified the safe-area insets, four tabs, changing the selected day, sample assignments, and opening and dismissing event details. A light-mode screenshot confirmed the selected-date fill and single-line timestamps. The timeline keeps the meridiem in accessibility labels. The dark accessibility-size preview confirmed that the date picker and stacked timeline remain readable.
- Compared the macOS light and compact dark previews with the weekly frame. The sidebar, date controls, seven-day grid, and event cards rendered in both appearances. Compact windows use horizontal scrolling, and long card labels can truncate. The macOS app launched, but the session had no desktop screen capture or accessibility access for live interaction and resizing checks. No automated test suite was run for this milestone.
- Next milestone: implement the functional calendar engine for real event layout and date navigation. Use it to support calendar availability and the remaining calendar views before connecting providers.

## 2026-12-14 · Phase 1 complete

- Inspected the existing native project, confirmed the starter entry point, and established the development instructions, setup guide, architecture, design handoff, and roadmap.
- The `synctivityApp` entry point presents `ContentView` in a `WindowGroup`. App source, assets, project settings, and test sources were preserved.
- Inspected the local Git configuration. The working tree was clean before Phase 1, `main` tracked `origin/main`, and both local refs pointed to initial commit `67476b7`. The configured remote is `https://github.com/cgscodes/synctivity.git`.
- Figma MCP access to the macOS Weekly Calendar frame was verified before Phase 1.

## Project baseline

| Item | Verified configuration |
| --- | --- |
| Toolchain | Xcode 27.2 (27B52), Apple Swift compiler 6.4.2 |
| Language and concurrency | Swift 5 language mode, approachable concurrency enabled, app default actor isolation set to `MainActor` |
| Platforms | macOS 27.2, iOS 27.2 for iPhone and iPad, and visionOS 27.2 |
| Configurations | Debug and Release |
| Scheme and targets | Shared `synctivity` scheme. App target `synctivity`, Swift Testing target `synctivityTests`, and UI test target `synctivityUITests`. |
| Source layout | `synctivity/` contains the app entry point, starter view, and asset catalog. Unit and UI tests live in their respective target directories. |

## Build verification

| Platform | Xcode destination | Result |
| --- | --- | --- |
| macOS | My Mac | Build passed |
| iOS | Any iOS Simulator Device | Build passed |

Verification covered compilation and assembly. App launches, test execution, iOS device signing, and visionOS builds were outside this check.

## Known blockers and next step

No open blockers for Phase 1. Provider authentication, backend services, synchronization, and persistence remain pending their respective milestones. No external packages were added.

Start Phase 2 with the macOS weekly calendar shell using fixture data and the linked Figma frame. Then extend the shared calendar state and platform-specific presentation to macOS daily and iOS Today and monthly agenda views.
