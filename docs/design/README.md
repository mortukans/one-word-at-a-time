# One Word at a Time — Design hand-off ("Tide")

Everything a developer needs to build the look and motion of the app.

**Start here:** the live design canvas — https://claude.ai/artifact/NhVZabo8q89ho95G9xpGDd
All 19 boards, animated. Press Play on *S00 Welcome* to click through the flow; *S06 Reader — live* really reads.

## What is in this folder

| Path | What it is | Goes where in the repo |
|---|---|---|
| `DESIGN_SPEC.md` | The full specification: idea, colour, type, every screen, reader geometry, motion, accessibility, open decisions | `docs/DESIGN_SPEC.md` |
| `tokens/tokens.json` | All design tokens for Light, Dark and Sepia, plus reader and motion constants | `docs/` (source of truth) |
| `swift/Theme.swift` | The tokens as SwiftUI (`TidePalette`, `TideFont`, `TideMotion`, primary button style) | `DesignSystem/` |
| `swift/ReaderVisuals.swift` | Pivot word view, tide view, Lottie file names | `Features/Reader/` |
| `lottie/*.json` | 8 Lottie animations (vector, 60 fps) | `Resources/Lottie/` |
| `lottie/preview.html` | Open in a browser to watch all 8 (needs internet for the player script) | — |
| `lottie/build_lottie.py` | The script that generates the Lottie files; edit colours or timing and re-run | `scripts/` |
| `icon/` | App icon, Light / Dark / Tinted, SVG + 1024 px PNG, square with no baked corners | `Assets.xcassets/AppIcon` |
| `canvas-source/` | Source of each canvas board, for exact pixel values (inline CSS) | reference only |

## Status

- Lottie files: generated and rendered frame-by-frame to check them. Not yet tested inside lottie-ios on a device.
- Swift files: written to match the tokens. **Not compiled** — there is no Xcode here; expect small fixes on first build.
- Colours: text pairs checked against WCAG (results in `DESIGN_SPEC.md` §2 rules).
- Sample titles and story text on the canvas are mock-up copy, not the final 36 pieces.

## Four decisions for the owner

See `DESIGN_SPEC.md` §10: bundled Fraunces font, adding lottie-ios, dark/sepia Lottie colours, final content.
