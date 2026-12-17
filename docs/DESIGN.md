# Design

Figma is the authoritative visual reference. Things 3 informs the app's restraint and clarity. Notion Calendar, Apple Calendar, and Structured inform calendar navigation and day planning.

## Visual and interaction principles

- Keep the calendar central and make dates and scheduled content easy to scan. Use minimal navigation and progressive disclosure for filters, sync details, and secondary actions. Add tabs and settings only when a workflow needs them.
- Prefer native SwiftUI controls, system text styles, SF Symbols, and semantic colors. Share tokens for typography, spacing, and semantic roles as patterns emerge.
- Support light and dark appearances. Check contrast, keyboard and focus behavior, VoiceOver labels, and text scaling as applicable.
- Use visual hierarchy, spacing, and separators to organize content. Avoid excessive rounded cards, decorative gradients, and motion that adds no interaction value.
- Distinguish calendar events from assignment deadlines with meaningful labels or symbols in addition to color.
- Keep ordinary calendar events free of automatic completion controls. Show completion controls on actionable tasks and routines with tracking enabled. Present available-time suggestions for approval before scheduling.

## Platform conventions

- **macOS** uses weekly and daily calendar views with pointer and keyboard navigation. Prefer native toolbars, menus, shortcuts, and context menus where they fit the workflow.
- **iOS** uses a focused Today view and a monthly calendar with a daily agenda. Use native navigation and sheets where appropriate, and keep controls comfortable to tap.
- Share the underlying models and reusable components. Adapt layouts and actions to the input methods and available space on each platform.

## Figma handoff

1. Open the frame for the platform and state being implemented. Use [Design Foundations](https://www.figma.com/design/9uXFfbyfWqyxrKR6Wyh0Qg/synctivity---product-design-v0.1?node-id=12-21), [macOS Weekly Calendar](https://www.figma.com/design/9uXFfbyfWqyxrKR6Wyh0Qg/synctivity---product-design-v0.1?node-id=12-66), and [iOS Today](https://www.figma.com/design/9uXFfbyfWqyxrKR6Wyh0Qg/synctivity---product-design-v0.1?node-id=12-183) for the Phase 2 shells.
2. Use Figma MCP to inspect that frame and only the related states, components, or tokens needed for the change.
3. Map the design to system controls and shared tokens. Document intentional platform adaptations when they affect interaction or appearance.
4. Verify the implemented screen at relevant window or device sizes and in both appearances. Check accessibility and compare against the source frame.

## Phase 2 implementation

- The Foundations swatches supply the light palette and the 4-point spacing scale. The three frames returned no bound Figma variables. The asset catalog pairs the light palette with dark counterparts, and secondary text is slightly darker in light appearance for readability. Text uses SF Pro through native SwiftUI fonts.
- The macOS shell uses the reference's sidebar, workspace header, seven-day grid, and colored event cards. Native window controls, selection, search, and toolbar behavior follow the system. Event details open in a read-only popover. The reference has no all-day row or persistent inspector.
- The iOS shell follows the reference's date strip and timeline. Upcoming assignments follow the timeline, and the native tab bar and event sheet follow the system safe areas. The date strip adopts a date picker at accessibility text sizes.
- The SVG category markers from the two screen frames are bundled locally. The current-time line uses the clock, and the sidebar status identifies the sample schedule. Later calendar work added calculated open time to iOS Today and a month grid with a daily agenda to the iOS Calendar tab.
