# Bemo Reference

This document describes the current system. It is not a phase log.

Shipped behavior should be documented here in present tense. Open implementation work belongs only in `.docs/closeout-plan.md`.

## Product

Bemo is an Apple-platform study app built around short, explicit review loops:

- deck-based study content
- multiple response modes: `select`, `recall`, `type`, `handwrite`, `speak`, `compose`
- FSRS scheduling with adaptive scaffolding layered on top
- native deck ingestion plus minimal manual deck/entry editing for QA
- motivation systems: XP, daily goals, streaks, freeze days, streak repair
- support screens: deck list, deck detail, review, stats, settings

The app is intentionally native-first and Apple-framework-first. OCR, speech recognition, TTS, and on-device LLM grading are all mediated through explicit dependencies.

## Package Layout

`packages/swift` is the product core. The module graph is intentionally simple:

- `Core`: pure domain types, enums, configuration, and protocol surfaces
- `Models`: SwiftData models only
- `Persistence`: actor-backed data access, imports, snapshots, stats, preferences, and review recording
- `Scheduler`: FSRS and scaffolding computation
- `Evaluators`: exact, fuzzy, numeric, speech, and LLM-backed grading
- `AIProvider`: thin Apple-framework wrappers
- `SharedUI`: reusable visual primitives and platform view wrappers
- `AppFeature`: TCA reducers, views, navigation, and dependency registration

`apps/apple` is the native app entry point that hosts the Swift package.

## Runtime Architecture

The TCA shell is rooted in `AppFeature`.

- `AppFeature` owns app startup, deck list state, navigation stack, home progress state, streak flows, and top-level refresh behavior.
- Child features own focused domains such as review, settings, stats, deck editing, and entry editing.
- Navigation is parent-owned and explicit through `StackState` and `StackAction`.
- Reducers orchestrate behavior through dependency clients; views render state and send actions.

Key dependency seams in `AppFeature` today:

- `persistence`
- `reviewSession`
- `scheduler`
- `evaluator`
- `ocrClient`
- `speechClient`
- `ttsClient`
- `llmClient`
- `assetStore`
- `feedbackClient`

## Review Loop

The review flow is intentionally linear and explicit:

1. `AppFeature` seeds initial data and drives navigation into a deck.
2. `DeckDetailFeature` starts a review session.
3. `ReviewSessionClient` asks persistence for card snapshots, applies preferences and scaffolding, builds `ReviewCard` values, and interleaves the session.
4. `ReviewFeature` collects user input for the current response mode.
5. Mode-specific preprocessing happens before evaluation when needed:
   - handwrite: image -> OCR text
   - speak: audio -> transcription
   - compose/type: direct text
6. `EvaluatorClient` runs the configured evaluator chain.
7. `Scheduler` computes the next review state.
8. `Persistence` records the review and card updates.
9. On dismiss, `AppFeature` updates daily progress and streak-related state.

This keeps the ownership split clear:

- providers handle capabilities
- evaluators handle grading
- scheduler handles learning-state transitions
- persistence handles durability
- reducers handle product flow

## Ingestion Boundary

Deck ingestion is native and explicit.

- The payload contract lives in code through `DeckPayload`, `DeckPayloadValidator`, importer logic, and tests.
- `DeckImportClient` and `AssetStore` mediate import-time file handling.
- Manual deck and entry editing exists for QA and local authoring validation.

The payload contract should be treated as a product boundary, but the source of truth is the code and tests, not a stale planning doc.

## Current Constraints

- Apple-native frameworks only for OCR, speech, TTS, and on-device LLM usage
- no cloud fallback in the native review loop
- explicit reducer-driven fallback UI when a capability fails
- simple module graph and direct dependency flow over abstraction-heavy architecture

## Canonical Sources Of Truth

- Root architecture and coding rules: `AGENTS.md`
- Visual language and component rules: `.docs/design-system.md`
- Remaining implementation work: `.docs/closeout-plan.md`
- Behavior and contracts: the code and tests under `packages/swift`
