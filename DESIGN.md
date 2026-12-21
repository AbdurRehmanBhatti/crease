# Design System — Crease

## Philosophy
Crease is an outdoor-legible, Apple-Sports-inspired broadcast cricket interface. Crisp cool-stone daylight utility cards are anchored by high-contrast obsidian broadcast hero slabs (`#101417`) for live matches, Match Center scoreboards, Pre-Match countdowns, and victory banners, while night matches shift smoothly onto an elevated obsidian canvas. Every surface is solid and GPU-light so frames stay locked at 60–120fps on budget Android devices.

## 3-Tier Surface Hierarchy
1. **Tier 1 — Broadcast Hero (`heroSurface`):** High-contrast obsidian slab (`#101417` light / `#181E23` dark) with crisp white `Barlow` tabular numerals (`#F6F8FA`), cool silver metadata (`#A2ACB5`), and vivid live green (`#20C27C`). Reserved strictly for Live Match cards, Match Center Hero Scoreboard, Pre-Match Countdown, Tournament Champion Banner, and Match Complete Victory Header.
2. **Tier 2 — Elevated Daylight Card (`surfaceGlass`):** Pure `#FFFFFF` (light) / `#15191C` (dark) with `1px` hairline borders and a `MaterialType.transparency` ink layer so every nested `InkWell` renders crisp `InkSparkle` ripples.
3. **Tier 3 — Recessed Metric Tray (`surfaceRecessed`):** Cool stone `#EDF1F3` (light) / `#111518` (dark) with subtle hairlines for compact inset stat tiles (Scoring Breakdown, secondary counters).

## Color Roles

### Light Theme (Primary Daylight Scheme)
| Role | Hex | Usage |
|---|---|---|
| Ground | `#F4F6F7` | Primary screen canvas |
| Broadcast Hero | `#101417` | Live cards, Match Center hero, Pre-Match countdown, Victory banner |
| Elevated Surface | `#FFFFFF` | Completed cards, crease table, bottom sheets |
| Recessed Metric Tray | `#EDF1F3` | Inset stat tiles & chart breakdown blocks |
| Key / Control Fill | `#F6F8F9` | Keypad tiles, input fills |
| Ink Primary | `#101315` | Score numerals, active player names, headings |
| Ink Secondary | `#5D666E` | Overs, run rates, metadata, captions |
| Hairline | `#E2E6E9` | 1px surface and control borders |
| Hairline Subtle | `#ECEFF2` | Row dividers and nav bar rule |
| Pitch Green (Accent) | `#0B7A4B` | Live status, striker bar, `4` & `6` keys, primary CTA |
| Hero Accent Green | `#20C27C` | Live dot, chase/result readout on obsidian hero slabs |
| Wicket Red | `#C22B3B` | `W` ball badge, `Wicket` and `Run out` controls (≥ 5.4:1 AA on `#FDF0F1`) |
| Milestone Gold | `#8A5D0A` | Match MVP, Player of the Match, `50` / `100` / `5W` badges, Champions (≥ 4.9:1 AA on `#F9F2E2`) |
| Chart Secondary | `#3A5A78` | Multi-innings comparison series |

### Dark Theme (Night-Match Obsidian Scheme)
| Role | Hex |
|---|---|
| Ground | `#0D0F11` |
| Broadcast Hero | `#181E23` |
| Elevated Surface | `#15191C` |
| Recessed Metric Tray | `#111518` |
| Key / Control Fill | `#1E2327` |
| Ink Primary | `#F4F6F8` |
| Ink Secondary | `#8E98A1` |
| Hairline | `#262C31` |
| Pitch Green | `#19A96B` |
| Wicket Red | `#EC5463` |
| Milestone Gold | `#E5BA5C` |

## Typography
- **UI & Headings:** `Plus Jakarta Sans` (`google_fonts`) in sentence case with crisp weight hierarchy (`w500`, `w600`, `w700`).
- **Scoreboard & Numeric Figures:** `Barlow` (`google_fonts`) with `FontFeature.tabularFigures()` enabled on scores, overs, run rates, keypad digits, and codes so numerals never shift mid-over.
- **Live Score:** `60sp` bold (`w700`) for runs paired with `46sp` medium (`w500`) muted `/wickets`.

## Shape & Elevation Scale (`CreaseRadius`)
- **Sheets (top):** `24dp`
- **Cards:** `16dp`
- **Controls, Inputs, Buttons & Keypad Tiles:** `12dp`
- **Badges & Tags:** `8dp`

## Motion, Interactivity & Haptics
- **Tactile Feedback:** `GlassSurface` and `CreaseBottomNav` wrap content in `Material(type: MaterialType.transparency)` so `InkWell` ripples render visibly everywhere; `CreasePressable` adds `0.90–0.985` scale feedback on tap.
- **Interactive Data:** Worm & Manhattan charts support tap and horizontal-drag scrubbing with live numeric readouts; Overs ball badges expand inline delivery details; Match Center Overview MVP/Top Performers/Squads, Team Recent Form chips, and Tournament Standings rows all drill directly into player, match, or team hubs.
- **Broadcast Event Cues:** Live score numerals roll in with a `220ms` slide + scale transition (`easeOutCubic`). Peak moments (`FOUR`, `SIX`, `WICKET`, `50*`, `100*`, `50/100 PARTNERSHIP`, `HAT-TRICK`) trigger a non-blocking floating Broadcast Event Pill (`1.4–2.0s`), and tight chases (`RRR ≥ 10` or `≤ 12` balls left) elevate chase-pressure styling.
- **Reduced Motion & Haptics:** Every animated widget respects `MediaQuery.disableAnimationsOf(context)`. Haptics use `lightImpact` on normal runs, `mediumImpact` on `4` and `6`, `heavyImpact` on `Wicket`, and `selectionClick` on tab switches, chart scrubbing, ball inspection, undo, strike swap, and extras.
