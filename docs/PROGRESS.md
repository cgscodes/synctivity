# Progress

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
