# Design System

The visual and interaction language for the app. Every screen, component, and animation references this document. The goal is a UI that feels consistent, polished, and evokes joy — an app people want to open, not one they have to.

---

## Design philosophy

**Refined Duolingo.** The aesthetic is inspired by the warmth, tactility, and motivational energy of Duolingo, but dialed toward sophistication. We want the friendliness without the cartoon. Bold colors, rounded type, 3D buttons — but paired with subtle borders, warm neutrals, and restrained animation. The result should feel like a premium learning tool that happens to be fun, not a game that happens to teach.

**Three emotional pillars.** Every design decision should serve at least one:

1. **Confidence.** The user should always know where they are, what they can do, and what just happened. Clear hierarchy, obvious affordances, immediate feedback. No mystery meat navigation, no ambiguous icons, no states that leave the user wondering.

2. **Momentum.** The app should feel like it's pulling the user forward. XP ticking up, progress bars filling, streaks growing, cards resolving — every interaction should create a small forward motion. The design system provides components (XPCounter, ProgressBar, StreakBadge) specifically for this. Use them. Dead screens that show nothing happening kill motivation.

3. **Reward.** Effort should feel acknowledged. A correct answer gets a green flash and XP popup. Hitting a daily goal gets a celebration modal. Maintaining a streak gets a warm glow. These are not decorations — they are core to why users come back. But they must be earned and proportional. A wrong answer gets honest coral feedback, not a participation trophy. Over-rewarding erodes trust; under-rewarding erodes motivation.

**The sacred review loop.** The card review session is the most important screen in the app. It must be fast, focused, and distraction-free. No navigation chrome, no settings, no deck management — just the card, the input, and the feedback. Every millisecond of latency, every extra tap, every visual distraction in the review loop is a bug. Design the review session like it's the only screen in the app, then design everything else to get the user there.

---

## Color

All colors are defined in `AppColor` and adapt automatically between light and dark mode. Never use raw hex values or SwiftUI built-in colors (`.blue`, `.green`, etc.) — always reference the semantic tokens.

### Palette

| Role | Token | Light | Dark | Use |
|---|---|---|---|---|
| **Primary** | `AppColor.primary` | `#58CC02` | `#7EE533` | Main CTAs, success, correct answers |
| Primary depth | `.primaryDepth` | `#46A302` | — | Raised button bottom border |
| Primary tint | `.primaryTint` | `#DFF7C8` | `#1A3D00` | Subtle success backgrounds |
| **Secondary** | `.secondary` | `#1CB0F6` | `#49C5FF` | Secondary actions, info, links |
| Secondary depth | `.secondaryDepth` | `#1899D6` | — | Raised button bottom border |
| Secondary tint | `.secondaryTint` | `#DDF4FF` | `#002C40` | Info backgrounds |
| **Accent** | `.accent` | `#FF9F1C` | `#FFB940` | XP, streaks, rewards, achievements |
| Accent depth | `.accentDepth` | `#D4820F` | — | Raised button bottom border |
| Accent tint | `.accentTint` | `#FFF3D6` | `#3D2500` | Reward backgrounds |
| **Destructive** | `.destructive` | `#FF4B4B` | `#FF6B6B` | Errors, wrong answers, delete actions |
| Destructive depth | `.destructiveDepth` | `#CC3C3C` | — | Raised button bottom border |
| Destructive tint | `.destructiveTint` | `#FFE0E0` | `#3D0A0A` | Error backgrounds |
| **Purple** | `.purple` | `#A855F7` | `#C084FC` | Achievements, specials, bonus content |
| Purple depth | `.purpleDepth` | `#8A42CC` | — | Raised button bottom border |
| Purple tint | `.purpleTint` | `#F3E8FF` | `#2A0A45` | Special backgrounds |

### Surfaces

| Token | Light | Dark | Use |
|---|---|---|---|
| `.background` | `#F7F5F0` (warm off-white) | `#131320` (deep navy) | App background |
| `.surface` | `#FFFFFF` | `#1E1E32` | Card and container fills |
| `.surfaceElevated` | `#FFFFFF` | `#282845` | Modals, popovers |
| `.surfaceRecessed` | `#EFEDE7` | `#0D0D1A` | Inset areas, toggle tracks |

The background is intentionally warm — `#F7F5F0`, not cold gray. This matters. A warm background makes the whole app feel inviting. In dark mode, the deep navy (`#131320`) avoids the sterile OLED-black look while still being comfortable at night.

### Text

| Token | Light | Dark | Use |
|---|---|---|---|
| `.textPrimary` | `#1B1B2F` | `#F0F0F5` | Headings, body text |
| `.textSecondary` | `#6B7280` | `#9CA3AF` | Subtitles, descriptions |
| `.textTertiary` | `#9CA3AF` | `#6B7280` | Hints, placeholders |
| `.textInverse` | white | white | Text on colored backgrounds |

Primary text is dark navy, not pure black. This reduces harshness and pairs better with the warm background. In dark mode, the off-white (`#F0F0F5`) avoids the clinical feel of pure white text.

### Borders

| Token | Light | Dark | Use |
|---|---|---|---|
| `.border` | `#E5E2DA` | `#3A3A55` | Card borders, dividers |
| `.borderSubtle` | `#F0EDE5` | `#2A2A42` | Lightweight separation |

Borders are warm-tinted to match the background. They should be visible but never harsh. The default card treatment uses a 1pt border — thin enough to define the shape without drawing attention.

### Grading colors

| Result | Token | Color |
|---|---|---|
| Correct | `.gradeCorrect` | Primary green |
| Partial credit | `.gradePartial` | Accent amber |
| Incorrect | `.gradeIncorrect` | Destructive coral |

These are aliases to the main palette, not separate colors. The grade colors carry the same emotional associations throughout the app — green always means success, amber always means "close but not quite," coral always means wrong.

### Color rules

1. **Never use raw hex values.** Every color reference goes through `AppColor`. This is non-negotiable. If a color isn't in the palette, add it to `AppColor` — don't inline it.
2. **Never use SwiftUI built-in colors** (`.blue`, `.green`, `.red`) for semantic meaning. They don't match the palette and will look inconsistent.
3. **Depth colors are only for the raised-button border effect.** Don't use them for text, backgrounds, or other elements.
4. **Tint colors are for subtle backgrounds only.** Toast backgrounds, section highlights, soft badges. Never for text or borders.
5. **Text on colored backgrounds is always `.textInverse` (white)**, except on accent amber, which uses `.textPrimary` because white on amber has insufficient contrast.
6. **Disabled states use `.disabled` fill and `.disabledText` text.** Don't use opacity to fake a disabled state on the wrong base color.

---

## Typography

All fonts are defined in `AppFont`. The system uses two type families for distinct roles:

- **SF Rounded** — headers, buttons, labels, badges, counters. The rounded terminals give a friendly, approachable feel without a custom font.
- **SF Pro** (system default) — body text, descriptions, longer reading. Optimized for readability at body sizes.

### Type scale

| Token | Style | Weight | Design | Use |
|---|---|---|---|---|
| `.display` | 34pt fixed | Black | Rounded | Hero numbers, celebration overlays |
| `.largeTitle` | System largeTitle | Bold | Rounded | Screen titles |
| `.title` | System title | Bold | Rounded | Card titles, section headers |
| `.title2` | System title2 | Bold | Rounded | Secondary headers |
| `.title3` | System title3 | Semibold | Rounded | Tertiary headers, stat labels |
| `.headline` | System headline | Bold | Rounded | Button labels, list row titles |
| `.body` | System body | Regular | Default (Pro) | Primary reading text |
| `.bodyBold` | System body | Semibold | Default (Pro) | Emphasized body text |
| `.callout` | System callout | Medium | Default (Pro) | Supporting text, descriptions |
| `.caption` | System caption | Medium | Rounded | Labels, badges, metadata |
| `.caption2` | System caption2 | Regular | Rounded | Fine print, timestamps |
| `.micro` | 10pt fixed | Bold | Rounded | XP counters, tiny badges |

All semantic sizes (largeTitle through caption2) respect Dynamic Type and scale with the user's accessibility settings. The fixed sizes (display, micro) are used in decorative contexts where precise sizing matters more than scaling.

### Typography rules

1. **Headers are always SF Rounded.** Every title, button label, badge, and counter uses a rounded font. This is the visual identity — if it looks "serious" or "corporate," check the font.
2. **Body text is always SF Pro.** Definitions, example sentences, explanations, long descriptions — anything the user reads in paragraphs uses the default system design.
3. **Never use custom font sizes.** If a text element doesn't map to the scale, find the closest match. Adding a one-off `Font.system(size: 19)` is always wrong.
4. **Use `.monospacedDigit()` on any numeric display** — XP counters, streak counts, stat values, progress percentages. This prevents numbers from jumping as digits change.
5. **Pair font and color consistently.** Primary text uses `.textPrimary`. Subtitles use `.textSecondary` with `.callout` or `.caption`. Don't mix arbitrary combinations.

---

## Spacing

All spacing is defined in `AppSpacing`. Every padding, margin, and gap references these tokens.

### Scale

| Token | Value | Use |
|---|---|---|
| `.xxxs` | 2pt | Hairline gaps, icon-to-text micro spacing |
| `.xxs` | 4pt | Tight inner component gaps |
| `.xs` | 6pt | Small icon margins, compact gaps |
| `.sm` | 8pt | Standard small gap between related elements |
| `.md` | 12pt | Default padding within components |
| `.lg` | 16pt | Standard card insets |
| `.xl` | 20pt | Screen edge insets |
| `.xxl` | 24pt | Section separations |
| `.xxxl` | 32pt | Major section breaks |
| `.huge` | 40pt | Hero breathing room |
| `.massive` | 56pt | Distinct content zone separation |

### Layout constants

| Token | Value | Use |
|---|---|---|
| `.screenPadding` | 20pt | Horizontal inset from screen edges |
| `.cardPadding` | 16pt | Inset inside cards and containers |
| `.sectionSpacing` | 24pt | Vertical gap between content sections |
| `.listItemSpacing` | 12pt | Vertical gap between list items |

### Spacing rules

1. **Never hardcode numbers.** Use the tokens. `padding(16)` is wrong — it's `padding(AppSpacing.lg)`.
2. **Screen edges always get `.screenPadding`** (20pt). No exceptions. Content touching the screen edge looks broken.
3. **Cards always get `.cardPadding`** (16pt) internal inset unless a component explicitly manages its own padding (like `ListRow` within a zero-padding card).
4. **Related elements use `sm` (8pt).** Unrelated elements use `lg` (16pt) or `xxl` (24pt). The eye reads proximity as relationship.
5. **Section breaks use `.sectionSpacing`** (24pt). Between major sections on a scrollable screen, use `.xxxl` (32pt).

---

## Shape & elevation

### Corner radii (`AppRadius`)

| Token | Value | Use |
|---|---|---|
| `.xs` | 6pt | Inline pills, small badges |
| `.sm` | 8pt | Small buttons, tags, list press highlights |
| `.md` | 12pt | Text fields, small cards, small buttons |
| `.lg` | 16pt | Standard cards and containers |
| `.xl` | 20pt | Prominent cards, modals |
| `.xxl` | 24pt | Large modals, sheets |
| `.full` | 999pt | Capsule shapes |

Cards use `.xl` (20pt) by default. Buttons use `.md` (small), `.lg` (medium), or `.xl` (large) depending on size. Capsule shapes (pills, streaks, progress bars) use `Capsule()` — not a large radius value.

### Shadows (`AppShadow`)

| Level | Opacity | Blur | Y offset | Use |
|---|---|---|---|---|
| `.none` | — | — | — | Flat elements |
| `.subtle` | 4% | 2pt | 1pt | Toggles, minimal depth |
| `.low` | 6% | 4pt | 2pt | Default card shadow |
| `.medium` | 8pt | 8pt | 4pt | Elevated cards, popovers |
| `.high` | 15% | 16pt | 8pt | Modals, floating elements |

Shadows are subtle by design. The depth hierarchy comes primarily from surface color and borders, not heavy drop shadows. Cards use `.low` by default. Only modals and floating elements use `.medium` or `.high`.

### Borders

The default card border is 1pt in `AppColor.border`. This is warm-tinted (not gray) and creates a clean, defined edge without drawing attention. Borders and shadows can be combined — the default `ContentCard` uses both a 1pt border and a `.low` shadow for a polished, layered appearance.

**When to use borders vs. shadows:**
- **Borders** when you want defined edges (cards, text fields, containers). They feel structural and precise.
- **Shadows** when you want floating depth (elevated cards, modals). They feel lifted and important.
- **Both** for the standard card treatment. The border defines the shape; the shadow lifts it off the background.

---

## The raised button

The `RaisedButton` is the signature interactive element. It establishes the physical, tactile feel of the entire app.

### How it works

The button is built from two overlapping rounded rectangles:

1. **Face** — the bright, colored surface with the label. This is what the user sees and reads.
2. **Depth** — a darker rectangle positioned below the face, peeking out at the bottom by 3–5pt. This creates the "raised" 3D look, like a physical button sitting above the surface.

When pressed, the face slides down to align with the depth layer, creating the sensation of pushing a physical button into the surface. The animation is fast (0.12s spring with slight bounce) — snappy enough to feel responsive, soft enough to feel physical.

### Variants

| Variant | Face | Depth | Label | Use |
|---|---|---|---|---|
| `.primary` | Green `#58CC02` | `#46A302` | White | Main CTAs: "Start Review", "Save", "Continue" |
| `.secondary` | Blue `#1CB0F6` | `#1899D6` | White | Secondary actions: "Add Card", "Import" |
| `.accent` | Amber `#FF9F1C` | `#D4820F` | Dark text | Reward/streak actions: "Earn XP", "Claim" |
| `.destructive` | Coral `#FF4B4B` | `#CC3C3C` | White | Destructive actions: "Delete", "Remove" |
| `.purple` | Purple `#A855F7` | `#8A42CC` | White | Special actions: "Bonus Round", "Upgrade" |

### Sizes

| Size | Padding | Font | Depth | Radius | Use |
|---|---|---|---|---|---|
| `.small` | 8v / 16h | `caption` | 3pt | `md` (12) | Inline actions, card footers |
| `.medium` | 14v / 24h | `headline` | 4pt | `lg` (16) | Standard buttons, forms |
| `.large` | 18v / 28h | `headline` | 5pt | `xl` (20) | Hero CTAs, screen-bottom actions |

### States

- **Enabled** — full color, depth visible, label at full opacity.
- **Pressed** — face slides down to depth, fast spring animation.
- **Disabled** — 50% opacity, depth color becomes `AppColor.disabled`, no press response.
- **Loading** — label replaced by a spinner in the label color, button disabled.

### When to use which button

| Scenario | Button |
|---|---|
| Primary screen CTA (one per screen) | `RaisedButton`, `.primary`, `.large` |
| Confirming an action in a modal | `RaisedButton`, `.primary`, `.medium` |
| Secondary action alongside a primary | `GhostButton`, `.primary`, `.medium` |
| Cancel/dismiss | `GhostButton`, `.secondary` or plain text button |
| Destructive action (delete, remove) | `RaisedButton`, `.destructive` |
| Compact action in a card footer | `RaisedButton`, `.primary`, `.small` |
| Toolbar/navigation actions | `IconButton` |
| Close/dismiss a modal | `IconButton`, `.surface`, `.small` |

---

## Component catalog

### Cards

**ContentCard** — The standard container. Surface fill, optional 1pt border, optional shadow. Default is bordered with `.low` shadow. Use for deck cards, settings groups, stat panels, any boxed content.

**StatCard** — Compact metric display. Shows an `IconBadge`, label, large value, and optional trend indicator. Use for dashboard stats (XP, streak, retention, cards due).

**Modifier: `.cardStyle()`** — Applies the ContentCard treatment to any view without wrapping. Useful when you need card styling on an existing layout.

### Badges & pills

**Pill** — Capsule-shaped label for status, tags, and counts. Three styles:
- `.filled(variant)` — solid color, white text. For strong labels: "NEW", "PRO", "DUE".
- `.tinted(variant)` — subtle tinted background, colored text. For contextual labels: "12 XP", "6-day streak".
- `.muted` — neutral background, secondary text. For metadata: "3 Left", "Easy", "Hard".

Two sizes: `.small` for inline use, `.medium` (default) for standalone use.

**IconBadge** — Decorative (non-interactive) SF Symbol in a tinted circle. For list row leading icons, stat card icons, and decorative elements. Always use `IconBadge` instead of bare `Image(systemName:)` in list rows and cards — it provides visual weight and color consistency.

### Progress & motivation

**ProgressBar** — Animated capsule progress bar. Fill smoothly animates when the value changes. Styles: `.primary` (green), `.accent` (amber), `.secondary` (blue), `.custom(fill:track:)`. The height defaults to 12pt but can be adjusted. Use for daily XP progress, session progress, and retention visualization.

**LabeledProgress** — A `ProgressBar` with a title and value text above it. Use for "Daily Goal: 12.5 / 15 XP" type displays.

**StreakBadge** — Flame icon with the day count in an accent-tinted capsule. Two sizes: `.compact` for toolbars, `.standard` for the home screen. The flame uses a gradient from deep orange to amber — this is one of the few places a gradient is used on an icon, because the streak flame should feel alive.

**XPCounter** — Star icon with an animated numeric display. Uses `.contentTransition(.numericText)` so digits morph smoothly when the value changes. Three sizes: `.compact`, `.standard`, `.hero`. Always use `.monospacedDigit()`.

**XPGainPopup** — A floating "+1.0 XP" label that floats up and fades out. Use as an overlay on the review card when XP is earned. The popup should appear from the card's position and float upward — never from a static position.

### Lists & layout

**ListRow** — The standard list item. Optional `IconBadge` on the leading edge, title and subtitle in the middle, trailing content (pill, value text, chevron) on the right. Consistent horizontal spacing and vertical padding.

**TappableListRow** — A `ListRow` wrapped in a button with a chevron indicator and a subtle press highlight (recessed surface fill). Use for navigable items.

**AppDivider** — A 1pt line in `AppColor.border`. Supports optional indentation to align past the icon badge in list rows. Always indent dividers in icon-led lists so the divider starts at the text, not the icon.

**SectionHeader** — A `.title3` label with optional trailing content (pill, "See All" button). Use above every content section on scrollable screens.

### Inputs

**AppTextField** — Labeled text input with a leading icon slot, 1pt border that becomes a 2pt blue focus ring when active, a clear button, and an error state with a coral border and inline error message. Animations on focus and error transitions.

**AppToggle** — A labeled toggle with optional icon badge and subtitle. Uses a custom toggle style matching the design system (green capsule track, white circular thumb with subtle shadow). The toggle animates with a spring.

**AppSlider** — A labeled slider with an animated value display that uses `.contentTransition(.numericText)`. The slider track uses SwiftUI's native `Slider` tinted to the design system color.

### Overlays

**ModalCard** — Full-screen overlay with a dimmed backdrop and a centered card. Animates in with scale+fade (0.35s spring). Includes an optional close button (the `IconButton` "xmark" in the top right). The backdrop is tappable to dismiss. Use for achievements, confirmations, and detail popups.

**ToastView** — Slide-in notification banner from the top of the screen. Tinted background with a colored icon, message text, and close button. Auto-dismisses after 3 seconds. Three built-in styles: `.success` (green), `.error` (coral), `.info` (blue). Use for transient feedback: "Card saved", "Import complete", "Connection error".

**EmptyState** — Centered placeholder for empty screens. Large SF Symbol icon (48pt, light weight, tertiary color), title, subtitle, and optional `RaisedButton` CTA. Use whenever a list or section has no content: "No Decks Yet", "All Caught Up", "No Cards Due".

### Loading

**`.shimmer()`** — An animated gradient sweep modifier for loading states. A translucent white band slides left-to-right in a 1.2s loop. Apply to any view that's loading.

**SkeletonBlock** — Pre-built rounded rectangle with shimmer applied. Use to build skeleton screens: a few `SkeletonBlock` elements in a `VStack` matching the expected content layout.

### Backgrounds

**AppBackground** — Themed gradient backgrounds for screens. The gradient flows from a tinted top to the standard background at the bottom. Styles:
- `.standard` — flat background color (default for most screens).
- `.celebration` — green tint at top. Use for streak milestones, session completion.
- `.review` — blue tint at top. Use for the review session.
- `.reward` — amber tint at top. Use for XP/reward screens.
- `.alert` — coral tint at top. Use for error/warning screens.
- `.plain` — flat surface color, no gradient.

**GlowRing** — A soft radial glow behind icons and illustrations. Creates depth and visual interest in hero areas (celebration screens, empty states with illustrations).

---

## Animation & interaction

### Timing

| Context | Duration | Easing | Notes |
|---|---|---|---|
| Button press/release | 0.12s | Spring (bounce: 0.15) | Must feel instant |
| Ghost button press | 0.10s | Ease out | Scale to 0.97 |
| Icon button press | 0.10s | Ease out | Scale to 0.88, opacity to 0.7 |
| Toast entrance | 0.40s | Spring (bounce: 0.2) | Slide from top |
| Toast exit | 0.20s | Ease in | Faster than entrance |
| Modal entrance | 0.35s | Spring (bounce: 0.2) | Scale from 0.9 + fade |
| Modal exit | 0.20s | Ease in | Faster than entrance |
| Progress bar fill | 0.40s | Spring (bounce: 0.15) | Smooth, satisfying |
| Focus ring transition | 0.15s | Ease out | Border change |
| XP gain popup | 0.60s up, 0.80s fade | Spring + ease out | Float up, then fade |
| Bounce effect | 0.20s up, 0.20s settle | Spring (bounce: 0.5, then 0.3) | Scale to 1.15, then 1.0 |

### Principles

1. **Entrances are slower than exits.** Something appearing should build anticipation (0.3–0.4s). Something disappearing should get out of the way (0.15–0.2s).
2. **Springs, not linear.** Almost every animation uses a spring curve. Linear animations feel mechanical. Springs feel physical.
3. **Buttons respond immediately.** The press animation must start on the frame the touch is recognized. If there's a perceptible delay between finger-down and visual response, the button feels broken.
4. **Celebration animations are earned.** The bounce effect, XP popup, and glow ring are for correct answers, milestones, and achievements. Never use them for neutral or negative events.
5. **Loading states animate continuously.** The shimmer effect loops forever because it tells the user "I'm working on it." A static loading state looks frozen.
6. **The review session has no transitions.** Cards don't slide, flip, or animate between each other. The next card appears instantly. Animation in the review loop should be limited to input feedback (correct/incorrect flash, XP popup) — never to navigation between cards. Speed is sacred.

### Haptics

Use `sensoryFeedback` for:
- **`.impact(.soft, intensity: 0.4)`** — button presses.
- **`.impact(.medium)`** — correct answer confirmation.
- **`.notification(.success)`** — streak milestone, goal completion.
- **`.notification(.error)`** — wrong answer (subtle, not punitive).
- **`.selection`** — toggle changes, slider detents.

Never use haptics for passive events (toasts appearing, screens loading, numbers updating). Haptics mark user-initiated moments.

---

## Interaction feel by screen

### Home screen

**Mood:** Warm, encouraging, forward-looking.

The home screen is the emotional anchor. It should answer three questions within one second of appearing: *How am I doing? What should I do? How far have I come?*

- **Top:** Greeting + streak badge. The streak is always visible, always warm (amber tint). If the streak is zero or the user is new, show encouragement text, not an empty badge.
- **Middle:** Daily goal progress as a `LabeledProgress` bar. The bar should always be visible, even at 0%. A filled bar should feel satisfying. The value text updates with the accent color.
- **Bottom:** Deck list with `TappableListRow` items. Each deck has an `IconBadge`, name, due count pill. The primary CTA is "Start Review" as a large raised button pinned to the bottom.

The home screen uses the `.standard` background. If the user just completed a streak milestone, use `.celebration` briefly (one visit, then revert).

### Review session

**Mood:** Focused, fast, flow state.

The review session is stripped to essentials. No tab bar, no navigation stack chrome, no settings access. A minimal top bar (close button, progress bar, XP counter) and the card content filling the remaining space.

- **Card prompt** appears instantly. No entrance animation.
- **Input area** is sized generously. For handwrite mode, the PencilKit canvas fills the bottom half. For type mode, the keyboard should auto-appear. For speak mode, a large microphone indicator.
- **Feedback** is immediate and binary: the card background flashes green (correct) or coral (incorrect) for ~400ms, the grade text appears, and the XP popup floats up. Then the next card appears immediately.
- **Progress bar** at the top fills as cards are completed. It uses `.secondary` (blue) style — blue because the session is in-progress, not yet successful.
- **XP counter** in the top-right updates live with `.contentTransition(.numericText)`.

When the session ends: transition to a results screen with the `.celebration` background (if the goal was met) or `.standard` (if not). Show total XP earned as a hero counter, cards reviewed, and accuracy. One large "Done" button.

### Deck detail

**Mood:** Organized, informative, inviting.

The deck detail shows everything about a deck: entries, cards, stats, and the entry point to review.

- **Header section:** Deck name (`.title`), description (`.callout`), and key stats as `InlineStat` items (due count, total cards, retention).
- **Content section:** Entry list with `ListRow` items. Each entry shows the primary field (word, problem) and a due-status pill.
- **Bottom CTA:** "Review Now" as a large raised button with the due count in the label: "Review 12 Cards". If no cards are due, show "All Caught Up" as an `EmptyState`.

### Settings / preferences

**Mood:** Calm, structured, trustworthy.

Settings use `ContentCard` containers with `AppToggle`, `AppSlider`, and `TappableListRow` items inside. Group related settings in cards with `SectionHeader` labels above.

- Toggles for binary preferences (auto-play audio, handwriting mode).
- Sliders for numeric values (daily goal, session length).
- Tappable rows for drill-down settings (account, about, licenses).

Use dividers between items within a card. Indent them past the icon to match Duolingo and iOS system settings.

### Streak calendar

**Mood:** Reflective, motivational, honest.

A weekly calendar grid showing day types:
- **Goal day (met):** Primary green filled circle.
- **Goal day (missed):** Coral outline circle.
- **Freeze day:** Blue filled circle with a snowflake icon.
- **Future goal day:** Subtle bordered circle.
- **Today:** Slightly larger, with an accent ring or pulse.

Below the calendar: current streak as a large `StreakBadge`, longest streak as secondary text, and a "Set Freeze Day" ghost button.

### Achievement / milestone modal

**Mood:** Celebratory, brief, earned.

A `ModalCard` with:
- Large icon (trophy, flame, star) inside a `GlowRing`.
- Title in `.title` font: "7-Day Streak!", "100 XP Today!".
- Supporting text in `.body`.
- One raised button to dismiss: "Keep Going", "Awesome!", or similar.

The modal enters with the scale+fade animation. The icon may use `.symbolEffect(.bounce)` once. The whole interaction should take under 3 seconds — the user should be back in the app quickly. Celebrations that overstay their welcome become interruptions.

### Error states

**Mood:** Honest, helpful, non-punitive.

Errors use coral for emphasis but never alarm. A wrong answer is feedback, not failure. The language should be constructive: "Not quite — the answer is..." not "WRONG!". A `Toast` with `.error` style for transient errors. An `EmptyState` with a helpful message for structural errors (no network, no data).

---

## Rules for building new screens

1. **Start with the background.** Every screen needs `AppBackground` or `AppColor.background` filling the safe area. Never leave the system background visible.

2. **Use `screenPadding` for all horizontal insets.** Content touches the screen edge only in full-bleed images and the review card canvas.

3. **One primary CTA per screen.** A large raised button, usually pinned to the bottom. If the screen has two equally important actions, use a raised primary and a ghost secondary side by side.

4. **Section headers above every group.** Use `SectionHeader` to label content groups. Omitting headers makes screens feel like undifferentiated lists.

5. **Cards for grouped content.** Any time there are 2+ related items, wrap them in a `ContentCard`. Don't let bare text and icons float on the background.

6. **Consistent list patterns.** Use `ListRow` for data lists, `TappableListRow` for navigation lists. Always include `IconBadge` for visual anchoring. Always use `AppDivider(indented: true)` between rows.

7. **Loading states are designed, not empty.** While data loads, show `SkeletonBlock` placeholders matching the expected layout. Never show a blank screen with a centered spinner.

8. **Empty states are inviting.** Use `EmptyState` with a friendly message and a CTA when possible. "No decks yet" → "Create your first deck." Never show just "No data" or an empty list.

9. **Toasts for transient feedback. Modals for milestones.** Don't use a modal when a toast will do. Don't use a toast when the event deserves a moment of recognition.

10. **Test in both appearances.** Every screen must look correct in light and dark mode. The adaptive color system handles most of this, but custom layouts (gradients, overlays) need manual verification.

---

## Don'ts

- **Don't add new colors.** If a screen needs a color that doesn't exist in `AppColor`, the screen's design is wrong — not the color system. Exceptions require consensus and a new token.
- **Don't mix button styles in the same context.** A `RaisedButton` and a system `Button` next to each other looks broken. Pick one style per action group.
- **Don't animate everything.** Animation is seasoning, not the main dish. If removing an animation doesn't degrade the experience, remove it.
- **Don't use SF Symbols without `IconBadge` or `IconButton` in lists and cards.** Bare icons lack the visual weight and color consistency of the badge treatment.
- **Don't use pure black or pure white.** The palette is warm — `#000000` and `#FFFFFF` break the warmth. Use `textPrimary` and `surface`.
- **Don't fight the spacing system.** If the spacing scale doesn't produce the right layout, the layout structure is wrong — not the scale.
- **Don't use opacity to create colors.** `AppColor.primary.opacity(0.12)` for a tint is fragile — it changes with the base color and doesn't adapt to dark mode. Use the pre-defined `.primaryTint` instead.
- **Don't put navigation in modals.** Modals are for single-action moments (confirm, celebrate, alert). If the user needs to navigate within a modal, it should be a pushed screen instead.

---

## Implementation reference

All code lives in `packages/swift/Sources/SharedUI/`. Every file is in the same SPM module and can reference all other types directly.

| File | Contents |
|---|---|
| `AppColor.swift` | Color palette, hex initializer, adaptive color helper |
| `AppFont.swift` | Type scale |
| `AppSpacing.swift` | Spacing scale and layout constants |
| `AppElevation.swift` | `AppRadius`, `AppShadow`, `.appShadow()`, `.appBorder()` |
| `RaisedButton.swift` | `RaisedButton`, `ButtonVariant`, `ButtonSize`, `TextButtonLabel` |
| `GhostButton.swift` | `GhostButton` |
| `IconButton.swift` | `IconButton`, `IconButtonVariant`, `IconButtonSize`, `IconBadge` |
| `ContentCard.swift` | `ContentCard`, `.cardStyle()` modifier |
| `Pill.swift` | `Pill`, `PillStyle`, `PillSize` |
| `StatCard.swift` | `StatCard`, `Trend`, `InlineStat` |
| `ProgressBar.swift` | `ProgressBar`, `ProgressBarStyle`, `LabeledProgress` |
| `StreakBadge.swift` | `StreakBadge` |
| `XPCounter.swift` | `XPCounter`, `XPGainPopup` |
| `Toast.swift` | `ToastView`, `ToastData`, `ToastStyle`, `.toast()` modifier |
| `AppTextField.swift` | `AppTextField` |
| `AppToggle.swift` | `AppToggle`, `AppToggleStyle` |
| `AppSlider.swift` | `AppSlider` |
| `ListRow.swift` | `ListRow`, `TappableListRow`, `AppDivider` |
| `SectionHeader.swift` | `SectionHeader` |
| `EmptyState.swift` | `EmptyState` |
| `ModalCard.swift` | `ModalCard`, `.modalCard()` modifier |
| `PressEffect.swift` | `.pressEffect()`, `.bounceEffect()` |
| `ShimmerEffect.swift` | `.shimmer()`, `SkeletonBlock` |
| `AppBackground.swift` | `AppBackground`, `AppBackgroundStyle`, `GlowRing` |

Every component includes `#Preview` blocks. Open any file in Xcode and use the canvas to see all variants and states.
