# Bemo Repository Rules

This file is the root source of truth for architecture, dependency flow, and codebase conventions in this repository.

## Non-Negotiables

- Optimize for explicitness, local reasoning, and deterministic behavior.
- Prefer straightforward code over clever abstractions.
- No magic.
- No silent fallback logic in live code paths.
- No shims, compatibility layers, or helper indirection unless they remove real duplication at an existing boundary.
- If behavior matters, give it a named type, named action, named dependency, and test coverage.

If a live capability is unavailable, surface that explicitly with a typed error or explicit state. Do not silently swap storage backends, directories, schedulers, evaluators, or providers.

## Canonical Documents

- `AGENTS.md`: repo-wide engineering rules and TCA architecture.
- `.docs/plan.md`: canonical product and architecture reference for the shipped system.
- `.docs/design-system.md`: canonical UI and interaction reference.
- `.docs/closeout-plan.md`: the only place open implementation work should live.

Phase-by-phase implementation writeups are temporary. Once work ships, delete them or fold the lasting parts into a canonical reference doc.

## Architecture Principles

- The codebase should read from the outside in: product flow, feature flow, reducer flow, dependency call.
- Dependencies must flow downward. Policy belongs above mechanism.
- Reducers orchestrate product behavior. Dependency clients perform external work. Pure modules compute.
- Views render state and send actions. They do not own business logic.
- Cross-module boundaries should use explicit value types, not leaked framework models.
- When a boundary becomes ambiguous, simplify the boundary. Do not paper over it with a utility layer.

## Module Boundaries

### `Core`

Purpose: pure domain vocabulary and rules.

Allowed:

- Value types
- Enums
- pure helpers
- protocol surfaces that define real domain seams

Not allowed:

- TCA
- SwiftUI
- SwiftData
- Apple service frameworks
- file system access
- hidden defaults that change runtime behavior

### `Models`

Purpose: SwiftData models and model-specific encoding/decoding helpers.

Allowed:

- `@Model` types
- persistence-shaped codecs tied to model storage

Not allowed:

- feature logic
- TCA
- view code
- network or Apple service integration

### `Persistence`

Purpose: the only layer that owns `ModelContainer`, `ModelContext`, data fetches, writes, imports, and persistence-facing snapshots.

Allowed:

- actor-isolated persistence logic
- import/export mechanics
- snapshot construction
- persistence-specific file ownership

Not allowed:

- SwiftUI
- reducer logic
- navigation
- direct view state

Rules:

- `Persistence` returns value snapshots to features; do not leak SwiftData models across the boundary.
- Live persistence must not silently fall back to in-memory storage.
- If files are persisted as part of a domain flow, that ownership belongs here or in an explicit persistence-adjacent dependency such as `AssetStore`, not in a feature reducer.

### `Scheduler`

Purpose: pure spaced-repetition and scaffolding computation.

Allowed:

- FSRS logic
- scaffolding transitions
- pure scheduling wrappers

Not allowed:

- persistence
- TCA
- UI logic

### `Evaluators`

Purpose: grading logic.

Allowed:

- pure evaluators
- prompt construction for LLM-backed evaluators
- parser logic for evaluator output
- small injected closures for truly external work

Not allowed:

- TCA
- persistence
- direct Apple framework calls
- feature-specific branching

Rules:

- Evaluators decide grading semantics.
- Feature reducers decide user flow.
- AI providers do not own prompt policy or grading policy.

### `AIProvider`

Purpose: thin wrappers around Apple-native capabilities.

Allowed:

- framework integration
- availability checks
- typed error mapping from framework failures

Not allowed:

- product policy
- review-flow branching
- hidden fallback chains that change behavior without reducer involvement

Rules:

- Providers should be narrow and explicit.
- If a provider is unavailable, throw `.unavailable` or an equivalent explicit error.
- Do not silently downgrade to another backend unless the caller explicitly asked for that behavior and tests cover it.

### `SharedUI`

Purpose: reusable UI primitives and platform view wrappers.

Allowed:

- small reusable views
- styling primitives
- isolated platform wrappers needed for UI controls

Not allowed:

- business rules
- persistence access
- feature orchestration

### `AppFeature`

Purpose: TCA reducers, views, dependency registration, navigation, and app-level orchestration.

Allowed:

- feature state and actions
- reducer logic
- dependency composition
- navigation state
- mapping snapshots into feature state

Not allowed:

- leaking feature logic into views
- direct `ModelContext` access
- direct framework calls that should live behind dependencies

## Strict TCA Rules

### Feature Structure

- Every feature is an `@Reducer` with co-located `State`, `Action`, dependencies, and reducer body.
- Prefer one reducer per domain concept.
- If a feature needs a view, use a matching `*View.swift` file.
- Keep feature names concrete: `ReviewFeature`, `SettingsFeature`, not generic shells.

### State

- State is the source of truth for the feature.
- Keep durable domain state separate from ephemeral UI state.
- Use computed properties only for pure, cheap derivation.
- Do not store the same fact in multiple mutable places unless there is a clear synchronization boundary and a test proving it.

### Actions

- Actions must describe real events: user intent, async responses, child outputs, lifecycle triggers.
- Prefer explicit result actions such as `sessionLoaded`, `saveFailed`, `ocrCompleted`.
- Do not use vague catch-all action names as dumping grounds.
- If a parent needs to react to child behavior, model that explicitly in parent action handling.

### Reducers

- Reducers own effect orchestration.
- Effects start from explicit actions, not from initializers, property observers, or hidden view behavior.
- Capture the exact values an effect needs before entering `.run`.
- Keep branching explicit in the reducer rather than in shared "smart" helpers when the behavior is product-specific.
- If fallback behavior exists, it must be visible in reducer state/action flow and covered by tests.

### Navigation

- Parent reducers own navigation state and child lifetimes.
- Use `StackState` / `StackAction` for push-style flows.
- Use `@Presents` for modal child state.
- Children do not reach sideways into siblings or up into parent state.
- Parents interpret child outputs and decide navigation or sibling refreshes.

### Dependencies

- Use `@Dependency` for external capabilities.
- Prefer one dependency client per real capability.
- Dependency clients should be small, explicit structs with named operations.
- Do not introduce pass-through wrappers that add no semantic boundary.
- Views should not access dependency clients directly unless the dependency is purely view-environment behavior such as `openURL` or dismissal.

### Views

- Views render.
- Views bind simple input state.
- Views send actions.
- Views do not decide business policy.
- Views do not perform persistence, file, or framework work that belongs behind a dependency.

## Explicit Boundary Rules

- No `FileManager` access in reducers for new code.
- No `UserDefaults` access outside an explicit dependency or persistence layer.
- No SwiftData models in view state.
- No reducer may silently replace a failed live dependency with a different persistence or storage mode.
- No "best effort" hidden fallback that changes correctness, durability, or user-visible behavior.

If a fallback is required for product reasons:

- make it explicit in state and action flow
- make the user-visible consequence explicit
- test the primary path and the fallback path

## Testing Rules

- Every reducer behavior change needs `TestStore` coverage.
- Every dependency failure path that affects product behavior needs a test.
- Pure modules get direct unit tests.
- Persistence tests use in-memory containers and assert real snapshots and writes.
- Time-based behavior uses a controllable clock in tests.
- A bug fix is not complete without a regression test.

If behavior is too hard to test cleanly, the architecture is probably too implicit.

## Abstraction Rules

- Prefer concrete value types over protocols unless the seam is real and already justified.
- Do not add base reducers, feature superclasses, coordinator layers, service locators, or generic helper systems to save a few lines.
- Repetition is acceptable when it keeps domain behavior obvious.
- Introduce an abstraction only when at least two real call sites need the same concept and the abstraction makes the call sites easier to understand.

## Documentation Hygiene

- Keep docs in present tense when they describe shipped behavior.
- Keep pending work only in `.docs/closeout-plan.md`.
- When code and docs disagree, fix the docs or the code in the same change.
- Do not leave stale plan files describing already-shipped phases.

## Current Refactor Direction

When touching existing code, move it toward these rules:

- push file persistence out of features and into explicit storage boundaries
- remove silent live fallbacks that can hide real failures
- keep TCA flows parent-owned and explicit
- tighten dependency clients instead of adding helper indirection
