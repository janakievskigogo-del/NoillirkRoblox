# CODEX GOAL 22 — True Noillirk (Noillirk Prime): one unbroken ~1.5x sky-swim that faces into each turn

Game title is always **Noillirk**. Never run rojo. Only touch: `src/client/Mascots/NoillirkPrime.luau`,
`src/client/Spectacles/NoillirkPrime.luau`, Prime-only entries in `src/client/Mascot.luau`, and
`tests/Prime18.spec.luau` (+ a new `tests/Prime22.spec.luau`). Never revert unrelated changes. Keep `--!strict`,
tabs, existing line endings, house helpers (`Pixel`, `Plumage`, `Kit`, `Screen`). Finish with stylua on changed
files, `selene src`, and lune on `tests/Prime18.spec.luau`, `tests/Prime22.spec.luau`, `tests/Royal16.spec.luau`
(tools in `C:/Users/Hristijan/.rokit/bin`). Report changed files and verbatim results.

## Live bug (mid-climb, gameplay and Shop CLIMB)
- Goal 21 squeezed the swim into the Shop showcase rect: `SWIM_HEADINGS = {140,130,120,25,15,15,20,150,160,174}`
  folds the links into horizontal zig-zags and `lateStroke` bends links 7–10 back sideways, so the lower tail,
  dorsal fins and golden fluke plume lie flat/curled like the rest coil — it reads as a frozen tail tip and a
  squeezed body, not an uncoiled serpent.
- The `PrimeComet` tapered ribbon in the spectacle orbits a fixed ellipse around the core instead of the body, so it
  shows as a detached gold/grey "<" piece beside the torso.
- The head only banks ±12°, so it never reads as turning right/left.

## Target
1. **Uncoil to ~1.5x, trailing below**: as climb rises (`extension` → 1 over `UNCOIL_SECONDS`), the head + horns
   lead UP and every following link walks DOWN from it (base heading ≈ 90°, screen-down) at its exact rest length,
   steered only by the travelling lateral wave. Head-to-fluke vertical extent in full climb must be ≥ 1.45x the idle
   coil's vertical extent (measure from posed joints / fluke marker), achieved by uncoiling, never by stretching
   links (adjacent joints within 1 px of rest). It stays extended for the whole ascent (ascent/sustain) and only
   recoils as lift falls at landing/IDLE. Remove the horizontal fold headings and the sideways `lateStroke`.
2. **One unbroken wave**: lateral offset `A(s) * sin(swimWave − i*SWIM_PHASE_STEP)` with A growing toward the tail
   (clearly tens of px at the fluke); every spine segment, including the last (fluke plume + dorsal fins baked into
   the slices) must rotate with the wave — no segment whose rotation stays constant over a period. Wings stay socketed.
3. **Face into the swim**: head, horns and upper body visibly point toward the current lateral travel direction
   (use the stroke velocity, i.e. cos(swimWave)): head tilt up to ~±25–30° toward the side it is moving to, head
   leading the neck laterally; neck/upper torso lean the same way; leading-side wing raised / stronger beat, trailing
   wing swept back, wingbeat still locked to the stroke. Tilt sign must flip each half-period (right → left → right).
4. **No detached attachments**: delete the orbiting `PrimeComet` ribbon (or re-route it along the live posed spine via
   body anchors so it moves with the body). The 14-segment astrolabe ring stays centered on the torso (`Coil`) with
   its `BackgroundTransparency = 0.32`. Stardust still sheds from the `Fluke` marker. Respect `Kit.mascotLimit`/
   `PARTICLE_LIMIT`; Reduce Motion = static extended (trailing-down) pose, no wave/particles.
5. **Return to IDLE**: lift → 0 smoothly recoils to the exact idle S-coil joints, with gentle breathing across the
   whole tail (every segment moves a little in IDLE). Shop IDLE size, the 44×40 badge, shelf card and room banner
   are unchanged (keep `SHOWCASE_ART.NoillirkPrime = Rect.new(-128, -148, 111, 85)` for IDLE).
6. **Fit**: the Shop CLIMB preview is a full-screen sky, so the CLIMB silhouette may exceed the IDLE showcase rect
   downward; it must keep the same scale as IDLE and stay fully on screen at desktop and 375 px (adjust Prime's
   `CLIMB_CENTER_SHIFT` or add a Prime-only climb vertical offset in `Mascot.luau` if needed). Update Prime18 bounds
   asserts for the new silhouette. Do not regress launch dash / ghosts / cloud kick (ghost bars use posedJoints).

## Spec (`tests/Prime22.spec.luau`)
(a) full-climb head-to-fluke vertical extent ≥ 1.45x idle; (b) adjacent joints within 1 px of rest throughout;
(c) every `Spine1..Spine10` rotation varies by ≥ 4° over one swim period; (d) head tilt sign flips over a period
and matches the lateral travel direction; (e) no `PrimeComet` frame detached from the body (removed or within a few
px of the posed spine); (f) lift = 0 returns to idle coil joints within 1 px.
