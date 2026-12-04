# One Word at a Time — Design Specification ("Tide")

Version 1.0 · 2026-12-04 · Companion to `ONE_WORD_AT_A_TIME_REQUIREMENTS.md`

Live design canvas (all screens, animated, clickable): https://claude.ai/artifact/NhVZabo8q89ho95G9xpGDd

This document tells the developer how to build what the canvas shows. Where it and the requirements
document disagree on **look**, this document wins. On **behaviour**, the requirements document wins.

---

## 1. The idea

**The screen is water.** Aqua Splash is the sea, Foam is the page, Abyss is the ink.

1. **Progress is a tide.** In the reader, water rises from the bottom of the screen as you read and
   touches the word exactly when the text ends. There is no other progress chrome while playing
   except a 4 pt line.
2. **Every word hangs on a plumb line.** One letter of each word (the pivot) is coral and sits at a
   fixed point between two small ticks. The eye never moves.
3. **Speed is current, words are droplets.** Horizontal swipes change the speed and the waves run
   faster. Vertical swipes add or remove droplets (words on screen, 1–5).

Voice: calm, literary, brief. Headlines are set in a serif with the **last word in italics**.

## 2. Colour

Brand colour: **PANTONE 14-4812 TCX Aqua Splash**, screen value `#85CED1`. Pantone's screen values are
approximations of a dyed-cotton swatch; check against a physical chip if the colour is ever printed.

| Token | Light | Dark | Sepia | Use |
|---|---|---|---|---|
| background | `#F3FBFB` Foam | `#06191E` Trench | `#F5ECDD` Shore | Page ground |
| surface | `#FFFFFF` | `#0B2A31` | `#FBF6EC` | Cards, sheets |
| surfaceElevated | `#DDF1F2` Mist | `#103940` | `#EADFCB` | Round buttons, tracks |
| tint | `#BFE6E8` Shallows | `#14505A` | `#BFE6E8` | Tiles, wave crest |
| water | `#85CED1` Aqua Splash | `#14505A` | `#85CED1` | Tide, hero blocks |
| waterDeep | `#6DC0C4` Lagoon | `#0B333B` | `#6DC0C4` | Second wave |
| primaryText | `#082830` Abyss | `#F3FBFB` | `#2A2118` | All text, primary buttons |
| secondaryText | `#3F5F66` Slate | `#A9C7CB` | `#5E5142` | Metadata |
| accentText | `#1C6F76` Deep | `#85CED1` | `#1C6F76` | Eyebrows, values |
| pivot | `#D93A1E` Koi | `#FF7A5C` | `#C2371C` | Pivot letter and speed marker only |
| danger | `#B3261E` | `#FF8A80` | `#B3261E` | Destructive text |

Rules that keep it accessible:

- **Never put white or Foam text on Aqua Splash** (1.8:1). Text on aqua is always Abyss (8.7:1).
- Slate is for light surfaces only; on aqua use Abyss.
- Koi is for the large pivot letter and one graphic marker. Never for body text.
- Progress and state are never colour-only: every tide has a number or label next to it.

## 3. Type

| Style | Font | Size / line | Weight |
|---|---|---|---|
| Reader word S / M / L | Fraunces | 40 / 50 / 62 | Medium 500 |
| Reader group (2–5 words) | Fraunces | 40 / 48, centred, max 3 lines | Medium |
| Display XL | Fraunces | 56 / 54, −3% | Regular |
| Display L (screen titles) | Fraunces | 38 / 42, −2% | Regular |
| Section | Fraunces | 24 / 28 | Medium |
| Preview paragraph | Fraunces | 18 / 28 | Regular |
| Button | SF Pro | 17 | Semibold |
| Body | SF Pro | 16 / 24 | Regular |
| Label | SF Pro | 15 | Semibold |
| Meta | SF Pro | 13 / 19 | Regular |
| Eyebrow | SF Pro | 12, +16%, uppercase | Semibold |

Fraunces is open source (SIL OFL): bundle the variable font and list it in Acknowledgements. If you
prefer zero bundled fonts, use the system serif (New York); the layouts hold. The canvas shows Inter
where the app uses SF Pro. All UI text scales with Dynamic Type; the reader word uses its own S/M/L.

## 4. Shape, space, elevation

- Spacing 4 · 8 · 12 · 16 · 24 · 32. Screen margin 24.
- Radius: 18 controls, 24 cards, 32 hero, 36 sheet top, full pill for buttons.
- Touch targets 44 minimum. Primary button 58 high, full width, Abyss with Foam text.
- Shadows only on white cards (`0 2 10, 6% Abyss`) and floating elements (`0 12 28, 30% Abyss`).
- **Tab bar:** a floating Abyss pill, 64 high, 34 above the bottom edge. The active tab expands into an
  aqua capsule with icon + label; inactive tabs are icon-only (with accessibility labels). Build it as
  a custom view over a `TabView` with a hidden system bar. It hides in the reader.

## 5. Screens

Names match the canvas artboards and the requirements sections.

| Canvas board | Req. | Notes for build |
|---|---|---|
| S00 Welcome | S00 | Full aqua. Foam "pool" circle cycles the app name one word at a time with pivot. Two waves drift at different speeds. `splash_drop` plays before this screen. |
| S00 How it works | S00, S08 | Three cards. Card 3 uses `swipe_hint`. Reused from Settings → How it works, with the WPM/limit/privacy paragraphs from S08 added below. |
| S01 Discover | S01 | Continue card only when progress exists. Hero card uses `wave_loop`. Genre tiles: name, count, large italic initial as the symbol. Search opens a standard `.searchable` field; empty result uses `paper_boat` + "No matches yet. Try another word." |
| S02 Category | S02 | Aqua header with oversized italic initial and a wave edge. Numbered rows. Row states: progress bar + %, "Read" with check, bookmark glyph. |
| S03 Content detail | S03 | Three stat tiles; the third (aqua) appears only when started. Preview fades out at the bottom. Bookmark uses `bookmark_splash`. "Read from beginning" only when progress > 0, with confirmation. |
| S06 Reader — live | S06 | Working prototype: play, pause, skip, speed, words. This is the paused state with controls. |
| S06 Reader — playing | S06 | What the user sees while reading: word, plumb line, tide, 4 pt progress line. Nothing else. |
| S06 Swipe ↔ speed | S06 | Transient overlay during a horizontal drag. The current word dims to 20%. Waves speed up live. |
| S06 Swipe ↕ words | S06 | Droplet rail on the right edge during a vertical drag; fades 800 ms after release. |
| S06 Make it yours | S06 | Sheet, 36 radius, medium-large detent. Changes apply live behind the sheet. |
| S06 Completion | S06 | The tide floods the screen (`tide_complete`), foam sun rises. Elapsed time only if tracked reliably. |
| S04 My Library | S04 | Segmented filter. Each card has a vertical tide capsule as its progress. Swipe actions: Rename, Edit, Delete. |
| S04 Library — empty | S04 | `paper_boat`. |
| S05 Add / edit text | S05 | Counter bar fills like a tide; turns Koi and shows a message from 18,000. Never truncate silently. |
| S07 Settings | S07 | Includes "Swipe left means: Faster / Slower" as allowed by the requirements. |
| Reader themes | — | Light, Dark, Sepia. |
| App icon | 2.3 | "The pebble". Sources in `/icon`. |

**States not drawn as boards** (S09) all use one pattern: a centred illustration slot (`paper_boat` or
none), a Display L headline, one line of body, one primary button. Alerts and destructive
confirmations use native system alerts and confirmation dialogs with the requirements' wording.

## 6. The reader in detail

- **Pivot rule:** pivot index = 0, 1, 2, 3 for words of 1, 2–5, 6–9, 10+ characters (count Swift
  `Character`s). Punctuation counts as part of the word.
- **Position:** pivot letter centre at 39% of the width; word baseline centre at 34% of the height.
  Ticks: 2 × 26 pt, 12 pt above and below the line box. The word does not animate in or out.
- **Groups of 2–5 words:** no pivot and no ticks; the phrase is centred on the same focal line at
  40 / 48, wrapping to at most three lines.
- **Tide:** surface Y = height × (0.92 − 0.50 × progress), where progress = completed words ÷ total.
  It moves once per group with the `tideRise` spring. The crest is `wave_loop`; playback speed is
  WPM ÷ 250, clamped to 0.5–2.5.
- **Controls** (paused or after a tap): Done and Adjust reading at the top; skip back, play/pause
  (84 pt, `play_pause`), skip forward; speed stepper and words pill; Restart. Fade 250 ms, auto-hide
  after 3 s of playback, never while paused or while VoiceOver is running.
- **Tap:** anywhere in the middle toggles play/pause and plays `ripple_tap` at the touch point.
- **Horizontal swipe:** every 28 pt of travel = one 25 WPM step, with a selection haptic per step.
  Start at least 24 pt from the left edge so the system back gesture still works.
- **Vertical swipe:** every 44 pt = one word more or fewer, with a selection haptic. Applies from the
  next group.
- **Completion:** hold the last group for its full duration plus 400 ms, then run `tide_complete`.

## 7. Motion and Lottie

Files are in `/lottie` (60 fps, vector only, no images, no expressions). Open `lottie/preview.html`
to watch them. Use **lottie-ios 4.x** via Swift Package Manager; this is the one third-party
dependency the design asks for, so record it in the requirements' dependency list.

| File | Size | Frames | Playback | Where |
|---|---|---|---|---|
| `splash_drop.json` | 400² | 96 | once | Cold launch, on aqua. Markers `impact` (24), `mark_settled` (58). |
| `wave_loop.json` | 400×120 | 240 | loop | Tide crest, hero card, category header. Stretch to width, tile-safe. |
| `play_pause.json` | 120² | 19 | 0→18 and back | Reader play button. Drive by state. |
| `ripple_tap.json` | 200² | 30 | once | Reader tap. |
| `swipe_hint.json` | 300² | 180 | loop | How it works; first reader session. Markers per axis. |
| `bookmark_splash.json` | 120² | 36 | once | Bookmark on. Set progress to 0 for off. |
| `paper_boat.json` | 300×220 | 240 | loop | Empty library, empty search. |
| `tide_complete.json` | 400² | 180 | 0–120 once, loop 120–180 | Completion. Marker `haptic_success` (36). |

Colours are baked for the light theme. For dark and sepia, recolour with `ColorValueProvider`
keypaths (`**.Fill.Color`, `**.Stroke.Color`) using the palette above, or ask for themed exports.

Other motion: word change instant; tide spring (response 0.6, damping 0.85); controls 250 ms
ease-out; sheets spring (0.45, 0.9); button press scale 0.96 in 120 ms.

**Reduce Motion:** waves stop on a still frame, the tide steps without a spring, looping Lotties show
their last frame, one-shot Lotties jump to their end frame.

**Haptics:** selection on each speed/word step; light impact on pause; success on completion. None
per word.

## 8. Accessibility

- Every gesture has a visible control twin (stepper, pill, sheet slider).
- VoiceOver: the word area is one button, "Pause" / "Play"; values read "250 words per minute",
  "3 words on screen". Tides, waves and Lotties are hidden from accessibility.
- All text meets 4.5:1 (3:1 for the large reader word and pivot letter) in all three themes.
- At the largest Dynamic Type sizes the tab bar labels drop and cards stack their trailing status
  under the title.

## 9. Where this departs from the requirements document

| Requirement | Design decision | Why |
|---|---|---|
| Ink/warm-tan palette (§2.2) | Aqua Splash system above | Owner direction. |
| "Apple frameworks only" (§9.1) | Adds lottie-ios | Owner asked for Lottie animation. |
| Standard tab bar (§3) | Floating pill tab bar | Signature look; same three destinations. |
| Thin progress bar only (S06) | Tide + thin bar | The tide is the product's identity. |
| Icon: "W" or cursor motif (§2.3) | "The pebble" | Reads at 40 pt and tells the product story. |

## 10. Open items for the owner

1. Approve Fraunces (bundle) or choose the system serif.
2. Approve adding lottie-ios, or ask for the eight animations to be rebuilt natively in SwiftUI.
3. Dark/sepia Lottie colour: runtime recolour or separate exports.
4. The sample texts on the canvas are placeholders written for the mock-ups; the 36 final pieces are
   still to be authored per the requirements.
