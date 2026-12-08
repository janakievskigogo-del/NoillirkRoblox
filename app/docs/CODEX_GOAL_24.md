# CODEX GOAL 24 — Noillirk Prime: no boost/burst/squeeze, silent climb, critically damped smooth swim

Game title is always **Noillirk**. Never run rojo. Only touch: `src/client/Mascots/NoillirkPrime.luau`,
`src/client/Spectacles/NoillirkPrime.luau`, Prime-only code plus the one climb `whoosh` call in
`src/client/Mascot.luau`, `src/client/Sounds.luau` (only if removing now-unused Prime sound entries), and Prime tests
(`tests/Prime18.spec.luau`, `tests/Prime22.spec.luau`, `tests/Prime23.spec.luau`, new `tests/Prime24.spec.luau`).
Every other mascot's movement must stay byte-for-byte identical in behavior. Never revert unrelated changes. Keep
`--!strict`, tabs, existing line endings. Finish with stylua on changed files, `selene src`, lune on all Prime specs and
`tests/Royal16.spec.luau` (tools in `C:/Users/Hristijan/.rokit/bin`). Report changed files and verbatim results.

## Live bug (user screenshot, gameplay post-answer climb)
A big white cloud burst appears under Prime's tail fluke on answer, Prime squeezes/jolts into a launch, and climb
SFX play. The user wants a calm, silent, buttery-smooth glide + sky-swim instead.

## 1. Remove Prime's boost (Prime only)
- `Mascots/NoillirkPrime.luau`: delete the launch effects entirely — the `LaunchFx` layer, ghost echoes, cloud-kick
  puffs (`PUFF_ROWS`, `PUFFS`, `KICK_*`, `GHOST*`, `launchEffects`), and `dashStretch` squash/stretch (stretch = 0
  always), the wind-up tuck (`prep` must not tuck the head, rotate the model, or squash the body), and the
  `flinch`/`lift` jolts on `model.Position`/`model.Rotation` during flight (keep only a gentle slow hover bob).
- Prime's `Pixel.motion` flight options (`bodyFlight`: `crouch = 4, rise = 5, pitch = -5, stopPitch = 10`) produce the
  crouch, pitch kick and brake jolt: give Prime neutral values (0) so the generic flight pose adds no jolt; Prime's
  own bank is the only lean.
- `Mascot.luau`: for Prime only, no `cheer` bounce on high tiers during the climb and no launch burst; leave all other
  mascots unchanged.
- Update Prime18/22 specs that referenced `LaunchFx`/launch effects/dash (remove those asserts; assert instead that
  Prime creates no `LaunchFx` and no frame stretch/squash or model rotation spike when `flight.launch`/`prep` change).

## 2. Silent climb
- Remove the post-answer climb SFX: the `Sounds.play("whoosh")` on climb start in `Mascot.luau` (all mascots — the
  user asked for no climb sound effects), and Prime's `primeLaunch`/`primeStop` cues in `Spectacles/NoillirkPrime.luau`
  (delete the cue logic; drop the two `Sounds.luau` entries if nothing else uses them). Keep the answer `submit` ping,
  the failed-answer balloon `pop`, the round `tick`, and the True Noillirk reveal `sting` (not climb SFX).

## 3. 30x smoother Prime glide + swim (Prime only)
- **Critically damped position**: in `Mascot.luau`, when the profile mascot is Prime, make the rendered root
  position (perch X/Y + drift + hover offsets) follow its target through a critically damped spring
  (`x'' = ω²(target − x) − 2ω x'`, ω ≈ 7 rad/s, dt clamped, sub-stepped if dt > 1/60) so the perch→lane slide right
  after answering, the drift S, the NEXT return to the perch and the card retire have no snaps, teleports or
  acceleration jerks. Snap only on first placement / layout resets (e.g. `perch(x, 0)`), never mid-flight.
- **Bank without jitter**: replace the frame-difference head velocity with the analytic swim velocity of the rendered
  head offset (d/dt of `swimX * climb` incl. the climb-blend term) and feed the gameplay drift velocity through a
  critically damped (or one-pole, τ ≈ 0.12 s) filter. Then ease the bank itself (critically damped, τ ≈ 0.08–0.12 s)
  so frame-to-frame bank change is ≤ 2.5° at 60 fps during a normal climb (live last run peaked at 6.8°/frame).
  Keep peak bank ~16–22° and sign matching on-screen lateral velocity except within a short window around a
  turnaround (|v| small); update Prime23's same-frame sign asserts accordingly.
- Keep Goal 22/23 shape: unified head-to-tail S-wave at rest-length links, wings tucked at the cheeks and phase-locked
  to ω, astrolabe centered on `Coil` rotating with `PrimeBank`, stardust from the fluke, ~1.5x uncoil, smooth recoil
  to the idle hover. Reduce Motion: static extended pose, no wave/bank/particles, position may snap.

## Spec (`tests/Prime24.spec.luau`)
(a) Prime rig has no `LaunchFx`/puff/ghost frames and launch/prep inputs cause no extra rotation, squash or offset
spike; (b) the Prime spectacle never calls `Sounds.play`; (c) bank changes ≤ 2.5° per 1/60 s frame over a full
climb with gameplay drift reversals, peak 16–22°, sign-correct outside turnarounds; (d) the critically damped follower
moves from a perch target to a lane target with no overshoot > 1 px and continuous velocity (no frame-to-frame
velocity jump > a small bound); (e) idle recoil still matches the idle coil within 1 px.
