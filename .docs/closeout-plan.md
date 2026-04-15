# Remaining Work Plan

This is the only active implementation plan in the repo.

Everything below assumes the currently shipped surface area stays intact. The remaining work is now primarily platform QA and final Apple-app validation.

## Baseline

As of 2026-04-14:

- all major planned product areas are shipped in code
- `swift test` passes in `packages/swift`
- current result: 344 tests in 37 suites
- `make lint` passes cleanly
- `make periphery` passes cleanly
- live persistence no longer silently downgrades to in-memory storage
- review-generated handwriting and speech assets now persist through `AssetStore`, not directly from `ReviewFeature`
- remaining work is mostly manual QA and app-shell verification, not net-new feature invention

Shipped surface already includes:

- FSRS scheduling
- adaptive scaffolding
- handwrite review
- speak review
- compose review
- native ingestion and manual QA entry flows
- XP, goals, streaks, freeze days, and repair
- stats and settings

## Completed This Pass

- removed the live in-memory persistence downgrade from both dependency registration and app bootstrap
- made app bootstrap failure explicit with a dedicated boot error screen instead of a fake live store
- moved review-generated handwriting and speech persistence behind `AssetStore`
- removed the `AssetStore` temporary-directory downgrade in live dependency registration
- added regression coverage for review-asset persistence failure
- reran automated verification successfully:
  - `swift test`
  - `make lint`
  - `make periphery`

## Remaining Work

## Workstream 1: Manual Apple-Platform QA

The remaining risk is now mostly in Apple-framework integration and real-device behavior.

### M1. Input-mode validation

Validate on simulator and at least one real device where possible:

- handwrite OCR success and failure flows
- speech permission denied flow, including Settings redirect
- speech record / stop / persist / advance flow
- TTS playback and autoplay preference behavior
- compose grading on supported devices and explicit unsupported-path behavior on unsupported devices

### M2. Persistence and resume validation

- handwriting and speech asset paths remain resolvable after relaunch
- review persistence survives app termination between sessions
- imported assets resolve correctly after deck import and re-import

### M3. Motivation and navigation validation

- daily progress refresh after session dismiss
- streak repair flow with sufficient and insufficient XP
- freeze-day toggling and limit messaging
- stats navigation, settings saves, and deck editing refresh flows

Acceptance criteria:

- manual checklist completed on current app build
- any discovered issue becomes a concrete tracked fix before final closeout

## Workstream 2: Apple App Build Verification

The package-side verification is clean, but direct `xcodebuild` verification is still blocked by macro approval for Point-Free package macros in the local Xcode environment.

Current blocker:

- `xcodebuild -project apps/apple/Bemo.xcodeproj -scheme Bemo -destination 'generic/platform=iOS Simulator' build`
- fails before app-source compilation because package macros such as `ComposableArchitectureMacros`, `CasePathsMacros`, `DependenciesMacrosPlugin`, and `PerceptionMacros` are not enabled in the current Xcode environment

Acceptance criteria:

- package macros are approved in Xcode/project settings
- simulator build completes successfully

## Execution Order

1. approve package macros for the Apple app target environment
2. complete M1-M3 manual Apple-platform QA
3. rerun simulator build after macro approval
4. update docs if any shipped behavior changed during final QA

## Exit Criteria

- `swift test`, `make lint`, and `make periphery` all pass cleanly
- no silent live fallback for persistence or storage
- no reducer-owned file writes for review assets
- simulator build succeeds after macro approval
- manual QA completed for framework-heavy flows
- docs describe current shipped behavior only
