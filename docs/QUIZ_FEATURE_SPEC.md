# "What was it about?" — Quiz feature specification

Version 1.0 · 2026-12-06 · Extends `DESIGN_SPEC.md` ("Tide") and the requirements document.

Canvas (boards Q1–Q4 and the updated S06 Completion, in row 02):
https://claude.ai/artifact/NhVZabo8q89ho95G9xpGDd

All colours, type styles, radii and motion names below are the existing Tide tokens (`tokens.json`,
`Theme.swift`). Nothing new is added to the palette except one tint, listed in §6.

---

## 1. What it is

After finishing a text, the reader can take a short multiple-choice quiz about its contents:
3, 6 or 9 questions. It is optional, untimed, private, and never blocks anything.

**Flow:** Completion → Q1 Choose length → Q2 Question (× N, each with feedback) → Q4 Result →
Read again / Try other questions / Back to library.

**Not in scope:** timers, streaks, points, leaderboards, sharing, speed-comprehension claims,
network calls, AI-generated questions.

## 2. Where questions come from (decision needed, see §10)

The app is offline with no AI, so questions are **authored and bundled** with each built-in text.

- Each built-in text ships up to 9 questions in three **sets** of 3 (`set` 1, 2, 3). Every set has one
  question from the beginning, one from the middle and one from the end of the text.
- **3 questions** = one set. **6** = two sets. **9** = all three.
- "Try other questions" at length 3 or 6 uses the sets least recently shown. At 9 it reshuffles
  answer order only.
- Questions are shown in the order their answers occur in the text. Answer options are shuffled on
  every attempt.
- A text may ship fewer than 9 (haiku, microfiction). Offer only the lengths it can fill: 3 needs 3,
  6 needs 6, 9 needs 9. With fewer than 3 questions the button is hidden.
- **User-added texts have no quiz in v1.** The button does not appear on their completion screen.

## 3. Entry point — S06 Completion (updated)

Bottom stack, top to bottom, 24 pt side margins, 34 pt bottom inset:

| Element | Style |
|---|---|
| **What was it about?** | Pill 58 high, full width. Fill `background` (Foam), text `primaryText` 17 Semibold, droplet icon 18×20 (aqua fill, Abyss 2 pt stroke) left of label, shadow `0 8 20 14% Abyss`. |
| 10 pt gap | |
| Read again | Unchanged primary pill (Abyss). |
| Back to library | Unchanged text link. |

Read again stays the primary action; the quiz button is the lighter of the two pills.
Hidden when the text has no quiz (§2). Dark theme: fill `surfaceElevated`, text `primaryText`.
VoiceOver label: "What was it about? Take a short quiz."

The same button also appears on **S03 Content detail** for a text already marked Read, as a text link
under the main button: "What was it about?" (not drawn; same link style as "Read from beginning").

## 4. Screens

### Q1 — Choose length

- Presented as a full-screen cover over Completion. Close (44 pt, top right) and "Not now" both
  return to Completion.
- Eyebrow: text title. Title (Display XL 44/46): "What was it *about?*"
- Body: "A few quiet questions about what you just read. No timer. Nothing is shared."
- Label "How many questions?" then three option cards, 92 high, radius 24, 10 pt gap:

| Numeral | Name |
|---|---|
| 3 | A glance |
| 6 | A closer look |
| 9 | The whole story |

- Card: italic light numeral 60 pt, name 17 Semibold (no time estimate), and a cluster of N droplets on the
  right. Unselected: white, Abyss text. Selected: Abyss fill, Foam text. Single selection, default 3
  (or the last length the user chose). Unavailable lengths are not shown.
- Primary button: "Begin · N questions".

### Q2 — Question

- **Top row (y 56):** Close · step droplets · "2 / 3".
  - One droplet per question, 16 pt, 10 pt gap, 2 pt Abyss outline. Current = aqua fill.
    Right = Abyss fill. Missed = Foam fill. Upcoming = empty. For 9 questions use 12 pt droplets, 8 pt gap.
- **Eyebrow:** "Question 2 of 3". **Question:** Fraunces 30/36, reserve three lines (108 pt) so the
  answers do not jump between questions.
- **Answers:** four buttons, min height 62, radius 20, 10 pt gap, italic letter A–D, text 16 Medium,
  wraps to two lines. White fill, no border.
- **Tide:** the reader's water sits at the bottom and rises only on a correct answer:
  height = 70 + 300 × (correct ÷ total), `tideRise` spring. It may pass behind the lower answers.
- No Next button until an answer is chosen. One tap commits; there is no confirm step and no
  changing the answer.

### Q3 — Feedback (same screen, after a tap)

| Row | Fill | Border | Text | Icon |
|---|---|---|---|---|
| Correct answer | Abyss | Abyss | Foam | aqua check, right |
| Chosen and wrong | `#FBE4DE` | `danger` 2 pt | Abyss | `danger` cross, right |
| Other rows | white, 55% opacity | — | Abyss | — |

- Feedback card under the answers (white, radius 20): verdict in 15 Bold, then the line of the text
  that settles it in Fraunces italic 16/23, Slate.
  - Right: "That's it."
  - Wrong: "Not quite. It was "<correct answer>"."
- Primary button appears: "Next question", or on the last question "See how it went".
- Haptics: light impact on right, none on wrong. No sound. No red flash, no shake.
- Right and wrong are never colour-only: each has its own icon, fill lightness and wording.

### Q4 — Result

- **Pool:** 190 pt white circle with the tide inside filled to the score (height = score × diameter),
  animated from empty in 1.2 s. Score over it: Fraunces 84 numeral + italic "of N".
  Reuse `wave_loop` for the surface.
- **Headline (Display L):**

| Score | Headline | 
|---|---|
| 100% | All of it *stayed.* |
| 50–99% | Most of it *stayed.* |
| below 50% | Worth a second *read.* |

- Sub-line: "Read at 250 WPM, one word at a time." (the speed the text was finished at; if the speed
  changed mid-read, show the last speed).
- **Recap card:** one row per question, check or cross, a short statement of what was asked
  (`recap` field), and for missed ones "It was "<correct answer>"". Scrolls inside the page for 6 and 9.
- **Actions:** Read again (primary) · Try other questions · Back to library.
- Success haptic only at 100%.

## 5. Behaviour and data

- A quiz attempt lives in memory until the result screen. Closing mid-quiz discards it without a
  confirmation.
- Persist per text: best score, last score, last length, date, and which sets were shown last.
  Store with reading progress; "Delete all my texts and progress" clears it.
- Optional, small: on S02/S03 a text with a result shows "Quiz 2/3" next to "Read". Not drawn.
- Backgrounding during a quiz keeps the attempt; process death discards it.
- Content validation (add to `validate_catalog.py` and unit tests): every question has exactly four
  distinct answers, one `correctIndex` 0–3, a non-empty `quote` that appears verbatim in the text,
  `set` in 1–3, and sets are complete in threes.

## 6. Tokens added

| Token | Light | Dark | Sepia | Use |
|---|---|---|---|---|
| `missTint` | `#FBE4DE` | `#3A1A14` | `#F3D9CC` | Fill of a chosen wrong answer |

Everything else is existing: `danger` for the cross and border, `actionFill` for the correct row.

## 7. Accessibility

- Each answer is a button: "A. On a station platform". After answering, VoiceOver focus moves to the
  feedback card, which reads verdict then quote; correct and chosen rows gain "correct answer" /
  "your answer" in their labels.
- Step droplets are one element: "Question 2 of 3, 1 correct so far".
- Result pool is one element: "2 of 3 correct".
- All targets are 44 pt or more; question and answers scale with Dynamic Type and the page scrolls.
- Reduce Motion: tide and pool jump to their level.

## 8. Authoring guidance for the questions

- Ask about what happens, who, where, and concrete images. Avoid trick questions and "which word
  came after".
- Wrong answers must be plausible and the same length and shape as the right one.
- The `quote` is a single sentence or line, copied exactly.
- `recap` is a noun phrase of six words or fewer: "What the old man was holding".
- For poems, ask about images and turns, not interpretation.

## 9. Build checklist

1. `QuizModels.swift` + catalog loading and validation.
2. Completion button with availability rule.
3. Q1 → Q2/Q3 → Q4 with the selection rules in §2.
4. Persistence and reset.
5. Tests: set selection for 3/6/9 and "other questions", shuffle keeps the correct answer tracked,
   texts with fewer than 9 questions, user texts show no button, validation failures.

## 10. Decisions for the owner

1. **Quizzes for the user's own texts.** Not possible offline without AI. Options: none (this spec),
   or a later version that sends the text to an AI service, which changes the privacy promise and the
   App Privacy answers.
2. **Who writes the questions.** Up to 9 per text × 36 texts = up to 324 questions to author and check.
3. **Show quiz results in lists** ("Quiz 2/3") or keep them only on the result screen.
