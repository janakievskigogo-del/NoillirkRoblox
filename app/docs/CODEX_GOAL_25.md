# CODEX GOAL 25 — Noillirk Prime: no astrolabe ring anywhere + uncoil in proportion to climb progress

Game title is always **Noillirk**. Never run rojo. Only touch Noillirk Prime code: `src/client/Mascots/NoillirkPrime.luau`,
`src/client/Spectacles/NoillirkPrime.luau`, Prime-only branches in `src/client/Mascot.luau` (and, only if strictly
needed to pass an ascent-progress value to Prime, a Prime-only line in `src/client/Shop.luau` / `src/client/init.client.luau`),
plus Prime specs (`tests/Prime18/22/23/24.spec.luau`, new `tests/Prime25.spec.luau`). Every other mascot must behave
byte-for-byte the same. Never revert unrelated uncommitted changes. Keep `--!strict`, tabs, existing line endings.
Finish with stylua on changed files, `selene src`, lune on all Prime specs + `tests/Royal16.spec.luau`
(tools in `C:/Users/Hristijan/.rokit/bin`). Report changed files and verbatim results.

## 1. Delete the yellow ring (every view)
The gold ellipse around the torso is the 14 `PrimeAstrolabe` frames in `Spectacles/NoillirkPrime.luau`. Delete the
ring creation, its `pose`/`afterBody` update and anything that only existed for it (e.g. the `PrimeBank` read used only by
the ring, the `Coil` anchor if unused). Keep the pooled fluke stardust (with the Goal 24 no-backfill fix) and the canvas
growth it needs. Search the whole client (`Banner.luau`, `Shop.luau`, `PromptFrame.luau`, `Spectacles/*`, `SkyTakeover.luau`)
for any other Prime-specific gold ring/ellipse/astrolabe and remove it too (Prime only). Update the Prime18/23 specs that
asserted the astrolabe: assert instead that no `PrimeAstrolabe` (or other ring) frame exists in round, Home, Shop IDLE/CLIMB.
Prime still publishes `PrimeBank` if other Prime code needs it.

## 2. Uncoil in proportion to climb progress (no instant extension)
Today `extension` in `Mascots/NoillirkPrime.luau` chases the `PrimeLift` envelope at `1 / UNCOIL_SECONDS` (0.42 s), so
Prime is at full length almost immediately after answering / pressing CLIMB. Change it so the length follows ascent
progress:
- Derive a Prime ascent progress `p ∈ [0,1]` = fraction of the current rise completed (live round: from the ascent
  timing `Mascot.luau` already receives — `ascentAge`/`ascentAlpha`/climb envelope and the ascent's duration; trace the
  caller in `init.client.luau` to get the real duration. Shop CLIMB: the preview sequence age / its duration in
  `Shop.luau`). Publish it to the rig as a Prime-only attribute (e.g. `PrimeProgress`), 0 at perch.
- Target extension = `smootherstep(clamp(p / 0.85, 0, 1))` (resting IDLE coil at p = 0, full ~1.5x length near the top),
  then follow it with a critically damped spring (ω ≈ 6) so it never jumps, even if `p` jumps (late first render,
  dropped frames). Extension rate ≤ ~1.6 per second; at 0.1 s after the answer the body must still be within ~10 % of
  the coil.
- At the top / Tier Reveal (envelope falling, `p` ending, cancel, or Shop landing) ease back to the compact IDLE hover
  with the same spring (no snap), wave amplitude and bank fading with `climb` as today.
- The swim wave, wingbeat, bank and stardust strength scale with the current extension so the partially uncoiled body
  still swims as one unit (head, wings, body, tail together), with the gentle left/right bank (Goal 23/24 limits:
  peak 16–22°, ≤ 2.5°/frame typical), smooth rightward glide off the perch, no burst/squeeze/sounds.
- Reduce Motion: unchanged static fallback. Respect `Kit.mascotLimit`.

## Spec (`tests/Prime25.spec.luau`)
(a) No `PrimeAstrolabe`/ring frames exist after building the Prime spectacle and posing for 2 s of climb; (b) simulated
live ascent: extension at p = 0.05 ≤ 0.15, monotonically non-decreasing while p rises, ≥ 0.95 by p = 0.9, and the
per-frame extension change ≤ 1.6/60 at 60 fps; (c) a sudden p jump 0 → 0.8 does not move extension by more than 0.03
in one frame; (d) after the rise ends, the pose returns to the idle coil joints within 1 px and bank 0; (e) Shop
CLIMB preview path uses the same progressive extension.
