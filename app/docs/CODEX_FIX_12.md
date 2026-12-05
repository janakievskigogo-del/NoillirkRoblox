# CODEX FIX 12 — single review + targeted fix pass after the Goal 12 Studio playtest

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers. Smallest complete diff. Finish with `stylua` on changed files, `selene src`, every `tests/*.spec.luau` via
lune; report changed files and verbatim results.

## 1. Review (read `docs/CODEX_DIFF_12.patch`, spec `docs/CODEX_GOAL_12.md`)
Find real bugs in the Goal 12 diff (runtime/strict errors, GUI leaks, budget breaches, Reduce Motion, HUD layering,
capsule-shaped rounded frames, IDLE != CLIMB size). Write findings to `docs/CODEX_REVIEW_12.md` (max 10, ranked),
then fix each real one.

## 2. Playtest findings (desktop 1607x753, Shop CLIMB) — fix all
Already fixed by Claude, keep: `Kit.pixelCrescent` bands were fully transparent (no `BackgroundTransparency = 0`) so
every pixel crescent (Moon Fisher sky moon, Star Angler globe moon, banners) was invisible.
P1. **Noillirk Prime body reads as a broken dotted stick.** The 10 segments are thin with visible gaps. Make the
serpent body continuous and thick: overlapping segments (each wider than SPACING so neighbours overlap by ≥3px),
tapering thickness head→tail (~14px behind the head down to ~6px before the fluke), unbroken 1px dark outline, the
white segmented underbelly visible along the whole length. Keep the travelling-wave slither and shoulder wings.
P2. **Prime "Sea of Clouds" looks like a city skyline** — hard rectangular columns with flat yellow bars. Rebuild the
waves from rounded cloud puffs: each wave = a row of overlapping SQUARE discs (UICorner 0.5, equal W/H so they are
circles) whose centres ride the crest curve, so the top edge reads as soft rolling billows; fill under the crest
with a vertical gradient (trough `#1E293B` → body `#38BDF8`/`#BAE6FD`); foam = small round white/gold puffs on the
crests, not flat bars. Same for the Prime banner (`Banner.luau` `drawSeaOfClouds`). Stay in budget.
P3. **Void Core gravity lines are straight diagonals to the corners** (an X), and the dotted lensing rings are faint.
Make the gravitational lines genuinely CURVED arcs (8+ segments each, bending around the upper and lower
hemispheres and pulling inward to the singularity, like `docs/ref12_3b_blackhole_ref.webp`), and raise the dotted
ring visibility (transparency ≤ 0.4). The enlarged oval currently touches the IDLE/CLIMB controls — cap its height
so it clears the stage controls by ≥ 16px.
P4. **Phoenix fire particles barely visible** — embers are tiny, few and pale. Make them read as fire: more vivid
orange/yellow/red (whites only in the hottest core), sizes 3–9px, flame tongues as taller 2:1 pixel shapes, and
ensure ~40 total visible across full screen + body. Keep the warm tint and rays.
P5. **Star Angler rod/line hard to see** — the angled overhead rod and the dotted line to the golden lure are dark
on the purple body. Make the rod a lighter outlined colour (gold/cream with 1px dark rim) and the dotted line bright
cream so the rod → line → golden star-lure reads like `docs/ref12_8_starangler_classic.png`.
P6. **Astral Sovereign far wing** — verify both wings root at the shoulders (behind the silver chest/neck), not near
the hindquarters or tail; fix if the far wing's root or sweep lands behind the body midpoint.
