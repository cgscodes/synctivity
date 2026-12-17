# Architecture

Synctivity is a local-first SwiftUI app for macOS and iOS. SwiftData stores Synctivity-owned calendar records on each device. Future integrations can store the provider data needed for offline planning while each provider retains authority over its own fields. See the [product vision](PRODUCT_VISION.md) for the workflow.

## Organization

| Area | Responsibility |
| --- | --- |
| `App` | Scene setup, app composition, and top-level navigation |
| `Core` | Shared domain models, calendar calculations, and business rules |
| `DesignSystem` | Shared tokens and reusable SwiftUI components |
| `Features` | Calendar, Today, details, settings, and sync status as they ship |
| Local persistence | Durable records, external references, and synchronization state as needed |
| Integrations | Provider operations and response mapping behind small interfaces |
| `Platform` | Platform-specific presentation and OS behavior |
| `Resources` | Assets and localization resources as needed |

These are responsibilities. Add folders and abstractions as concrete use cases arise. Keep view-local state in SwiftUI and use Observation when shared feature state needs distinct ownership. Share models and operations between platforms. Keep UI updates on the main actor, make store isolation explicit, and use Swift concurrency for asynchronous work.

## Calendar engine

`CalendarEngine` uses an injected Foundation calendar and time zone. Weeks default to Monday and can start on another weekday. Navigation uses calendar arithmetic. The engine receives shared value models from the local store or from preview and test fixtures.

- Timed events store absolute start and end instants. All-day events store civil date components in the scheduling calendar. Both use half-open intervals, so an event ending at midnight appears only on the preceding day. The engine keeps the original interval for event details and clips each occurrence to its day.
- The grid uses nominal local clock hours. The skipped spring-forward hour remains on the axis. Both occurrences of the repeated autumn interval share one clock band, with each occurrence getting half of that band's height. The same mapping drives the current-time line. Availability and elapsed event duration use absolute instants.
- The layout sorts by start, then end and stable ID. It reuses the first free column within each connected overlap group and divides the group's width by its peak column count. Adjacent events can reuse a column. A short card may receive extra visual height within the space before the next event while retaining its scheduled interval.
- Availability clips blocking intervals to the planning window, then advances one cursor through sorted commitments to merge overlapping and adjacent busy time. Timed events block by default. All-day events block only when explicitly configured. Assignment deadlines stay separate from scheduled commitments. Display filters apply only to presentation. The development planning window is 8 AM–10 PM, with configurable hours and minimum elapsed availability. A skipped planning boundary advances to the next valid clock time, and a repeated boundary resolves to its first occurrence.

## Data ownership

| System | Authority | Synctivity boundary |
| --- | --- | --- |
| Google Calendar | Calendar commitments and scheduled study sessions | Read selected calendars and route user-approved creation or edits through supported operations. Synctivity owns the link between a session and its academic context. |
| Notion | Courses, assignment descriptions, deadlines, academic weights, and grades | Import academic fields and render deadlines as overlays. Limit writeback to appropriate mapped status changes. |
| Things 3 | Assignment microtasks, checklists, and their completion states | Create or link the relevant project and assignment to-do where supported. Retrieve completion only through a verified mechanism. |
| Synctivity | Academic organization, scheduling intent, record relationships, daily plans, progress coordination, and reusable activities | Store local records and provider mirrors. Group courses by stable ID and support multiple study sessions per assignment. Keep calendar events, actionable tasks, and optionally trackable routines distinct. |

## Synchronization

- Give each durable record a stable local identity. Scope provider references by provider, account or source, and record type as needed. Upsert on those references and keep links intact across renames and refreshes. Preserve relationships when a provider record becomes unavailable so the user can resolve them.
- Track sync state independently for each provider. Apply imported values to provider-owned fields. Use supported operations for user-approved scheduling and edits, track pending and failed writes, and reconcile provider responses and retries before creating again. Surface conflicts when a newer provider change would be overwritten. Treat deadline overlays as read-only calendar context.
- Derive work progress from supported Things completion data. Require explicit user confirmation of submission before writing Awaiting Grade to Notion. An imported status or a write acknowledgment does not trigger another outbound update. Leave grade fields under Notion ownership.
- Verify official provider documentation for authentication, permissions, supported operations, update semantics, and limits before implementing an adapter. Start calendar investigation with EventKit and a configured Google calendar. Confirm selection, permissions, writable calendars, identity across refreshes, change reconciliation, and behavior on macOS and physical iOS hardware. Consider custom Google OAuth or Calendar API infrastructure only if the EventKit investigation identifies a concrete gap.
- Treat Things project and to-do creation or linking, completion retrieval, and reliable background synchronization as separate verification questions. Start with user-initiated or foreground refresh and explicit sync feedback. Use a manual progress fallback if completion retrieval proves unavailable.

## Local persistence

- `LocalCalendarStore` opens one SwiftData container per running app, with a main-actor context shared by its windows. The app shows a retryable error if the store fails to open and leaves the existing files in place. Tests use independent in-memory containers or a unique temporary disk store.
- `LocalEvent` stores a stable UUID, title, category, optional notes, and timing. Timed events store absolute instants. All-day events encode Gregorian civil dates using UTC midnights and project them into the display calendar. The editor shows an inclusive last day and the engine receives an exclusive end. Timed events block availability and all-day events use the engine model’s nonblocking default.
- `LocalCourse` and `LocalAssignment` store stable UUIDs, course codes and titles, assignment titles and timed deadlines, and an optional assignment workflow status. Events can link to a course, an assignment, or both. An assignment supports multiple study sessions. The existing relationship rules preserve calendar events if an academic record is removed.
- `ContentView` observes the store using SwiftData queries and passes projections to the existing shells. `EventDraft` validates edits before it touches storage. Saves and deletes are explicit, and failed commits roll back pending changes. An editor with stale or deleted source data shows an error.
- New stores begin empty. The preview wrapper uses an in-memory store and displays `SampleSchedule` alongside it without inserting fixture records. Calendar engine tests continue to use fixtures directly.

The macOS and iOS stores are independent. Introduce a dedicated backend only when a demonstrated requirement warrants it. Evaluate cross-device storage only after synchronization requirements and signing capabilities are established.

## Academic workspace

- All Assignments and individual course views group stored records by course UUID and sort active work by deadline. Incomplete assignments past their deadline appear under Overdue. Awaiting Grade and Graded are accessible through Completed. The Mac sidebar and iOS Assignments drill-down use the same stored courses and counts.
- Local forms edit course code and title, or assignment title, course, deadline, and status. The main context verifies that the course exists and saves through the existing rollback path. Entering a submitted status requires explicit confirmation. Study-session completion and elapsed time leave workflow status as entered.
- Assignment details show the linked local study sessions from `LocalAssignment.studySessions`. Session creation and link editing are future scheduling work. The current model has no assignment description or notes field.
- Month indicators, day agendas, and the Mac deadline row read persisted assignments by their due day. A deadline opens the assignment detail. Calendar availability consumes only scheduled blocking events. Completed assignments remain part of calendar deadline history.
- The optional `workflowStatusRaw` field is the only schema addition. A missing value displays Not started, so older assignments need no backfill. The app uses SwiftData’s lightweight migration path. See [Phase 4.3 verification](PROGRESS.md#2026-12-17--phase-43-functional-academic-workspace) for the populated-copy regression and platform results.
- Debug simulator runs can set `SYNCTIVITY_VERIFICATION_STORE` to a fresh UUID for a disposable store under the app’s temporary directory. Use the same UUID for relaunch checks. Unit tests exercise separate in-memory and temporary disk stores.
- A future Notion importer should retain local UUIDs and preserve linked study sessions when upserting records. Resolve source-scoped IDs and course relationships, map status ownership and conflicts, and verify date-only or missing deadlines and description handling before expanding the schema. Keep submission confirmation explicit before any status writeback.

## Read-only system calendars

- EventKit has no read-only events authorization. On the supported OS versions, `requestFullAccessToEvents()` is the minimum permission that allows event reads. The generated Info.plist contains `NSCalendarsFullAccessUsageDescription` on both platforms. The sandboxed Mac target also generates `com.apple.security.personal-information.calendars`. iOS uses the system consent prompt and ordinary development signing for physical installation. Recheck permission on foreground entry and provide system Settings guidance for denied access. [Apple’s access requirements](https://developer.apple.com/documentation/eventkit/accessing-the-event-store) · [Calendar access levels](https://developer.apple.com/documentation/technotes/tn3152-migrating-to-the-latest-calendar-access-levels)
- The adapter lists system event calendars with their source titles, source types, and colors after permission is granted. Selection starts empty and lasts for the window session. Calendar and Today query the displayed months with a short margin for neighboring grid dates. Nearby ranges merge and distant ranges stay bounded. Refresh asks EventKit to refresh sources as needed and replaces the current snapshot. Delivery from Google to Apple Calendar can lag. The app has only read operations and stores the snapshot in memory, separately from SwiftData. [EventKit event queries](https://developer.apple.com/documentation/eventkit/ekeventstore/predicateforevents(withstart:end:calendars:))
- Timed events retain their absolute start and end dates. All-day dates are extracted in the system time zone and passed to the shared engine with an exclusive end. The engine clips multi-day events and lays out returned recurring occurrences. Canceled events and invalid or zero-length intervals are excluded. Free events do not block time. Busy, tentative, and unavailable events block time. When availability is unsupported, timed events block and all-day events leave the planning window open. Local category filters apply to presentation. Selected system calendars participate in both display and availability.
- The display key uses the calendar ID, the local item ID, and the original occurrence slot when available. This deduplicates repeated fetch results while preserving copies from different calendars. Moving a detached instance may preserve its original slot, while provider edits can still replace the surrounding IDs. Calendar and item IDs can change after a full sync, and moving an event can change its event ID. A server-provided external identifier can also be shared by multiple calendars or all instances of a series. Treat these display keys as session identifiers. [Calendar identity](https://developer.apple.com/documentation/eventkit/ekcalendar/calendaridentifier) · [Item identity](https://developer.apple.com/documentation/eventkit/ekcalendaritem/calendaritemidentifier) · [External identity](https://developer.apple.com/documentation/eventkit/ekcalendaritem/calendaritemexternalidentifier) · [Recurring occurrence dates](https://developer.apple.com/documentation/eventkit/ekevent/occurrencedate)
- Apple Calendar can surface calendars from a configured Google system account. A source title or CalDAV type alone does not establish Google provenance. The [Phase 4.2 checkpoint](PROGRESS.md#2026-12-17--phase-42-read-only-eventkit-feasibility) records the sources and behaviors actually observed. Confirm Google visibility and identity on both platforms before deciding on a direct Google Calendar API. Reserve a direct API investigation for a demonstrated visibility, write, or identity gap. [Mac calendar accounts](https://support.apple.com/guide/calendar/icl4308d6701/mac) · [iPhone calendar accounts](https://support.apple.com/guide/iphone/iphc37be2016/ios)

### Verify with a physical iPhone and Google calendar

1. Add or enable **Google** under **Settings → Apps → Calendar → Calendar Accounts** on the iPhone. On Mac, use **System Settings → Internet Accounts → Google** and enable **Calendars**. Open Apple Calendar and confirm the intended Google calendar and known events are present on each device. [iPhone calendar accounts](https://support.apple.com/guide/iphone/iphc37be2016/ios) · [Mac Internet Accounts](https://support.apple.com/guide/mac-help/mh35565/mac)
2. On iPhone, pair and trust the Mac, enable Developer Mode if requested, and select the physical iPhone in Xcode. Use the `synctivity` scheme and a development team with a signing identity and provisioning for that device. Build and run with Product → Run. [Apple’s Developer Mode guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)
3. In Synctivity, open **Settings → System calendars → Connect system calendars** and grant **Full Access**. If permission was denied earlier, use **Settings → Privacy & Security → Calendars → Synctivity** on iPhone or **System Settings → Privacy & Security → Calendars** on Mac. Return to Synctivity, verify the source against Apple Calendar, and turn on just the intended calendar.
4. Compare pre-existing timed, all-day, multi-day, and recurring items in Apple Calendar with the Synctivity week or monthly agenda. Check time zone and day boundaries, the read-only source detail, and co-display with a locally managed Synctivity event. On iPhone, expand **Today → Open time** and verify the expected effects of busy and free events. Turn off the selected calendar and confirm its events and blocks disappear.
5. To test external changes, use a disposable test calendar with a synthetic event. Edit its title or time outside Synctivity, wait for the edit to appear in Apple Calendar, reselect the calendar if needed, then use **Refresh system calendars**. Confirm the update replaces the old snapshot without duplicate occurrences. Repeat on the other platform and record whether the event is still identifiable there.

### Future writes and schema migration

First verify provider-backed writable calendars and EventKit occurrence behavior using a disposable Google calendar. A future write-capable flow should require user intent, re-fetch the chosen calendar and event immediately before writing, handle stale or missing references, distinguish single-occurrence from series changes, and verify results by reading them back. Full Access alone does not establish that a particular calendar permits edits.

Keep local UUIDs as the domain identity when external references are added. Use source-scoped provider references only after testing what survives refresh, edit, move, recurrence exceptions, and account removal. For schema changes, close the app and make a disposable copy of a populated store, including any SQLite sidecars such as its WAL. Open only the copy with an isolated store URL and run the proposed migration. Compare event and academic counts, UUIDs and links, timed and all-day values, and reopened data. Verify the error path separately when introducing a custom migration or recovery step.

## Current implementation risks

| Observation | Implication for implementation |
| --- | --- |
| SwiftData has a regression for adding the optional local workflow status. External references and future schema changes remain separate work. | Test each schema upgrade on a copy of a populated local store. Add provider/account-scoped identifiers when provider identity semantics are verified. Preserve local UUIDs and academic links. |
| `AcademicAssignment.dueDate` is a required `Date`, and the engine groups it by the display calendar's day. | Verify the source semantics for date-only, timed, and missing deadlines. Preserve date-only meaning across time zones and avoid inventing a time or shifting the displayed day. |
| Availability currently depends on event timing and a `blocksTime` flag. | Verify how imports represent all-day dates, recurring occurrences, edits, and busy or free commitments. Keep presentation filters independent of availability. |
| The app has no verified provider identity or completion path. | Check EventKit identifier changes and recurring-event identity, Notion status mapping and conflict behavior, and Things readback on each supported platform before promising synchronization. Physical iOS signing and background refresh remain open. |

## Manual verification

The [Phase 4.1 checkpoint](PROGRESS.md#2026-12-17--phase-41-local-persistence-and-event-management) records the build, automated test, and live interaction results.

1. Select a free date or time and choose New event. Add a distinct test title, a category, and notes. Save and open the event from the macOS grid or iOS Today or monthly agenda.
2. Open Edit, change both time and title, save, and confirm the new placement. On iOS, expand Open time on Today and compare a timed event inside the 8 AM–10 PM planning window before and after moving it. Hide the event’s category in Calendar filters and check that it still blocks time.
3. Quit and relaunch on the same destination. Confirm the edited event and details persist. Open Edit, choose Delete event, and confirm. Relaunch again and check that the event remains gone.
4. Repeat with an all-day event spanning several dates. Check that it appears through the last selected day and leaves the timed planning window open. Verify month navigation on iOS and the pinned headers, full-day scroll, and current-time marker on macOS.

## Security

- Use Keychain for app-managed credentials and session material. If a backend is justified, keep privileged provider credentials server-side.
- Request least-privilege permissions and enforce per-user access at server and database boundaries, using row-level security where applicable.
- Validate provider data and user-supplied input at trust boundaries. Avoid silent external overwrites and make retries safe.
- Record sync failures with enough context to diagnose or retry them. Keep credentials and sensitive record payloads out of diagnostics.
