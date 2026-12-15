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
