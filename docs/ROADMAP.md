# One Word at a Time — Roadmap

Status as of **build 9** (1.0.0). This captures what shipped, what's next, and the
ideas we've discussed. Checkboxes: `[x]` done · `[ ]` planned.

---

## Shipped (TestFlight builds)

| Build | What |
|------:|------|
| 1 | First full app — all screens, catalog, reader; CI green; on TestFlight. |
| 2 | 10 design-review fixes (completion flood, status-bar backdrops, editor keyboard, play button, overlays, dark welcome, swipe hints, etc.). |
| 3 | **Language switcher** (EN/LV/RU) + **hold-to-peek**. |
| 4 | **Narration ("Listen")** for 4 texts (bundled audio, voice toggle). |
| 5 | **Listen & read** — synced one-word captions to the voice (Whisper timing). |
| 6 | **Forced alignment** — tight, phoneme-level word sync. |
| 7 | **Curation** — 7 genres kept; Russian hidden; **History** filter in Library. |
| 8 | **13 narrations** in a new expressive man voice (all sonnets, fables, myths, legends). |
| 9 | **On-demand audio** — recordings download on first Listen and cache; app install tiny again. |

---

## Now / next (agreed)

- [ ] **More voiceovers.** Record the remaining texts (20 without audio), incl. **Paper Lanterns** (needs re-adding if narrated — it was in a removed genre). Owner records; each new mp3 is force-aligned, uploaded to the `audio-v*` release, added to `NarrationCatalog`. Goal: audio for the whole library.
- [ ] **Latvian proofread.** Owner (native) reviews the Tautasdziesmas/Dainas starter texts and the LV UI translations; apply corrections.
- [ ] **Finish localization.** Translate the last English-only strings: "How it works" detail paragraphs (`HowItWorksCopy`), editor error alerts (`TextEditorNotice`), library-row meta, and the reader's bottom status line (`ReaderFormat`).
- [ ] **Re-enable Russian** once its content + translations are reviewed (flip `AppLanguage.selectable` back to include `.ru`).
- [ ] **On-device test passes** after each build (sync tightness, peek feel, download UX on a real connection).

## Later / candidates

- [ ] **App Store launch (v1.0):** marketing screenshots per device size, App Store description + keywords + subtitle, support URL, submit for review. (Privacy page already live.)
- [ ] **Second voice** for more texts (man/woman toggle everywhere).
- [ ] **Global/per-file sync offset** control, in case a voice reads consistently ahead/behind (quick to add if ever needed).
- [ ] **More content languages** (native public-domain or original).
- [ ] **"Word of the day" / a gentle daily nudge** (idea, privacy-friendly, no account).
- [ ] **iPad / landscape** support (currently iPhone portrait only).

## Explicitly not planned
- Accounts, tracking, ads, or uploading user text — the app stays **on-device and private**.
- TTS/synthetic narration — narration is **human-recorded** by design (synthetic was discussed and set aside).

---

## Known limitations / tech debt

- **Fraunces** display font isn't bundled yet — the app uses the system serif (New York). Bundling Fraunces later switches all display type with no code change.
- **Sonnet sync** is partly **interpolated**: the aligner emits fewer words than the text for the three sonnets, so unmatched words are evenly spaced between anchors. Close, but less exact than the prose. A different aligner pass could tighten them if needed.
- A few **strings remain English-only** in LV/RU (see "Finish localization").
- **Dropped content** (Short Stories, Poems, Haikus, Philosophical Reflections, Parables + two narrated texts) is gone from the app but preserved in git history / `recordings-archive/` if we ever want it back.

## Operational notes
- Builds ship from `main` via `testflight.yml` (manual). Build number = workflow run number.
- Audio lives on GitHub Release `audio-v1`; bump `NarrationRemote.version` + publish `audio-vN` when an existing recording changes.
- Full how-to for content, audio, localization and releases is in `docs/PROJECT.md`.
