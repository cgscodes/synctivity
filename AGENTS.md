# Synctivity development instructions

Read this file before starting repository work. Check [PROGRESS.md](docs/PROGRESS.md) for the current milestone, then consult [ARCHITECTURE.md](docs/ARCHITECTURE.md), [DESIGN.md](docs/DESIGN.md), and [ROADMAP.md](docs/ROADMAP.md) as relevant.

## Workflow

- Inspect the relevant files and current changes before editing. Preserve working behavior and existing user changes.
- Keep changes small, testable, and within the requested scope. Reuse existing code and avoid unrelated refactors, speculative abstractions, empty folders, and dependencies without a current need.
- Use Xcode as the primary environment. Build the `synctivity` scheme for My Mac and an iOS Simulator destination. Report each result separately and distinguish builds from app runs and test runs.
- Diagnose failures before retrying. Use the existing Swift Testing unit target and XCUIAutomation UI target when coverage is needed.
- Update [PROGRESS.md](docs/PROGRESS.md) after milestones with verification results, blockers, and the next step.
- Obtain explicit approval before committing or pushing.

## Implementation

- Use native Swift and SwiftUI. Keep domain models, networking, business logic, and reusable components shared. Adapt presentation where macOS and iOS conventions differ.
- Organize code by feature as it grows. Prefer SwiftUI state and Observation, and use structured concurrency for asynchronous work. Keep isolation explicit at UI and background-work boundaries.
- Consult the relevant Figma frame when implementing a screen. Retrieve the smallest useful selection and reuse existing design tokens and components.
- Verify official provider documentation before implementing a connection. Limit reads and writes to the provider's documented capabilities and the ownership rules in [ARCHITECTURE.md](docs/ARCHITECTURE.md).
- Keep credentials out of source, logs, screenshots, and commits. Keep privileged provider credentials server-side, enforce per-user access, and validate external inputs.
- Reuse known project facts and focused searches to conserve resources. Keep summaries concise and avoid repeated scans or full-file Figma retrieval.
