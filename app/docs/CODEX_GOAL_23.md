# CODEX GOAL 23 — Noillirk Prime: whole-body bank + one unified head-to-tail S-wave

Game title is always **Noillirk**. Never run rojo. Only touch `src/client/Mascots/NoillirkPrime.luau`,
`src/client/Spectacles/NoillirkPrime.luau`, Prime-only code in `src/client/Mascot.luau`, and
`tests/Prime18.spec.luau`, `tests/Prime22.spec.luau` (+ new `tests/Prime23.spec.luau`). Never revert unrelated
changes. Keep `--!strict`, tabs, existing line endings, house helpers. Finish with stylua on changed files,
`selene src`, lune on Prime18/Prime22/Prime23/Royal16 (tools in `C:/Users/Hristijan/.rokit/bin`). Report changed
files and verbatim results.

## Live bug (gameplay post-answer climb, user screenshot)
Prime points rigidly straight up while the whole rig slides sideways, and only the lower half of the tail swings.
Root causes in the current code:
1. Gameplay moves the whole mascot along a slow lateral S (`init.client.luau` `driftOffset` → `mascot.drift(x)` →
   `Mascot.luau` `driftX`/`driftVel`), but Prime ignores that lateral velocity, so it slides upright.
2. `Mascot.luau` applies the generic climb lean `body.Rotation = ... - tilt` (≈ −9° at full climb) to every mascot,
   so Prime holds a fixed lean instead of banking with its motion (Star Angler already cancels it while weaving).
3. `Mascots/NoillirkPrime.luau` `pose()`: `swimX = (17 + 35 * s ^ 2) * ...` puts almost no lateral motion in the
   neck/upper torso and most in the tail, and `SWIM_PHASE_STEP = 0.40` over 10 links spans only ~2/3 of a
   wavelength, so the upper body reads as a vertical stick while the tail shakes on its own. Only the head banks.

## Target (reference: BANK & SWIM RIGHT / BANK & SWIM LEFT / UNIFIED S-WAVE PATH)
1. **Whole-body bank from real lateral velocity.** Each frame compute the creature's on-screen lateral velocity
   `v = internal swim vx (head lateral offset derivative, × stage scale) + gameplay driftVel` (Shop: driftVel = 0).
   Pass driftVel from `Mascot.luau` to the Prime rig the same way as the existing `PrimeLift` attribute (e.g.
   `PrimeDriftVel` in screen px/s, 0 when stale > 0.5 s, in the Shop, or under Reduce Motion). Bank angle
   `bank = 20° * tanh(v / v0)` (choose v0 so normal strokes reach ~16–24°), clamp ±24°, smoothed (no snaps),
   faded in/out by the climb blend. Positive bank (clockwise, head toward upper-right) when v > 0, negative when
   v < 0. Apply the bank by rotating the WHOLE posed chain (all spine joints, head, both wing sockets, fluke) about
   the upper torso (between Spine1 and Spine3), so head, horns, wings, torso and tail tilt together. Head keeps its
   screen-space correction (Goal 22 `HeadArt`) so its rendered tilt = whole-body bank (+ at most ~6° extra lead)
   and always has the same sign as v. For Prime only, cancel the generic `- tilt` lean while climbing (as Star
   Angler does via `tilt * weave`), so the only lean is the velocity bank.
2. **One unified traveling wave.** Delete the tail-heavy `s ^ 2` amplitude and any extra tail-only oscillation.
   Every joint `i = 1..N` uses one wave: `lateral_i = A(s_i) * sin(ω t − i * φ)` with `A(s)` nearly even from neck
   to fluke (e.g. `A0 * (0.85 + 0.35 * s)`, neck already clearly moving, tens of model px), and `φ` chosen so the
   body spans about ONE full wavelength (≈ 2π / SEGMENTS) — a natural S like the reference, never a straight stick.
   The head's own lateral path is `A0 * sin(ω t)`, so the head leads and each segment follows its path. Walk the
   links at rest length (existing link walk) and orient every segment/fin/spike along its local tangent from
   `posedJoints[i]` → `posedJoints[i+1]` (no kinks, no split joints; adjacent joints within 1 px of rest). Keep the
   ≥ 1.45x uncoiled length from Goal 22 and the downward trail (head up, fluke below).
3. **Wings + ring unified.** Wingbeat sweep stays phase-locked to ω (downbeat at each lateral center crossing),
   both roots stay tucked under the cheeks (Goal 22 socket), and they bank with the body. The astrolabe ring in
   `Spectacles/NoillirkPrime.luau` stays centered on `Coil` and its ellipse rotates by the upper-mid torso bank
   (expose the bank from the rig, e.g. a `PrimeBank` attribute in degrees on the model, read in the spectacle).
4. **Return / fallbacks.** Landing/IDLE blends bank → 0 and the chain back to the resting S-coil (exact idle joints).
   Reduce Motion: static extended pose, bank 0, no wave/particles. Respect `Kit.mascotLimit`. Do not regress the
   launch dash, ghosts, cloud kick, stardust, Shop IDLE size/fit (desktop + 375 px), badge/card/banner.

## Spec (`tests/Prime23.spec.luau`)
(a) Over one stroke the world head tilt and the Spine1–Spine3 average world rotation both have the sign of the
lateral velocity whenever |v| is meaningful, with magnitude 16–24° at peak; (b) with a constant external
`PrimeDriftVel` > 0 and the internal stroke near its turnaround, bank is positive (drift is honored); (c) the
per-joint lateral offsets fit one sine with phase increasing monotonically head→tail and amplitude ratio
neck:tail ≥ 0.6 (no tail-only shake); (d) the posed spine spans ≥ 0.8 wavelengths; (e) adjacent joints within 1 px
of rest; (f) ring rotation tracks the published bank; (g) lift = 0 returns to idle joints within 1 px, bank 0.
