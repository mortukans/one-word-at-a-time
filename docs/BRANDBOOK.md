# One Word at a Time — Brandbook ("Tide")

The brand is **calm, literary, unhurried**. One word rises at a time, like the tide.
Nothing shouts. The product reads like a well-made paper book that happens to breathe.

- **Name:** One Word at a Time · **Short:** "One Word"
- **Latvian:** Pa vienam vārdam · **Russian:** По одному слову
- **Design system name:** Tide · **Source of truth:** `app/.../DesignSystem/Theme.swift`, `Typography.swift` (and `docs/tokens.json`)

---

## 1. Concept & voice

- **Idea:** a reader that shows one word at a fixed point so the eye stays still. The "tide" — a gentle water line — rises as you progress.
- **Tone:** quiet, warm, literary; plain words, short sentences, a little poetry. Never salesy, never techy.
- **Signature voice device:** headlines set the **last word in medium italic** — e.g. *What will you read **today?*** (`TideHeadline`). Use sparingly, for titles.
- **Eyebrows:** 12 pt, semibold, **UPPERCASE**, tracking 1.9, accent colour (`tideEyebrow`).
- **Microcopy examples:** "All reading stays on this iPhone." · "A little something." · "The end. For now."

---

## 2. Logo & app icon

- The mark is the **word at the pivot**: a single word with the plumb-line accent, on water.
- **App icon:** Tide palette — Aqua water over Abyss ink; keep it simple, no text crammed in.
- Clear space: never place the wordmark on a busy photo; it lives on Foam, Aqua or Abyss grounds only.

---

## 3. Colour

### Brand constants (theme-independent)
| Token | Hex | Role |
|------|-----|------|
| **Aqua** | `#85CED1` | Water, the signature colour (PANTONE 14-4812 Aqua Splash, approx.) |
| **Abyss** | `#082830` | The ink. **The only text colour allowed on Aqua.** |
| **Foam** | `#F3FBFB` | The page. Never used for text on Aqua. |

**Rule:** text on Aqua/water is **always Abyss** — never white/Foam.
The **pivot** accent (the plumb-line letter and speed marker only) is a warm red/coral,
never used for body text.

### Light (default)
| Role | Hex | | Role | Hex |
|---|---|---|---|---|
| background | `#F3FBFB` | | primaryText | `#082830` |
| surface | `#FFFFFF` | | secondaryText | `#3F5F66` |
| surfaceElevated | `#DDF1F2` | | accentText | `#1C6F76` |
| tint | `#BFE6E8` | | actionFill | `#082830` |
| water | `#85CED1` | | onAction | `#F3FBFB` |
| waterDeep | `#6DC0C4` | | pivot | `#D93A1E` |
| waterCrest | `#BFE6E8` | | border | `#DDF1F2` · danger `#B3261E` |

### Dark
| Role | Hex | | Role | Hex |
|---|---|---|---|---|
| background | `#06191E` | | primaryText | `#F3FBFB` |
| surface | `#0B2A31` | | secondaryText | `#A9C7CB` |
| surfaceElevated | `#103940` | | accentText | `#85CED1` |
| tint | `#14505A` | | actionFill | `#85CED1` |
| water | `#14505A` | | onAction | `#082830` |
| waterDeep | `#0B333B` | | pivot | `#FF7A5C` |
| waterCrest | `#1C6F76` | | border | `#14505A` · danger `#FF8A80` |

### Sepia
| Role | Hex | | Role | Hex |
|---|---|---|---|---|
| background | `#F5ECDD` | | primaryText | `#2A2118` |
| surface | `#FBF6EC` | | secondaryText | `#5E5142` |
| surfaceElevated | `#EADFCB` | | accentText | `#1C6F76` |
| tint | `#BFE6E8` | | actionFill | `#2A2118` |
| water | `#85CED1` | | onAction | `#F5ECDD` |
| waterDeep | `#6DC0C4` | | pivot | `#C2371C` |
| waterCrest | `#BFE6E8` | | border | `#EADFCB` · danger `#B3261E` |

---

## 4. Typography

- **Display / serif:** **Fraunces** when bundled, otherwise the system serif (New York). *Fraunces is not bundled yet — bundling it later switches every display style with no code change.*
- **Interface:** **SF Pro** (system), follows Dynamic Type.
- **The reader word** does NOT follow Dynamic Type — it has its own S / M / L.

| Style | Size / weight | Use |
|---|---|---|
| Display XL | 56, regular, tracking −3% | hero headlines |
| Display L | 38, regular, tracking −2% | screen titles |
| Section | 24, medium | section headers |
| Preview | 18, regular (line-spacing 6) | text previews |
| Button | 17, semibold | buttons |
| Body | 16, regular | body |
| Label | 15, semibold | row titles |
| Meta | 13, regular | metadata |
| Eyebrow | 12, semibold, uppercase, tracking 1.9 | eyebrows |
| Reader word | **40 / 50 / 62**, medium | the one word (S/M/L) |
| Reader group | 40, medium | 2–5 words on screen |

---

## 5. Layout, shape & geometry

- **Spacing:** 4 / 8 / 12 / 16 / 24 / 32; screen margin **24**.
- **Radii:** control 18 · card 24 · hero 32 · sheet 36 · pill 999.
- **Touch target** ≥ 44; primary button height 58.
- **Tab bar:** a **floating pill**, 64 pt tall, 34 pt above the bottom edge; active tab expands into an Aqua capsule with icon + label.
- **Reader geometry:** pivot letter at **39%** of width; word line at **34%** of height; 4 pt progress line; the tide rises from ~92% to ~42% as you read.
- **Shadows:** only white cards (soft, 6% Abyss) and floating elements (30% Abyss) carry shadow. Everything else is flat.

---

## 6. Motion

Gentle, spring-based, never flashy.
- **Tide rise:** spring (response 0.6, damping 0.85), once per group.
- **Controls fade:** ease-out 0.25 s; auto-hide after 3 s while playing.
- **Press:** scale to 0.96, ease-out 0.12 s.
- **Tab capsule:** spring (0.35 / 0.8).
- Respect **Reduce Motion** (gestures still have button twins; animations drop).

## 7. Illustration & sound
- **Illustration:** Lottie water/paper animations (ripples, waves, a paper boat, a bookmark splash). Keep them subtle and in-palette.
- **Narration voice:** warm, unhurried human reading with natural pauses — the same calm as the visuals. (See `PROJECT.md` §6.)

## 8. Do / Don't
- **Do** keep whitespace generous; let one idea breathe per screen.
- **Do** put Abyss text on Aqua; use the pivot red only for the plumb-line letter/speed marker.
- **Don't** put white/Foam text on Aqua. **Don't** add bright accent colours outside the palette.
- **Don't** shout — no exclamation-heavy copy, no hard sell, no dense UI.
