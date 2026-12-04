# ONE WORD AT A TIME
## Product Requirements, UX Blueprint, Engineering Specification & TestFlight Delivery Runbook

**Document version:** 1.0  
**Prepared:** 2026-12-04  
**Product:** One Word at a Time  
**Platform:** iPhone / iOS  
**Delivery environment:** Windows development + GitHub repository + GitHub Actions macOS runners  
**Target release:** A genuinely installable, signed **TestFlight beta**, not merely source code, a screenshot, or an unsigned IPA.  
**Status:** Implementation-ready specification; values marked `OWNER ACTION REQUIRED` require the developer-account owner.

---

# 0. MANDATE TO THE IMPLEMENTING AGENT

You are the end-to-end engineering and product implementation agent. Build a beautiful, fast, stable **native iOS reading app** with the exact functionality and experience described in this document. Do not stop after making a scaffold, mock UI, pseudo-code, a web prototype, or a passing unit-test suite. Produce a complete Xcode project, working reading engine, built-in literary library, local import/storage, polished UI, automated tests, CI/CD workflows, and an App Store Connect/TestFlight upload pipeline. Verify each milestone with evidence. Do not claim that a build is on TestFlight without an App Store Connect build record.

**Working principles:**
1. Implement the whole agreed v1 scope, not a feature-bloated alternative.
2. Prefer native SwiftUI and Apple system frameworks, with minimal external dependencies.
3. Development can be authored on Windows, but **iOS compilation, simulator execution, archiving, and signing require macOS/Xcode**. Use GitHub-hosted macOS runners (or an owner-provided Mac when needed).
4. Work autonomously where safe. Document and request only genuine external blockers: Apple account access, signing credentials, bundle identifier, privacy-policy URL, or permissions to ship.
5. Never commit signing identities, `.p8` API keys, `.p12` certificates, provisioning profiles, or passwords to source control.
6. Every UI action must work. No dead controls, mocked persistence, or placeholder screens in the TestFlight candidate.
7. Use original text or verified public-domain/licensed text only; record provenance. No copyrighted third-party text without appropriate permission.
8. Treat published GitHub Actions and Apple workflows as changing operational dependencies: recheck commands, supported Xcode versions and App Store Connect requirements at implementation time.
9. Keep an implementation log in `docs/IMPLEMENTATION_STATUS.md` and a traceable acceptance checklist.
10. If an external dependency prevents the final upload, still deliver the verified working Xcode project, macOS CI evidence, archive/export logs where possible, and a precise owner unblock checklist. Never fabricate completion.

## Definition of done

Release is considered **TestFlight-ready** only when ALL are true:
- Source and generated/committed Xcode project compile cleanly in GitHub Actions on a supported macOS/Xcode image.
- All required app flows operate on iOS simulator; tests pass and no critical accessibility/UX failures remain.
- A valid signed `.ipa` is exported using the owner's Apple Developer team, approved bundle ID, distribution certificate and App Store provisioning profile.
- The `.ipa` is uploaded successfully to App Store Connect; a distinct build number is visible and Apple processing succeeds.
- App Privacy, export compliance, beta metadata and tester group setup are completed as applicable.
- At least one real tester can install and launch it through Apple's TestFlight app.
- README documents building, testing, release, ownership decisions and any remaining known issues.

---

# 1. PRODUCT VISION AND BOUNDARIES

**Elevator pitch:** *Read anything. At your own pace. One word at a time.*

A quiet, premium-feeling reading app that displays text in small, timed groups to help users read with fewer visual distractions. Users can read from a curated offline collection of stories, poetry, fables and more, or add their own text up to 20,000 characters. The reader offers direct control over **speed (words per minute)** and **words displayed at once (1–5)**, preferably through intuitive swipe gestures and accessible slider alternatives. No account is necessary.

**Primary use cases:**
- Relax and read a short poem or story without scanning a page.
- Try a different pace to improve focus or experience rapid serial visual presentation (RSVP).
- Paste notes, short essays, articles, speeches or study materials and read them in the same format.
- Resume previously saved or interrupted reading sessions.

**V1 must not include:** AI text generation, chatbot, audio narration/TTS, subscriptions, purchases, ads, social feeds, cloud accounts, server sync, analytics SDKs, push notifications, tracking, PDF parsing, EPUB parsing, Android, iPad-specific interface, widgets, reading-speed improvement claims, or unnecessary gamification. Do not silently add these. iPad compatibility can be enabled only if its layout is tested.

**Target user:** A person who wants an enjoyable, low-friction reading experience; no technical knowledge assumed. English-first UI and content; architecture must be ready for future localization.

**Brand voice:** Calm, tasteful, human, literary, concise. Not academic, overexcited, cluttered, or productivity-guru-like.

---

# 2. UX NORTH STAR / VISUAL DESIGN SYSTEM

## 2.1 Design language

The app should feel like a blend of a beautifully typeset pocket book and a thoughtfully crafted modern iOS player. Minimal, editorial, warm, confident, with clear hierarchy and generous whitespace. Avoid gimmicky gradients, excessive cards, robotic iconography, overwhelming settings, and arbitrary glass effects.

**Proposed app display name:** `One Word at a Time` (verify the on-device icon-label truncation; abbreviated display name `One Word` is acceptable only if necessary).  
**Proposed internal app identifier:** `OneWordAtATime`  
**Proposed bundle ID:** `com.<owner-or-studio>.onewordatatime` — **OWNER ACTION REQUIRED; do not assume availability**.  
**Proposed version/build:** `1.0.0` / CI-incremented integer build number.

## 2.2 Color and typography

Use semantic dynamic colors, providing dark and light palettes. Suggested tokens (fine-tune after simulator screenshots):

| Token | Dark | Light | Role |
|---|---|---|---|
| `background` | `#111217` | `#FAF8F3` | App canvas |
| `surface` | `#1B1D25` | `#FFFFFF` | Cards/sheets |
| `surfaceElevated` | `#242631` | `#F0EDE7` | Controls |
| `primaryText` | `#F5F2ED` | `#202127` | Text |
| `secondaryText` | `#AAAAB4` | `#666875` | Metadata |
| `accent` | `#D6B38D` | `#825B38` | Highlights/slider |
| `border` | `#343642` | `#E5E0D9` | Subtle separators |
| `danger` | semantic red | semantic red | Destructive action |

- **Reader typography:** Native readable rounded/system or serif-inspired text with excellent optical centering. Prototype using system `.serif` and a sans-serif alternative; default to the one that looks best on actual screenshots. Use dynamic type where practical, and a dedicated in-reader font-size override.
- **General UI:** SF Pro/system font, accessible weights, SF Symbols.
- Spacing scale: 4 / 8 / 12 / 16 / 24 / 32 pt; horizontal screen margins about 20–24 pt.
- Minimum touch targets 44×44 pt; sufficient text contrast; use safe areas.
- Corners generally 14–22 pt, with restrained shadow in light mode. Subtle 150–250 ms transitions; respect Reduce Motion.
- Reader remains a clean dark/sepia/light canvas without visual noise.
- Prefer native sheets, navigation stacks, context menus, haptics only at meaningful milestones.

## 2.3 App icon and assets

Create a professional original app icon, not a stock illustration. Direction: a single elegant oversized typographic **W**, or a horizontal text-cursor / one-word motif against a deep ink color with warm accent. Make it identifiable at tiny sizes. Supply required App Icon asset catalog resources using correct current Xcode formats, no rounded-corner baking. Prepare initial launch/splash experience using the same palette. No unlicensed font or art assets.

## 2.4 Motion and tactile feel

- Navigate smoothly, no abrupt layout jumping or text flicker.
- The active word group stays at a **fixed visual focal point**, preferably slightly above the exact vertical center to account for controls/visual balance; prevent word-length-based reflow.
- Reader transitions may be instant or a very subtle opacity adjustment only if it never harms reading at high WPM; avoid sliding words or elaborate animations.
- Show a short haptic when selecting 1–5 words or completing a text, but avoid haptic feedback on every word.
- Buttons have subtle pressed states and clear disabled states.

---

# 3. INFORMATION ARCHITECTURE

Three primary tab destinations:
1. **Discover** — Browse and begin the built-in content.
2. **My Library** — User-added texts and saved items/progress.
3. **Settings** — Reader defaults, theme, privacy, help and about.

The **Reader** is a visually immersive full-screen destination presented above tab navigation. Built-in content detail screens and editable custom-text screens are within NavigationStack flows. Use stable deep-link-ready route IDs internally; actual universal links are not needed in v1.

**Navigation rules:** Preserve tab selection, scroll position when reasonable, and reader state. Native swipe-back where not conflicting with the reader's deliberate horizontal-speed gesture. Show a clearly visible `Done` / back control in reader overlays. Avoid surprising modal stacking and hidden-only navigation.

---

# 4. COMPLETE SCREEN-BY-SCREEN DESIGN

## S00 — First launch / welcome (one-time, skippable)

**Goal:** Convey the concept in under 10 seconds, with no signup.

- Clean app mark, display name, large headline: **“A new way to lose yourself in words.”**
- Supporting line: **“Stories, poems, or your own text. One word—or a few—at a time.”**
- A tiny animated preview cycling through a sample sentence (respect Reduce Motion).
- Primary CTA **“Start reading”**, secondary **“How it works”**.
- “How it works” presents three concise illustrated steps: Choose text → Press play → Swipe to set your pace. Close returns to welcome.
- First launch initializes default settings and curated content seed; on CTA enter Discover. Save completion locally. No permission prompts.

## S01 — Discover (primary home)

**Top:** small eyebrow `ONE WORD AT A TIME`; title **“What will you read today?”** and a search icon/field. In a compact header show a quiet `Continue reading` card only when progress exists.

**Content:**
- Featured horizontal hero card: editorial typography, subtle color block/illustration, title, author or “Original”, reading time, category, CTA **“Read now”**.
- Horizontal **“A little something”** selection (3–5 curated pieces) that can rotate deterministically locally; no remote fetching.
- Heading **“Explore by genre”** with a clean 2-column category grid of 12 categories. Each tile has name, small symbol, number of pieces and restrained color variation.
- **“All reads”** vertically scrollable list with title, category, approximate length, and saved/completed indicator.
- Search across title, category, author and full content; debounce on-device; empty state **“No matches yet. Try another word.”**
- Optional content sorting in a simple menu: Featured, Shortest first, Alphabetical.

**Tap genre** → S02. **Tap content** → S03. **Tap Continue** → S06 Reader resuming at stored index with paused default. Bottom tab bar always available on discovery routes.

## S02 — Category listing

- Large genre heading, 1–2 line literary description, total pieces.
- Rows/cards showing title, author/attribution, approximate minutes at user's configured WPM, word count, reading progress if any.
- Optional `Sort` button, simple navigation back to Discover.
- Empty category should never occur in production seed. Category-specific empty design is needed for defensive robustness.

## S03 — Content detail

- Back button, title, category pill, author/source, approx reading time and word count.
- Tasteful preview: first 250–500 characters with line breaks as a regular paragraph (not word-by-word).
- Short optional context/description. Source/credit/licensing info accessible under `About this text` (especially for classic licensed/public-domain text).
- Prominent **“Start reading”** or **“Continue reading”** CTA; progress indicator if started.
- Secondary `Read from beginning` when progress >0; confirm only if it would replace an existing position.
- Built-in text can be bookmarked; bookmark toggles instantly and persists.
- Do not require content to load from network.

## S04 — My Library

- Header **“Your library”** and `+ Add text` prominent button.
- Segmented filter: **My texts / Saved / In progress**. `My texts` shows all imported/created texts; `Saved` built-in bookmarks; `In progress` shows both types with partial progress.
- Each custom item displays name, small preview, word count, estimated reading time, last opened, progress.
- Swipe/context actions: Open, Rename/Edit, Duplicate (optional, nice-to-have), Share/Export text (nice-to-have), Delete. Deleting requires confirmation.
- Search personal texts by title and content.
- Empty state with icon and text: **“Your words live here.”** / **“Paste something worth reading, then make it yours.”** CTA **“Add your first text”**.
- Ensure any custom text is never uploaded remotely.

## S05 — Add/Edit text

**Fields:**
- Title (required after trimming, max 100 characters; auto-suggest `Untitled text` only if user explicitly saves without title).
- Text content (required, maximum **20,000 user-perceived Unicode characters**; enforce consistently using Swift Character/grapheme-cluster semantics, not UTF-8 bytes).
- Optional source label or note (max 200 chars; not needed in main screen; may be omitted to stay simple).

**Editor design:**
- Accessible multiline `TextEditor`, clear placeholder, adequate height, native scrolling and keyboard avoidance.
- Live counter: `1,452 / 20,000 characters`; do not overflow/clip, show warning near limit.
- `Paste` affordance (native paste support), optional **“Import .txt”** via `fileImporter` with appropriate UTType and security-scoped access handling.
- **Plain UTF-8 text** import is mandatory; detect/handle UTF-8 BOM, normalized line endings, reject unsupported/binary files with friendly message. Additional encodings optional and must be documented.
- `Save` and `Save & Read` buttons; disable when invalid; show helpful validation.
- Editing must preserve progress only if token sequence has not changed; when content changes, reset to start by default after appropriate notice. Never reuse stale token indices for modified text. Renaming alone preserves progress.
- If user leaves with unsaved edits, present `Discard / Keep editing / Save` decision.
- If importing >20,000 characters, **do not silently truncate**. Show the limit and allow the user to shorten the content in the editor (or cancel).
- Text may include paragraphs, punctuation, em-dashes, apostrophes, accented scripts, emoji and newline. Display safely; no HTML/Markdown interpretation of user content.
- Imported files are copied as plain text into app-managed storage; app must not rely on the external URL remaining accessible.

## S06 — Immersive reader (THE CORE EXPERIENCE)

### Layout

A calm full-screen canvas. Under normal playback, visible elements:
1. Discreet top-left back/close control (overlay fades but accessible on tap).
2. Centered word group in large beautiful text (one to five lexical words), consistently aligned at the optical center.
3. Very thin progress bar near bottom; small percentage or `42 / 310 words` optional on tap.
4. A bottom play/pause button and two compact status indicators (`250 WPM` and `1 word`) when the control overlay is visible.
5. Controls hide automatically after a short **2.5–4 seconds** of inactivity while playing (except progress bar if desired); do not hide while interacting or paused.

### Primary interactions

- Tap central screen once: show/hide overlay; if overlay is already visible, central tap may toggle play/pause only if this is clearly taught. **Preferred v1 rule: one tap toggles pause/play; controls surface on touch and remain during pause.** Establish this in onboarding and keep behavior consistent. Accessible discrete button always exists.
- Dedicated play/pause button: pause/resume immediately; resume from exact word index; no skipped tokens.
- **Horizontal swipe left/right** in reader (not from the screen edge): adjust **speed** in increments (suggest 25 WPM per intentional gesture or smooth drag using dx threshold), with faster to the **left** as user originally imagined; allow direction option in Settings if user tests reveal preference issue. Show a transient horizontal speed overlay with value and track.
- **Vertical swipe up/down:** adjust **words per group** from 1 to 5; swipe up = more words, down = fewer; transient vertical indicator. Change applied to next group, never truncate or repeat currently displayed group.
- Two explicit accessible controls are also available behind a **“Adjust reading”** button or bottom control sheet: **WPM slider** 100–900 in 25 increments, default **250**; and **Words on screen** segmented 1/2/3/4/5, default **1**. (The touch gesture complements, never replaces these.)
- Support left/right discrete skip buttons in paused overlay: back/forward one group; define behavior consistently when group size changes (see engine section).
- Reader must support a clear **“Restart”** action and **“Done”** to leave and save progress.
- App interruptions (calls/background/lock/scene change) **pause immediately**, preserve index and never silently continue in background.
- No active screen-awake lock unless user is playing; `isIdleTimerDisabled` may be set **only during active foreground playback** and must be restored on pause/leave/background.
- Do not use system audio, require permission, or create a background playback session.

### Controls sheet

Title **“Make it yours”**; live WPM, horizontal slider, words-per-group control, a simple theme picker (`System / Light / Dark / Sepia`), font size (`Small / Medium / Large` or stepper), `Reset to defaults`, `Close`. Settings changes persist immediately and are reflected in the reader without restarting.

### Reader completion state

When the last group has been shown for its duration, stop the timer and show a gorgeous quiet completion sheet:
- **“The end. For now.”**
- Title of finished piece, estimated elapsed read time (only if reliably tracked), `Read again` and `Back to library`.
- Mark completed in storage, 100% progress. Do not automatically loop.
- Closing before reaching the end saves progress even when interrupted.

### Empty/invalid source

Never open an empty reader. If content has only whitespace, disable Save & Read and show validation. For corrupt missing seed content, show an actionable error and return to content listing without a crash.

## S07 — Settings

Sections:
- **Reading:** Default WPM 100–900 / step 25, default 250; words on screen 1–5 default 1; font size defaults; punctuation pauses toggle (default on); `Keep screen awake while playing` toggle (default on).
- **Appearance:** System / Light / Dark / Sepia (reader can override app surface based on design; be internally consistent).
- **Your data:** `All reading stays on this iPhone`; option to `Delete all my texts and progress` requiring explicit destructive confirmation. Built-in catalog remains after reset.
- **About:** App version/build, `How it works`, privacy policy link (real URL provided by owner), acknowledgements/licenses, `Send feedback` via mail compose or a safe `mailto:` with working fallback.
- No accounts or tracking switches because no tracking exists.

## S08 — About / Help

Short illustrated/static explanation of how RSVP reading works, what WPM means, gestures, import character limit, why progress is stored only on device, and a disclaimer that faster reading does not necessarily mean better comprehension. No unsupported medical or performance claims.

## S09 — Errors, confirmations and system states

Polished consistent states for: empty library, no search results, import failure, invalid encoding, file unreadable, text too long, save failure, storage unavailable, delete confirmation, unsaved edits, interrupted session, missing content, completion, clipboard permission prompt (native only), and offline usage (no banner needed because app works offline).

---

# 5. BUILT-IN CONTENT STRATEGY

## 5.1 Twelve categories

Seed **at least 36 complete, high-quality, varied reading pieces**: minimum three in each category, not excerpts or placeholder lorem ipsum. An editorial agent may write **fully original, internally authored pieces** and mark source/provenance accordingly, avoiding infringement and incorrect attribution.

| # | Category | Description | Suggested initial pieces (original working titles) |
|---|---|---|---|
| 1 | Short Stories | Fully formed compact fiction with a beginning, change and ending | The Last Train Home; Paper Lanterns; The Other Door |
| 2 | Poems | Free verse, sensory and reflective | After the Rain; Small Hours; In Between |
| 3 | Sonnets | Strict 14-line poems; choose and document rhyme/meter style | A Window in November; To the Sea at Dawn; On Finding Time |
| 4 | Haikus | Minimal, concrete imagery; use a declared English-language haiku convention | First Snow; Night Platform; Summer Orchard |
| 5 | Fables | Short stories with a subtle ethical lesson | The Fox and the Bell; The Stone and the Stream; The Patient Sparrow |
| 6 | Myths | Original mythic narratives, not misattributed historic folklore | The Keeper of the Moon; Where the Wind Sleeps; The First Ember |
| 7 | Legends | Original stories styled as local legends, clearly labeled original | The Lantern on the Hill; The River's Name; The Silent Tower |
| 8 | Fairy Tales | Magical yet accessible stories | The Tailor and the Star; The Glass Orchard; The Borrowed Crown |
| 9 | Mysteries | Small intriguing puzzles with satisfying resolutions | The Missing Key; Room Seven; Three Minutes Past Midnight |
| 10 | Philosophical Reflections | Thoughtful prose on choices, change and meaning | On Waiting; The Shape of Enough; What We Carry |
| 11 | Parables | Simple narratives with interpretive depth | The Two Gardeners; A Cup of Water; The Unopened Letter |
| 12 | Microfiction | Ultra-short complete stories with a turn or reveal | A Second Sunrise; The Receipt; One More Word |

**Important:** Those are *content briefs/titles*, not existing licensed works. Write and include the actual finished texts in the repository. Do not populate items with just their title, description or repeated generic sentences. Some categories (haiku, microfiction) are naturally very short; vary overall length (e.g. 10–100 words for a tiny form; ~150–800 for stories; use judgment). The app must feel genuinely worthwhile on first open.

## 5.2 Content catalog structure

Bundle local JSON files (or equivalent validated generated resources), one metadata manifest plus individual UTF-8 text files, in app bundle. Example:

```json
{
  "id": "short-stories-last-train-home",
  "categoryId": "short-stories",
  "title": "The Last Train Home",
  "author": "One Word at a Time Originals",
  "summary": "An unexpected meeting after the final departure.",
  "language": "en",
  "sourceType": "original",
  "license": "Original content - rights retained by publisher",
  "contentFile": "short-stories-last-train-home.txt",
  "featured": true,
  "sortOrder": 1
}
```

Metadata includes stable ID, category ID, title, author, subtitle/summary, `sourceType`, provenance/license/source URL if applicable, full text resource path, sort order and optional curated flag. Keep IDs stable across releases so reading progress survives content updates. Validate uniqueness, missing resources, valid UTF-8, license fields, word count, categories, and nonempty final body in unit tests. Do not update/delete seeded text IDs casually; support content versioning so changed token counts invalidate/resynchronize old progress safely.

## 5.3 Text quality and legal checks

- Spell/grammar review across all 36 pieces; avoid nonsense filler or machine-generated repetition.
- Preserve stanza breaks in the full-text preview and optionally provide a small stanza indicator during reading (only if it does not clutter).
- Original myths/legends/fables are clearly distinguished from real historical traditions.
- If public domain content is later added, copyright status must be established **for each jurisdiction relevant to distribution** and exact translation/edition, with provenance recorded; a public-domain original does not automatically make a modern translation free to use.
- The release should include at least 3 varied reader QA fixtures: punctuation-rich story, poem with many line breaks, mixed Unicode with emoji.

---

# 6. READING ENGINE: FORMAL BEHAVIOR

This is the most technically important part. Implement as a separable, unit-tested pure Swift core, independent of SwiftUI rendering.

## 6.1 Terminology

- `text`: original string with paragraphs/punctuation preserved.
- `tokens`: nonempty lexical word units, preserving attached punctuation and Unicode (e.g. `don't`, `it's`, `“Hello,”`, `naïve`, emojis when meaningful). A whitespace-only split is a minimum fallback; implement explicit, consistent Unicode-aware tokenization and test it.
- `wordIndex`: zero-based index of **the next undisplayed token**; this is the canonical persisted cursor.
- `groupSize`: number of word tokens shown in each frame, integer 1...5.
- `wpm`: target **lexical words per minute**, integer 100...900 with step 25.
- `group`: `tokens[wordIndex ..< min(wordIndex+groupSize, tokenCount)]`.
- `sessionState`: idle, paused, playing, completed.

## 6.2 Core playback algorithm

1. On `Play`, create a group from the current `wordIndex` with current `groupSize`.
2. Immediately display the complete group; calculate its display duration.
3. At the end of that display duration, advance the next cursor by the **actual number of tokens displayed**; if at end, display completion; otherwise show the next group.
4. Use monotonic time (`ContinuousClock` or an equivalent monotonic timing source) and timestamp-based scheduling to limit drift; do not depend on a sequence of animation completion callbacks or an imprecise repeating `Timer` at every word.
5. Avoid updating visible UI more often than needed; one content change per group. Avoid any network calls in the playback loop.
6. When paused, freeze the **current visible group** and its remaining display duration if technically feasible; on resume, continue without replaying or skipping tokens. Define and test exact paused semantics.
7. When changing WPM mid-group, recalculate remaining time proportionally to elapsed fraction; apply immediately, without advancing or repeating tokens. When changing group size mid-group, apply to **the next** group only.
8. Always cancel pending scheduled work when leaving reader, switching texts, entering background, restarting, finishing or deallocating view model. Ensure no zombie playback updates.
9. Display progress based on number of words **fully completed**, not just groups queued. If the current group has been displayed but its duration has not elapsed, treat it as in progress. Persist cursor aligned to the current group start (see note below) to ensure resumption does not accidentally skip partially viewed words.

**Persistence cursor clarification:** Keep both `currentGroupStartIndex` and `nextWordIndex` in memory. Persist `currentGroupStartIndex` on pause/background/exit so that reopening replays the last partially displayed group; persist `tokenCount` on completed. This is intentionally conservative and avoids lost text. The persisted word cursor always identifies where resumed playback starts. Include this behavior in tests.

## 6.3 Timing formula

Baseline per-token duration = `60 / wpm` seconds. For a group of `k` words:

`baseGroupDuration = k * 60 / wpm`.

Optional punctuation multipliers/additions when punctuation pauses are enabled:
- comma, semicolon, colon: add ~`0.10–0.15` seconds after group ending in such punctuation.
- sentence ending `.?!`: add ~`0.20–0.30` seconds.
- paragraph break: add ~`0.30–0.45` seconds.
- End-of-text receives enough time to read before completion; never cut directly to summary.

The above pause numbers are UX starting points, not scientifically validated speed values. **Do not insert a delay between internal words of a multiword group**, because the entire group is shown together. Apply punctuation pause for punctuation at or very near the end of displayed group; no penalty simply because earlier group tokens include punctuation unless editorial testing supports it. Formula and punctuation rules must be exposed in a testable helper and be deterministic. Clamp tiny durations to avoid render/timer instability at 900 WPM; keep stated WPM reasonably meaningful.

## 6.4 Group composition and formatting

- Render lexical tokens with single spaces between words in the immersive view, preserving punctuation on tokens. Maintain bidi support, apostrophes, accents, CJK/emoji handling as well as feasible without breaking; for languages not safely supported by whitespace tokenization, **document v1 limits** and use NaturalLanguage `NLTokenizer` or carefully validated Foundation segmentation as appropriate.
- Preserve meaningful hard line/stanza breaks in source metadata for a future mode; in v1, group reader may normalize them to spaces, while slightly extending pauses when the group crosses an original paragraph boundary.
- Never show a blank screen between groups; never display `Optional(...)`, `null`, invisible text or clipped words.
- Fit up to five words at largest supported font sizes using adaptive line wrap (maximum two-three centered lines) rather than shrinking to unreadable text; at high accessibility type sizes, prioritize legibility and permit more lines.
- For a custom text with only one word, playback should display it for its full duration and mark complete afterward.
- All timers stop instantly when the app is backgrounded; remember state through termination.

## 6.5 Skip, restart and seeking

- `Back` when paused moves one previous **group** based on current groupSize; `Forward` moves ahead one group, capped to end. Group boundaries should be computed from the current index and current group size (and documented); don't underflow/overflow. For arbitrary group size changes, seeking backwards by `groupSize` lexical tokens is acceptable in v1.
- Optional explicit scrub/progress slider can be provided in paused controls; if included, snap to nearest valid word index and stop playback during seeking. Avoid building a complex timeline UI if it harms simplicity.
- `Restart` resets to word 0, paused; tapping play starts again.
- Ensure automatic progress saving every few groups (e.g. 5–10) and on all lifecycle transitions, but avoid disk IO on every word.

## 6.6 Performance targets

- Smooth playback at 100–900 WPM and groups 1–5 for maximum 20,000-character text.
- No dropped/duplicated word groups, stale tasks, stutter or excessive background CPU.
- Cold open fast on modern supported iPhone; app should not hang parsing a 20,000-character import.
- Memory use bounded; do not create an array of 20,000 dynamic SwiftUI views.
- Prefer deterministic clock injection in tests so scheduling logic is testable without sleeping.

---

# 7. DATA MODEL & LOCAL PERSISTENCE

**Default architecture:** SwiftUI + MVVM or lightweight unidirectional state; `@Observable` / Observation where supported. `SwiftData` for owned texts and reading records if stable across deployment targets, otherwise SQLite/Core Data or straightforward Codable persistence with atomic writes. Use the simplest maintainable implementation. Keep text bodies locally in the application's documents/application support directory; use a real persistence layer, not only in-memory arrays. Built-in catalog files ship read-only in bundle.

## 7.1 Entities

**CatalogItem** (bundled, read-only): `id`, `categoryId`, `title`, `author`, `summary`, `language`, `sourceType`, `license`, `sourceUrl?`, `contentFile`, `contentVersion`, `featured`, `sortOrder`.

**UserText**: `id: UUID`, `title`, `body`, `createdAt`, `updatedAt`, `lastOpenedAt?`, `contentRevision`, optional `sourceFileName`.

**ReadingProgress**: `contentKey` (e.g. `built-in:<id>` or `user:<uuid>`), `contentRevision`, `resumeWordIndex`, `tokenCountAtSave`, `isCompleted`, `lastReadAt`, optional `accumulatedReadSeconds`; unique on contentKey.

**Bookmark**: `catalogItemID`, `createdAt` (user content is already in own library; built-in bookmarks are first-class).

**ReaderPreferences**: `wpm=250`, `groupSize=1`, `fontSize=medium`, `theme=system`, `punctuationPauses=true`, `keepScreenAwake=true`, `onboardingSeen=false`. Persist using `UserDefaults`/`AppStorage` for small preferences only.

## 7.2 Data lifecycle

- First launch: load bundled catalog and initialize defaults. Do not write full bundled content to user storage unless required.
- User content: create, list, open, edit, rename, delete, copy/import, and persist after process death. Saves should be atomic and recover cleanly from power interruption.
- Reader progress: saved on meaningful transitions and periodically; restored accurately after relaunch.
- Reset all user data: delete user texts/bookmarks/progress/preferences as explicitly described, then rehydrate defaults and bundled catalog; confirmation must spell out destructive consequences.
- No network, server, login or third-party SDK required. Keep content in app sandbox and do not request unnecessary privacy-sensitive permissions.
- Backup policy: use the default iOS app backup behavior if appropriate; do not promise sync. Clarify in UI that deleting the app may remove local texts (unless restored from an iOS backup).
- Migration safety: schema changes must support upgrades with existing saved user texts. Automated migration tests where relevant.

## 7.3 Content and state edge cases

Handle corrupted records, missing bundled file, stale progress after content edits, Unicode grapheme boundaries, duplicate file imports, all-whitespace strings, long unbroken words, right-to-left text, iOS low-storage errors, file permission failures and process interruption. Provide human-friendly recovery, not a crash.

---

# 8. ACCESSIBILITY, RESPONSIVENESS, AND PRIVACY

## 8.1 Accessibility acceptance

- VoiceOver labels/hints for all interactive controls; slider values spoken as `250 words per minute` and `3 words on screen`.
- Dynamic Type for navigation/form screens, reader adjustable font size, contrast, high-contrast color checks.
- Reduce Motion avoids animation that distracts from text or causes discomfort.
- Respect increased contrast and bold text when feasible; avoid color-only status indicators.
- Visible playback controls cannot be gesture-only; all actions must work using accessible buttons/controls.
- Haptics optional, nonessential, never required for feedback.
- On small phones and large font sizes, all critical controls stay reachable; keyboard never covers save button permanently.
- Accessibility check with VoiceOver through at least welcome, Discover, category, detail, add text, reader, completion and Settings.

## 8.2 Privacy

The v1 app should be **offline-first with no data collection** by the app developer: no sign-in, telemetry, custom crash reporting, third-party SDK, advertising identifier, or uploading of pasted documents. Apple may separately collect platform information subject to Apple's policies. Publish a simple honest privacy policy link and an in-app privacy explanation; owner must host privacy policy URL before external TestFlight/App Store release.

- App privacy answers in App Store Connect must reflect **what the binary really does**, not blindly select 'No data collected'. Apple states processing only on device is not collection, but re-evaluate if any third-party service or SDK is added.
- `NSAppTransportSecurity` exceptions should not be necessary.
- Do not log full user text or imported file contents to CI output, debug logs or crash diagnostics.
- Exclude personal content from screenshots, tests and fixture uploads; screenshots must use bundled/public demo text.
- Never require pasteboard read permission without user action.

---

# 9. TECHNICAL IMPLEMENTATION ARCHITECTURE

## 9.1 Platform & tooling decisions

- **Language:** Swift (current stable compatible with chosen Xcode).
- **UI:** SwiftUI, native iOS 17+ deployment target as pragmatic baseline (adjust only with a documented reason), iPhone portrait-first with functional landscape behavior.
- **SDK:** Xcode 26+ at preparation date; pin the actual verified Xcode installation in CI after inspecting runner availability. Avoid private APIs.
- **Dependencies:** Apple frameworks only by default: Foundation, SwiftUI, UniformTypeIdentifiers, Observation, XCTest/Swift Testing as supported; NaturalLanguage only if tokenization requires it. No CocoaPods/React Native/Expo/Flutter.
- **Repository:** plain `.xcodeproj` checked into repository, or a deterministic project generator **plus** generated project if practical, so macOS `xcodebuild` works from checkout. Avoid dependence on launching Xcode GUI on Windows.
- **Targets:** App and tests. UI tests strongly preferred with deterministic mock/fixture data.
- **Code signing:** disabled for CI simulator builds; Apple distribution signing for archives/export on macOS only.

## 9.2 Proposed directory tree

```text
OneWordAtATime/
  README.md
  LICENSE_ORIGINAL_CONTENT.md
  docs/
    REQUIREMENTS.md
    IMPLEMENTATION_STATUS.md
    TEST_PLAN.md
    RELEASE_CHECKLIST.md
    PRIVACY_POLICY.md
    DESIGN_DECISIONS.md
    APP_STORE_METADATA.md
  app/
    OneWordAtATime.xcodeproj/
    OneWordAtATime/
      App/
        OneWordAtATimeApp.swift
        AppRouter.swift
      DesignSystem/
        Theme.swift
        Typography.swift
        Components/
      Features/
        Onboarding/
        Discover/
        Category/
        ContentDetail/
        Library/
        TextEditor/
        Reader/
        Settings/
        About/
      Domain/
        Models/
        ReaderEngine/
        TextTokenizer/
      Data/
        CatalogRepository.swift
        UserTextRepository.swift
        ProgressRepository.swift
        PreferenceStore.swift
      Resources/
        Assets.xcassets/
        Content/catalog.json
        Content/texts/*.txt
        Localizable.xcstrings
      SupportingFiles/
    OneWordAtATimeTests/
    OneWordAtATimeUITests/
  scripts/
    validate_catalog.py
    check_ci_environment.sh
    prepare_signing.sh
    upload_testflight.sh
  .github/workflows/
    ios-ci.yml
    testflight.yml
  .gitignore
```

This is a preferred guide, not a mandatory exact directory tree. Keep modules cohesive and testable.

## 9.3 Coding quality

- Business logic separate from views. Avoid a 2000-line single SwiftUI file.
- Explicit error handling and `Result`/throwing APIs for import/storage.
- Actors/MainActor correctness; no UI state mutations from background threads.
- Inject dependencies (clock, repositories, text fixture, tokenizer) for testability.
- No hard-coded simulator-only hacks, no force unwraps of user data, no silent `try?` around critical persistence paths.
- Support previews using sample data, but do not rely on previews as proof that the app compiles.
- Keep zero compile warnings where possible and enable strict Swift concurrency safety as supported.
- Add readme instructions for a Windows developer who cannot execute Xcode locally.

---

# 10. END-TO-END USER JOURNEYS / ACCEPTANCE CRITERIA

## J1: First-time user reads a bundled story

Given a clean install, when I open the app, I see welcome, then Discover, select Short Stories → The Last Train Home → Start reading. The first word appears. Press Play advances at 250 WPM, 1 word on screen. Pause freezes. Resume continues without skipping. Back saves cursor. Relaunch → Continue reading opens at saved position.

## J2: Change speed and group size during reading

While playing, swipe left and see WPM increase with visible feedback, then swipe up and see the next frame contain 2 words. Open explicit controls, set 600 WPM and 5 words per group; changes persist. Playback shows complete groups, handles punctuation, stops at final text.

## J3: Add and read custom text

Paste a 2,000-character article, title it `My article`, Save & Read, see identical playback experience. Leave, force-quit and relaunch, and find the content and progress intact. Edit title preserves progress. Edit body resets cursor with clear notification. Delete removes it from library.

## J4: Import a text file

Choose UTF-8 `.txt` through system Files picker; see imported content in editor, counter valid, save and read. Invalid encoding/oversize file returns a helpful error; never crash or silently truncate.

## J5: Complete a poem

Choose a short haiku/poem, finish, see **“The end. For now.”**, re-read or return. Completion persists after relaunch and appears on category/detail/list.

## J6: Accessibility

Using VoiceOver, operate speed, group-size selectors, playback, import and navigation; no feature depends exclusively on swiping. With larger system text, no content is clipped or inaccessible.

## J7: Privacy/offline

Switch to airplane mode; all built-in stories and custom saved texts are readable; no login or network required. No user text leaves the device through app code.

---

# 11. TEST MATRIX AND QUALITY GATES

## 11.1 Unit tests (mandatory)

- Unicode tokenization and punctuation; apostrophes, quotes, multiple spaces/newlines, accented characters and emoji; no empty tokens.
- Group sizes 1...5 and token counts 0, 1, 2, 4, 5, 6, 11, 100, ~20k chars.
- Exhaustive group iteration visits every lexical token exactly once in order, even after WPM changes or group-size changes.
- Timing formula, punctuation pauses, end-of-text delay and no negative/zero impossible durations.
- Pause/resume, back/forward, restart, completion, background cancellation, no duplicate ticks or retained timer task.
- Mid-group WPM changes preserve the current group; group-size changes only affect next group.
- Progress cursor save/restore across app relaunch; completed state; changed content revision handling.
- Input validation: empty, whitespace only, max character count, 20,001-character error, 100-character title, Unicode grapheme counting.
- JSON manifest validation and all 36 content files load with unique IDs and provenance.
- Storage create/read/update/delete, atomic write failure handling/migration where possible.

## 11.2 UI / integration tests (mandatory core)

- First launch + tab navigation.
- Discover/category/detail opens a complete piece.
- Reader controls, progression, settings sheet, pause/resume, completion.
- Add/edit/delete custom text and persistent library.
- Text import UI where automation allows; supplement manual real-device test.
- Background/resume and screen orientation behavior.
- Light/dark/sepia and large accessibility type test; screenshots as CI artifacts where possible.

## 11.3 Device and system testing

Test on iPhone simulator sizes representing a compact phone and a modern large phone, and with an iOS version supported by deployment target. Use at least one real iPhone through TestFlight for final sign-off. Exercise: 100 WPM, 900 WPM, 1 & 5 word modes, 20,000-character input, VoiceOver, Low Power Mode, incoming call/background, airplane mode, fresh install, upgrade retaining data and app terminated mid-reading.

## 11.4 Release-blocking defects

Any build/signing failure; missing/placeholder text; wrong gestures; skipped/repeated text; data loss; reader continuing while backgrounded; frozen controls; app crash; unusable small-screen UI; missing privacy metadata; content licensing concern; leaking signing secrets; failing TestFlight installation. Do not label TestFlight ready if any of these remain.

---

# 12. WINDOWS + GITHUB ACTIONS DEVELOPMENT PLAN

## 12.1 Reality of the toolchain

Windows can be used to write Swift files, JSON, docs, scripts, tests and Git workflows. A Windows machine **cannot natively compile a shipping iOS app with Apple's iOS SDK**. The build, simulator, signing and upload tasks must execute on macOS with Xcode. Use `runs-on: macos-26` if available in the repository/account, or a presently supported GitHub-hosted macOS runner; verify runner availability and Xcode selection in workflow logs, because labels and installed versions change. GitHub-hosted macOS minutes may incur billing, particularly in private repos. Make the workflow cost-conscious (run unit+sim on PR, release signing only on manual dispatch).

## 12.2 Setup / GitHub ownership

**OWNER ACTION REQUIRED:**
- Create/choose GitHub repository and grant agent scoped permission to push branches, open pull requests and edit workflows as needed.
- Verify repo Actions enabled, permitted macOS runners available, monthly minutes/billing if private.
- Provide final Apple team, bundle ID and consent to create release signing assets. Do not provide Apple ID password through chat or source code.

Agent must create a reproducible repository, `.gitignore`, a documented `main`/feature-branch strategy, and commit all app sources/resources/tests/workflows. Separate code CI (safe for pull requests) from TestFlight deployment (protected/manual).

## 12.3 CI workflow: `.github/workflows/ios-ci.yml`

Trigger: `push` on `main` and `pull_request` (plus optional manual trigger). Use least-privilege GitHub `permissions: contents: read`.

Pipeline:
1. Checkout trusted source (`actions/checkout` pinned to reviewed stable release or commit SHA).
2. Inspect runner (`sw_vers`, `xcodebuild -version`, `xcrun simctl list devices available`).
3. Select supported Xcode (`DEVELOPER_DIR` or `xcode-select`, only after verifying installation).
4. Validate JSON manifest, copyright metadata and text assets via `python3 scripts/validate_catalog.py`.
5. `xcodebuild -list -project ...` to verify scheme/target.
6. Build for simulator with `CODE_SIGNING_ALLOWED=NO`.
7. Run unit tests + UI tests on a simulator matching available iOS runtime (`xcodebuild test ... -destination 'platform=iOS Simulator,...'`) with stable device name/OS discovered at runtime. Never reference a nonexistent simulator UUID.
8. Export/upload `.xcresult` and screenshots/logs as artifacts with reasonable retention (sanitized, no user text or secrets).
9. Fail on compile, test or catalog validation error.

**Representative command** (agent must adapt project/scheme/destination after project creation):

```bash
xcodebuild test \
  -project app/OneWordAtATime.xcodeproj \
  -scheme OneWordAtATime \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -resultBundlePath "$RUNNER_TEMP/OWAAT.xcresult" \
  CODE_SIGNING_ALLOWED=NO
```

Important: simulator models and runtimes change; choose one actually installed and print it in logs. Prefer `-parallel-testing-enabled NO` for stability if flakes occur; don't hide real test failures with unconditional retries.

## 12.4 Distribution identity & secrets

There are two viable routes:

**Route A (preferred for unattended GitHub Actions signing):** Apple Distribution certificate (`.p12` + password) and an App Store provisioning profile bound to the exact App ID/team, imported into a temporary keychain on the macOS runner; use manual signing with correct `DEVELOPMENT_TEAM`, `PRODUCT_BUNDLE_IDENTIFIER`, code-sign identity, and export options. Configure an App Store Connect API key (`.p8`, key ID, issuer ID) with appropriate app access to upload the `.ipa` using an Apple-supported upload method (`xcrun altool` or Transporter, after checking currently supported syntax). Base64 encode binary assets into GitHub secret values when appropriate; decode only on runner. Create keychain with random password, restrict permissions, import certificate, set key partition list, install profile into `~/Library/MobileDevice/Provisioning Profiles`, and delete keychain/profile/temp files in an `always()` cleanup step. Mask sensitive values and never print base64 key material. **Do not automatically regenerate distribution certificates** unless explicitly approved.

**Route B (if available and easier):** Xcode Cloud with App Store Connect distribution integrated. This diverges from the owner's preferred GitHub Actions model, so use only with approval and explain why.

Use a GitHub **Environment named `testflight`**, owner-only approvals, protected branch and appropriately limited Actions permissions. Recommend secrets similar to:

```text
APPLE_TEAM_ID
APP_BUNDLE_ID
APPLE_DISTRIBUTION_CERTIFICATE_BASE64
APPLE_DISTRIBUTION_CERTIFICATE_PASSWORD
APPLE_APPSTORE_PROVISIONING_PROFILE_BASE64
ASC_API_KEY_ID
ASC_API_ISSUER_ID
ASC_API_PRIVATE_KEY_BASE64
```

Those are **names only**, not values. Keep API `.p8` private key securely outside repo. GitHub environment-level secrets preferred. `APP_BUNDLE_ID` and `APPLE_TEAM_ID` may be vars rather than secrets if appropriate. Avoid credentials on PR builds and forks.

## 12.5 `.github/workflows/testflight.yml`

Trigger: **manual `workflow_dispatch`** on protected `main`, plus optional signed release tag after approvals. Inputs optional: release notes / destination internal testing group; never take arbitrary shell flags from untrusted input. `environment: testflight`, repository checkout and Xcode selection as in CI.

Pipeline:
1. Confirm green CI status on release commit.
2. Read version `CFBundleShortVersionString` and set a **monotonically increasing numeric `CFBundleVersion`** (GitHub run number alone may collide between workflows; use dedicated increment strategy and check known released builds).
3. Import signing certificate/profile into temporary keychain securely.
4. Verify `codesign` identities and profile bundle ID/team match, without leaking private data.
5. Create archive via `xcodebuild archive -project ... -scheme ... -configuration Release -destination 'generic/platform=iOS' -archivePath ...` with distribution signing.
6. Export signed IPA using `xcodebuild -exportArchive -archivePath ... -exportPath ... -exportOptionsPlist ...` with an App Store Connect distribution method supported by the selected Xcode version. **Confirm exact `method` enum and `-exportOptionsPlist` syntax against `xcodebuild -help` on runner**, rather than assuming old values.
7. Inspect IPA contents and signing (`codesign -dv`, `security cms -D` on embedded profile if present, bundle info). Assert expected app ID, version/build and nonempty IPA.
8. Validate/upload via Apple-supported CLI with App Store Connect API-key auth, checking current command syntax. Avoid older deprecated tooling if current Apple docs have changed.
9. Poll/check App Store Connect API/build state if permissions allow; fail or mark `pending processing` accurately, with links/instructions. **Upload success is NOT equivalent to processing success**.
10. Upload sanitized artifacts and release notes; clean keychain/temp files via `if: always()`.
11. Manual app/tester-group metadata steps are listed separately below; optional API automation must be idempotent and avoid mutating other apps.

**Representative archive command:**

```bash
xcodebuild archive \
  -project app/OneWordAtATime.xcodeproj \
  -scheme OneWordAtATime \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$RUNNER_TEMP/OneWordAtATime.xcarchive"
```

Signing overrides and export options will be supplied by the actual workflow implementation; the illustrative command alone is not a full signing pipeline. Do not put an incomplete illustrative example in a workflow and call it complete.

## 12.6 Owner-controlled Apple setup, step by step

1. **OWNER ACTION REQUIRED:** Confirm paid Apple Developer Program membership active and correct Apple Team ID. For App Store Connect upload, appropriate Account Holder/Admin/App Manager/Developer role; permissions for certificates, identifiers, profiles and API keys as needed.
2. Sign in to **App Store Connect** and create the app record with name, primary language, platform iOS, SKU (owner-selected), and registered bundle ID. Check name collision and legal ownership.
3. In Apple Developer Certificates, Identifiers & Profiles: register an explicit App ID matching bundle ID and create distribution certificate/provisioning profile. Owner may choose to generate and securely store these locally or have a trusted approved process do so; the agent must document exact actions without requesting passwords in chat.
4. Generate App Store Connect API key with minimum necessary privileges and capture **issuer ID, key ID and downloaded private `.p8`** once. Ensure access to relevant app. Provision encrypted GitHub environment secrets. Never paste the `.p8` into issue/PR/chat logs.
5. Provide app icon and name final signoff and a **public privacy policy URL**. Host privacy policy using owner website or a stable public GitHub Pages page; ensure link works from the app and App Store Connect.
6. Fill app metadata as required for TestFlight; review age rating and content rights fields, app category (suggest Books), copyright/owner name, support/contact email, app description and privacy answers.
7. Answer **export compliance** correctly based on actual encryption usage and Apple's prompts. Set `ITSAppUsesNonExemptEncryption` only when accurate; do not blindly set `NO` without assessing APIs/frameworks and exemptions.
8. Approve manual TestFlight GitHub deployment; agent runs workflow and verifies upload/processing.
9. In TestFlight, create internal group and add app users/testers (up to Apple's current internal limit), assign processed build. Invite and install on an actual iPhone.
10. For external testers later, create external test group, provide beta app description, feedback email and review information, and submit to **TestFlight Beta App Review** as required; approval is not automatically guaranteed.

---

# 13. APP STORE CONNECT / TESTFLIGHT CONTENT TO PREPARE

Agent should prepare drafts in `docs/APP_STORE_METADATA.md`:

**App name:** One Word at a Time  
**Subtitle candidate:** A quieter way to read  
**Category:** Books (confirm in current App Store Connect taxonomy)  
**Short promotional description:** `Read stories, poems and your own writing in a beautiful, distraction-free flow. Set your pace, choose one to five words, and simply read.`  
**Beta description:** `One Word at a Time is a minimalist offline reader. Explore short stories, poetry and literary forms, or paste your own text. During testing, please try both gesture controls and the accessible sliders, import a .txt file, and check that your reading progress resumes correctly.`  
**What to test:** `Try different speeds (100–900 WPM), 1–5 words on screen, completion/restart, long imported text, app background/resume, light/dark mode and VoiceOver. Report skips, duplications, unreadable layouts or lost text.`

**Privacy policy draft (must be published at owner URL):**
> One Word at a Time stores text you add, bookmarks, reading progress and reading preferences locally on your device. The app does not require an account and does not transmit those texts to us. We do not include advertising or third-party tracking. You can delete your saved texts in the app, or remove app data by deleting the app. If this behavior changes, this policy and the relevant App Store disclosures will be updated before release. Contact: [OWNER CONTACT EMAIL].

**Review assets:** original icon, title, appropriately sized device screenshots (Discover, reader at 1 word, reader at 5 words/controls, My Library/add text, category, completion), app description, keywords, support URL, privacy URL. For TestFlight these may not all be mandatory, but prepare for eventual App Store publication. Use genuine simulator captures, not fake design mockups presented as app screenshots. Avoid putting private personal text in screenshots.

**Localization:** English first; defer other localizations until after stable TestFlight. Strings should be externalized from the outset; verify accessibility and longer strings.

---

# 14. DELIVERY MILESTONES, ORDER, AND DEMONSTRABLE OUTPUTS

## Phase 0 — Repo/bootstrap and feasibility

- [ ] Create GitHub repo/tree, README, developer docs, status log, Xcode project with scheme, build settings and valid Info.plist.
- [ ] Set up a barebones GitHub macOS CI job and get a tiny SwiftUI app to compile and launch in simulator **before** building all feature UI. This verifies Windows→macOS pipeline feasibility.
- [ ] Confirm expected supported GitHub runner, Xcode, iOS SDK, signing-free simulator build, artifact collection.
- [ ] Record first green CI run link and exact environment details.

**Gate 0:** A visible simple app builds on GitHub Actions macOS and simulator test command completes.

## Phase 1 — Design system + app skeleton

- [ ] Implement theme/color tokens, typography, app icon, navigation, splash/onboarding, three tabs.
- [ ] Build all screen structures with coherent real SwiftUI navigation. Avoid dummy tappable elements.
- [ ] Capture small/large phone preview screenshots in CI.

**Gate 1:** UI navigates across complete screen skeleton without dead ends.

## Phase 2 — Content catalog

- [ ] Author **36 complete original** literary pieces in twelve categories.
- [ ] Create manifest, category details, bundled resources and provenance data.
- [ ] Add automated catalog validation tests and search.
- [ ] Implement Discover, genre list, content detail, featured and bookmarks.

**Gate 2:** Every seeded item opens a real readable body offline.

## Phase 3 — Reader engine

- [ ] Implement tokenizer, group composer, clock/timer scheduling, persistence semantics, punctuation delays.
- [ ] Implement fullscreen reader, controls overlay, horizontal WPM + vertical group-size gestures, accessible alternatives, progress and completion.
- [ ] Add rigorous tests for all speed/group-size combinations, pause/resume/background and no skipped tokens.

**Gate 3:** Reader works at all supported settings with deterministic test coverage.

## Phase 4 — Custom library + settings

- [ ] Implement Add/Edit, `.txt` import, 20,000-character validation, metadata, persistence and progress.
- [ ] My Library filters/search/edit/delete/empty states.
- [ ] Settings/preferences, privacy/help, destructive reset.
- [ ] Persistent data migration/restart tests.

**Gate 4:** Users can add/edit/read/restore/delete custom texts offline without data loss.

## Phase 5 — Design QA + accessibility

- [ ] Refine animation/motion, actual readable font sizing, layout, haptics, empty/error states, dark/light/sepia.
- [ ] Test small/large phones, Dynamic Type, VoiceOver, Reduce Motion, airplane mode, 20k-character text, background behavior.
- [ ] Run clean simulator build/test suite; close all release blockers.

**Gate 5:** QA checklist green and actual app screenshots included.

## Phase 6 — Distribution pipeline

- [ ] Confirm owner account and app record are ready; integrate certificate/profile/API key via protected GitHub environment.
- [ ] Implement/test `testflight.yml` end to end using an actual release candidate.
- [ ] Export correctly signed IPA and verify identity/version/build.
- [ ] Upload to App Store Connect; verify processed build; prepare TestFlight beta metadata.
- [ ] Add internal tester group and perform a real device install/launch/reading test.

**Gate 6:** Processed signed build appears on TestFlight and real tester successfully installs and reads.

## Phase 7 — Handoff

- [ ] Provide repo URL/commit, CI and release workflow links, TestFlight build/version and installation instructions.
- [ ] Complete `docs/IMPLEMENTATION_STATUS.md` with verified vs unverified functionality and known issues.
- [ ] Provide `docs/RELEASE_CHECKLIST.md`, signing rotation guidance, safe update procedure, privacy/licensing proof, user test results and architecture notes.
- [ ] Do not leave hidden credentials or local-only source dependencies.

---

# 15. AGENT VALIDATION / STATUS REPORT TEMPLATE

At each gate update `docs/IMPLEMENTATION_STATUS.md` with:

```markdown
## Phase X / date / commit
- Implemented: ...
- Verified in GitHub Actions: workflow run URL, runner, Xcode, simulator, pass counts
- Verified on physical TestFlight device: model/iOS/build or NOT YET VERIFIED
- Screenshots or artifacts: links
- Remaining issues: severity + evidence
- Apple/owner blockers: exact action + reason + safe handling instructions
- Next precise tasks: ...
```

Do not blur distinctions between **code written**, **compiled**, **simulator-tested**, **signed**, **uploaded**, **processed**, and **installed by a tester**. Each is a separate state.

---

# 16. SECURITY, COPYRIGHT AND OPERATIONAL GUARDRAILS

- `.gitignore`: `.env*`, `*.p8`, `*.p12`, `*.mobileprovision`, exported IPAs, keychain files, generated DerivedData, secrets, and other confidential outputs (while allowing appropriate sample config filenames without secrets).
- Never add a secret to PR comments, screenshots, source code, `.xcconfig` committed to public repository, GitHub logs or test fixtures.
- Keep GitHub Actions least privilege; pin important third-party actions to trusted releases or immutable SHAs; avoid blindly running untrusted PR code with signing secrets available.
- Use app-specific API permissions and protected GitHub Environment approval for TestFlight.
- Avoid broad network/permissions; any external URLs limited to documented privacy/support links invoked by user.
- All bundled content license/provenance reviewed before distribution. Original authored work must be checked for obvious copying, defamation, infringing attribution and inappropriate content for intended age rating.
- Do not claim objective reading comprehension benefits from speed adjustment; the app is for personal reading preference, not clinical or educational certification.
- Verify Apple App Review Guidelines, third-party dependencies and privacy requirements before shipping; TestFlight approval is Apple's decision.

---

# 17. IMPLEMENTATION DECISIONS MADE IN THIS DOCUMENT

These defaults keep the engineering effort focused; change only for documented, user-visible reasons:

| Decision | V1 choice |
|---|---|
| Business model | Free beta, no paywall |
| Accounts/sync | None; on-device only |
| Network needed for reading | No |
| Implementation | Native SwiftUI |
| Development workstation | Windows |
| Apple compilation | GitHub Actions macOS/Xcode |
| TestFlight delivery | GitHub Actions protected manual release |
| Min OS | iOS 17+ unless tested reason to change |
| Content | 12 categories × 3 full originals = at least 36 |
| Custom text limit | 20,000 Swift `Character` units |
| Speed | 100–900 WPM, step 25, default 250 |
| Words per frame | 1–5, default 1 |
| Swipe gestures | Left faster; up more words |
| Accessible control fallback | Always available |
| On interruption | Pause, save resume position |
| Reading complete | Finish screen; no auto-loop |
| Visual themes | System, Light, Dark, Sepia |
| Reader voice/audio | None |
| Privacy | No app-level data collection, local content |
| Initial language | English UI and built-in texts |

---

# 18. FINAL ACCEPTANCE CONTRACT FOR THE AGENT

Your final handoff must answer these questions explicitly, with links/evidence:

1. Is the **real complete source** pushed to GitHub? Which commit?
2. Is an `.xcodeproj` or reproducible Xcode project present, with no Windows-only dependency?
3. Did GitHub Actions macOS build the app? Which runner/Xcode/SDK? Link to green workflow.
4. Did the automatic tests run and pass? Counts and results bundle.
5. Are all **12 categories** and **36 complete original** pieces accessible offline? Attach catalog validation.
6. Can a user paste/import text of up to **20,000 characters**, save, reopen, edit and delete?
7. Does the reader handle **100–900 WPM, 1–5 words**, both gesture axes, explicit controls, punctuation pauses, backgrounding and correct position persistence?
8. Are animations, small-phone layouts, VoiceOver, Dynamic Type and all major states checked?
9. Is a real distribution certificate/profile connected securely? If not, what exact owner action is blocking it?
10. Did archive/export produce a valid signed IPA? Which version/build/bundle ID?
11. Was it **uploaded and processed** by App Store Connect? Link to TestFlight build.
12. Did a real iPhone successfully install/open/read the TestFlight build? Evidence.
13. Are privacy policy, export compliance, content licenses, beta description and release notes documented?
14. What remains unverified or unfinished? List openly, even if minor.

**Do not end your work at “implementation complete” if CI, signed distribution or TestFlight is still outstanding and accessible to you.** Deliver an actual beta-ready product within the permissions supplied. When owner action is required, produce a minimal, secure, exact unblock request and continue all independent work.

---

# 19. CURRENT OFFICIAL REFERENCES TO RECHECK AT IMPLEMENTATION TIME

These links were checked while preparing this specification, but Apple/GitHub requirements change:

- Apple: Upload builds — https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/
- Apple: TestFlight overview — https://developer.apple.com/testflight/
- Apple: Add internal testers — https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers
- Apple: Invite external testers — https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers
- Apple: Test information — https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-test-information
- Apple: App Store Connect API — https://developer.apple.com/documentation/appstoreconnectapi/
- Apple: Export compliance — https://developer.apple.com/documentation/Security/complying-with-encryption-export-regulations
- Apple: App Privacy Details — https://developer.apple.com/app-store/app-privacy-details/
- Apple: App Review Guidelines — https://developer.apple.com/app-store/review/guidelines/
- GitHub: Hosted runners — https://docs.github.com/en/actions/reference/runners/github-hosted-runners
- GitHub: Runner images / supported Xcode — https://github.com/actions/runner-images

**End of specification.**
