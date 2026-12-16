# Architecture

Synctivity is a native multiplatform SwiftUI app. The current `synctivityApp` entry point opens `ContentView` through a `WindowGroup`. Introduce feature modules and integration code when a milestone needs them.

## Organization

| Area | Responsibility |
| --- | --- |
| `App` | Scene setup, app composition, and top-level navigation |
| `Core` | Shared domain models, networking, and business rules |
| `DesignSystem` | Shared tokens and reusable SwiftUI components |
| `Features` | Calendar, Today, details, settings, and sync status as they ship |
| `Integrations` | Provider requests, response mapping, and sync coordination |
| `Platform` | Platform-specific presentation and OS behavior |
| `Resources` | Assets and localization resources as needed |

Keep view-local state in SwiftUI and use Observation when shared feature state needs distinct ownership. Share models and operations between platforms. Keep UI updates on the main actor and use Swift concurrency for asynchronous work. Introduce protocols or additional layers when concrete callers or tests benefit.

## Calendar engine

`CalendarEngine` uses an injected Foundation calendar and time zone. Weeks default to Monday and can start on another weekday. Day and week navigation uses calendar arithmetic. The sample schedule is anchored when a window opens and stays on those dates as the user browses.

- Timed events store absolute start and end instants. All-day events store civil date components in the scheduling calendar. Both use half-open intervals, so an event ending at midnight appears only on the preceding day. The engine keeps the original interval for event details and clips each occurrence to its day.
- The grid uses nominal local clock hours. The skipped spring-forward hour remains on the axis. Both occurrences of the repeated autumn interval share one clock band, with each occurrence getting half of that band's height. The same mapping drives the current-time line. Availability and elapsed event duration use absolute instants.
- The layout sorts by start, then end and stable ID. It reuses the first free column within each connected overlap group and divides the group's width by its peak column count. Adjacent events can reuse a column. A short card may receive extra visual height within the space before the next event while retaining its scheduled interval.
- Availability clips blocking intervals to the planning window, then advances one cursor through sorted commitments to merge overlapping and adjacent busy time. Timed events block by default. All-day events block only when explicitly configured. Assignment deadlines stay separate from scheduled commitments. Display filters apply only to presentation. The development planning window is 8 AM–10 PM, with configurable hours and minimum elapsed availability. A skipped planning boundary advances to the next valid clock time, and a repeated boundary resolves to its first occurrence.

## Data ownership

| System | Authority | Synctivity boundary |
| --- | --- | --- |
| Google Calendar | Calendar events and authoritative scheduled dates and times | Read selected calendars. Use supported Google operations for user-initiated event creation and editing. |
| Notion | Academic course, assignment, and resource metadata, including source deadlines | Read courses and assignments for the MVP. Render deadlines as overlays without writing them to Google Calendar. |
| Things 3 | Planned authority for task and subtask completion | Deferred. |
| Structured | Planned daily planning and execution workflows | Deferred. |
| Supabase | Normalized records, external IDs, relationships, sync state, and authorization | Maintain the records Synctivity needs to link sources, present a unified view, and enforce account boundaries. |
| Synctivity | Unified presentation and synchronization orchestration | Show source context and sync status. Route supported edits to the owning provider. |

Scope external identifiers to the provider and the relevant account or source so retries can reconcile the same records. Keep each provider's sync state independent. Reads can refresh the normalized representation. User edits go through supported provider operations, and confirmed provider data updates the representation. Detect stale edits where provider capabilities allow and surface conflicts or failed writes. Avoid circular writebacks, including converting academic overlays into calendar events automatically.

Before implementing an integration, verify official provider documentation for authentication, permissions, read and write support, update semantics, and limits. Use Supabase for the hosted integration layer when introduced. Evaluate SwiftData if a local cache or offline behavior becomes a concrete requirement.

## Security

- Keep secrets and privileged provider credentials server-side. Keep client session material in platform-appropriate secure storage if persistent sessions are introduced.
- Request least-privilege permissions and enforce per-user access at server and database boundaries, using row-level security where applicable.
- Validate provider data and user-supplied input at trust boundaries. Avoid silent external overwrites and make retries safe.
- Record sync failures with enough context to diagnose or retry them. Keep credentials and sensitive record payloads out of diagnostics.
