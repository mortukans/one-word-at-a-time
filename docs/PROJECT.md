# One Word at a Time — Project Documentation

A calm, premium **RSVP reader** for iPhone: text is shown one word (or a few) at a
time at a fixed point on the screen, so you read with your eyes still. Native
SwiftUI, "Tide" design system, original and public-domain content, and an optional
short quiz after each piece. Fully offline (narration was removed in 1.1).

- **Bundle id:** `lv.oneword.app` · **Display name:** "One Word"
- **App Store Connect app id:** 6843278923 · **Current build:** 1.0.0 (9)
- **Repo:** `mortukans/one-word-at-a-time` · **Privacy:** https://mortukans.github.io/one-word-at-a-time/privacy.html
- **Platform:** iOS 17+, iPhone. Built on Windows; compiled, tested and shipped via GitHub Actions macOS runners (no local Mac).

---

## 1. How it's built (the unusual part)

There is **no local Mac**. Development happens on Windows; every compile, test and
release runs on GitHub Actions `macos-26` runners.

- **Xcode project** is generated on the runner by **XcodeGen** from `app/project.yml` (never committed).
- **Dependencies:** `lottie-ios` via SPM.
- **The loop:** edit → `git push` → `bash scripts/ci-wait.sh <run>` → read errors/test output. The UI is "seen" via XCUITest screenshots saved as CI artifacts.
- **Signing/upload:** fastlane + App Store Connect API key (no Apple ID), see `app/fastlane/Fastfile`.

### CI / release workflows
- `.github/workflows/ios-ci.yml` — on push to `main` + PRs. Validates content, builds, runs **unit tests then UI tests**, uploads a `screenshots` artifact. Must print `** TEST SUCCEEDED **`.
- `.github/workflows/testflight.yml` — **manual** (`workflow_dispatch`). Signed App Store build → TestFlight (pilot). `BUILD_NUMBER = github.run_number`, so **build N = the Nth run of this workflow** (monotonic, which TestFlight requires).
- Required repo secrets: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `APPLE_TEAM_ID`, `DIST_CERT_P12`, `DIST_CERT_PASSWORD`.

### Tests (all green at build 9)
- **311 unit tests** + **5 XCUITest journeys** (first-launch/read/resume, controls+sheet, complete a short piece, add custom text, settings).
- Notable safety nets: catalog validity, localization key **parity** (LV ≡ RU) and format-placeholder parity, `ReaderPeek`, and quiz validity (verbatim quotes, complete sets).

---

## 2. Architecture

SwiftUI + `@Observable`, one `AppModel` injected into the environment. Clean layering:

```
app/OneWordAtATime/
  App/          OneWordAtATimeApp, AppModel, AppRouter, RootView, Localization(+Tables)
  Domain/       Models, Quiz/, ReaderEngine/ (Tokenizer, ReaderCore,
                ReaderSession, ReaderTiming, ReaderPeek)
  Data/         CatalogRepository, LibraryStore, Preferences, TextImporter/Validation,
                QuizRepository
  DesignSystem/ Theme (tokens), Typography, Haptics, Components/ (TideView, PivotWordView,
                WaveViews, TideTabBar, Cards, TideButtons, LottiePlayer)
  Features/     Discover, Category, ContentDetail, Reader, Library, Settings, Onboarding,
                TextEditor, Quiz
  Resources/Content/  catalog.json, texts/*.txt, quizzes/*.quiz.json
```

**Key types**
- `AppModel` — owns `CatalogRepository`, `LibraryStore`, `Preferences`, `Localization`.
- `AppRouter` — tab + per-tab navigation stacks + the full-screen reader cover.
- `CatalogRepository` — read-only bundled catalog; **language-scoped** accessors (`items(language:)`, `categories(language:)`, `featured(language:)`, `search(_:language:)`, `littleSomething(day:count:language:)`).
- `LibraryStore` — user texts, reading progress, bookmarks in one atomic `library.json`. Exposes `inProgressKeys()` and `historyKeys()`.
- `Preferences` — WPM, words-on-screen, font size, theme, punctuation pauses, keep-awake, swipe direction, hint seen, **appLanguage**, **peekEnabled**. UserDefaults-backed.

### Reading engine (pure, testable)
- `Tokenizer` — splits text into reading tokens (punctuation attaches to its word; punctuation-only tokens merge back).
- `ReaderCore` — pure value-type state machine; time injected (`now`), no timers.
- `ReaderSession` — `@Observable @MainActor` driver on top of `ReaderCore` with an injected clock.
- `ReaderTiming` — deterministic per-group display durations (WPM + punctuation/paragraph pauses).

---

## 3. Features

- **Reader (RSVP):** one word at the pivot (plumb line at 39% width, focal line at 34% height). Tap to play/pause; **swipe** sideways = speed, up/down = words on screen; a rising "tide" tracks progress. Every gesture has a button twin in **Adjust reading**.
- **Hold to peek:** press and hold the word → the surrounding sentence(s) fade in with the current word emphasised; release to return (playback pauses). Toggle in Adjust + Settings.
- **Discover:** continue-reading card, featured hero, "A little something" (daily pick), genre grid, "All reads", on-device search.
- **Category / Detail:** genre shelves; per-text detail with reading-time estimate, preview, about.
- **My Library:** your pasted texts + filters **My texts / Saved / In progress / History**. Swipe to rename/edit/delete; share.
- **Editor:** paste or type (≤20,000 chars) or import a `.txt`.
- **Settings:** **Language**, reading (speed, words, font, punctuation pauses, **peek**, keep-awake, swipe), theme, data (delete all), about (how-it-works, privacy, acknowledgements, feedback, version).
- **Onboarding:** welcome + "how it works".

---

## 4. Content

11 categories / 33 items, bundled as `catalog.json` + `texts/*.txt`, validated by
`scripts/validate_catalog.py` (counts, UTF-8/LF, no placeholders, per-genre minimums).

- **English (7 genres, 21 texts):** Sonnets, Fables, Myths, Legends, Fairy Tales, Mysteries, Microfiction — all **original**, written for the app.
- **Latvian (6):** Tautasdziesmas, Dainas — **public-domain** folk songs/dainas.
- **Russian (6):** Поэзия, Басни — **public-domain** classics (Pushkin, Lermontov, Tyutchev, Krylov, Tolstoy). *Hidden in the app for now (see §5).*

**Adding a text:** add a `texts/<id>.txt` (LF, UTF-8), add its item + category to `catalog.json`, keep ≥3 items per category, run the validator.

> Genres removed during curation (Short Stories, Poems, Haikus, Philosophical Reflections, Parables) and two dropped texts live on in git history; they are not shipped.

---

## 5. Localization

Three languages: **English, Latviešu, Русский**. Russian is fully built but
**hidden** from the picker (`AppLanguage.selectable = [.en, .lv]`) until its content
is ready; a stored Russian selection is coerced to English on load.

- **Design:** the **English string is the key**. `loc("Settings")` returns English in English mode, or the entry from `Localization.lvStrings` / `ruStrings` (keyed by the English text), with graceful English fallback. Reactive via `Preferences.appLanguage`.
- **Plurals / counts:** Latvian and Russian plural helpers (`wordsUnit`, `piecesUnit`, spoken forms) on `Localization`.
- **Content** is language-scoped separately (catalog items/categories carry a `language`).
- **Tests enforce** that the LV and RU tables have identical keys and matching `%@/%d` placeholders.

Still English-only (deferred): the "How it works" detail paragraphs, editor error
alerts, library-row meta strings, and the reader's bottom status line.

---

## 6. Narration — removed in 1.1

v1.0 shipped "listen & read": human recordings with per-word timing from forced
alignment, mp3s downloaded on demand from GitHub Release `audio-v1`. It was removed
in 1.1 (2026-12-16) along with all audio files, timing data and the network code;
the app is now fully offline. Everything is recoverable from git history (last
commit with narration: `624a160`).

**Keep the `audio-v1` GitHub release online** until v1.0 is no longer in use —
installed copies of 1.0 still download from it.

---

## 7. Repo layout (top level)

```
app/            the iOS app + its tests + fastlane + project.yml
docs/           this documentation, DESIGN_SPEC, REQUIREMENTS, status, brandbook, roadmap,
                all-texts.md
scripts/        validate_catalog.py, ci-wait.sh
site/           GitHub Pages (privacy.html, index.html)
.github/workflows/    ios-ci.yml, testflight.yml, pages
```

## 8. Privacy
Everything stays on the iPhone: no account, no tracking, no uploads of user text.
From 1.1 the app makes no network requests at all. Deleting the app
removes user texts (unless restored from an iOS backup).
