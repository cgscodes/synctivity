# Product vision

Synctivity is a local-first productivity orchestration app for macOS and iOS, built with Swift and SwiftUI. Its first goal is to eliminate duplicate academic and productivity administration so the user can sustain consistent academic performance during Spring 2027.

**Input once. Organize automatically. Plan intentionally. Execute consistently. Synchronize progress.**

## Application responsibilities

| Application | Responsibility |
| --- | --- |
| Notion | Authoritative source for courses, assignment descriptions, deadlines, academic weights, and grades. Receives supported assignment status updates from Synctivity. |
| Google Calendar | Authoritative source for calendar commitments and scheduled study sessions. |
| Things 3 | Authoritative source for assignment microtasks, checklists, and their completion states. |
| Synctivity | Academic organization, scheduling, links between records, daily planning, progress coordination, and reusable activities. |

Synctivity focuses on the workflows that connect those tools. Structured is a candidate for selective replacement once Synctivity meets the user's actual daily planning needs. Full replacements for Notion and Things 3 are outside the current scope.

## Academic workflow

1. Enter courses and assignments once in Notion and import them into Synctivity.
2. Group assignments into automatically generated course sections using stable course identifiers. Show assignments and deadlines in the calendar and academic views.
3. Create a study session by dragging a course or assignment onto the macOS calendar, or by selecting an assignment and scheduling it manually.
4. Carry the relevant course and assignment context into the session automatically. One assignment can have multiple study sessions.
5. Create or link a corresponding Things 3 project and assignment to-do. Manage the assignment's microtasks and checklists in Things.
6. Retrieve completion information where supported, update Synctivity progress, and write appropriate status changes back to Notion.
7. Confirm submission explicitly before Synctivity marks the assignment Awaiting Grade. Microtask completion is evidence of work progress. Submission requires its own confirmation.

## Daily planning

- Provide reusable activity templates, recurring routines, and a history of daily plans.
- Suggest SF Symbols deterministically and let the user search for a different activity icon.
- Keep ordinary calendar events free of automatic completion checkboxes. Keep actionable tasks and routines with optional completion tracking distinct from events.
- Suggest available windows using deterministic calendar calculations. Schedule a suggestion only after approval.

## Design and scope

Keep the calendar central. Use native Apple conventions, Things 3-inspired visual simplicity, minimal navigation, and progressive disclosure. Give each responsibility one place for input. Reuse the existing design system and implemented UI, and add screens, tabs, or settings only when they serve a concrete workflow.

Defer HealthKit, eLC automation, advanced grade forecasting, generative AI, and full replacements for Things or Notion until the core workflow is dependable. See the [architecture](ARCHITECTURE.md) for data boundaries and the [roadmap](ROADMAP.md) for target dates.
