# CODEX GOAL 18 — anatomical Astral Sovereign + black starry CLIMB, Prime slither + distinct pixel clouds + full-lifecycle cloud waves, Coming soon X

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers (`Pixel`, `Plumage`, `Kit`, `Screen`, `Ui`, `Theme`). Procedural pixel GUI only, no new asset ids. Smallest
complete diff in YOUR package's owned files only — other workers edit other packages concurrently in this checkout;
never revert changes you did not make. Finish with `stylua` on changed files, `selene src`, and every
`tests/*.spec.luau` via lune; report changed files and verbatim results. Keep CLIMB size = IDLE size, pooled caps
(`Kit.mascotLimit` 240 active GUI objects per mascot incl. spectacle, `PARTICLE_LIMIT` 65, `SkyTakeover.activeLimit`
90 per scene), Reduce Motion fallbacks, 1px dark outlines, 3D pixel shading (hi/main/lo ramps). Zero circles
(`UICorner` 0.5), zero stair-step rectangle slabs. `ColorSequence` max 20 keypoints. Every object pooled and released
on teardown. Must fit Shop stage (desktop + 375px), the bottom-strip card (`tests/ShopCards.spec.luau`) and the 44×40
badge.

References in `docs/`: `ref18_1_astral_now.webp` (Astral now — BROKEN: both wings merged into a tall purple blob
above the head, snowman-puff chest, giant yellow L-shaped boots, blurry purple rectangle CLIMB backdrop),
`ref18_2_griffin_sheet.png` (anatomy target: side-view griffin poses — eagle head, white neck ruff, lion body, wings
rising from the shoulders, folded/spread/glide), `ref18_3_coming_soon.png` (Home "Coming soon..." card),
`ref18_4_prime_clouds_now.png` (Prime CLIMB now — flat merged white wall floor, small waves; red marks = wrong),
`ref18_5_snake_model.webp` + `ref18_6_snake_wave.webp` (snake locomotion: travelling curvature wave along the body,
crests moving head→tail).

## Package A — Astral Sovereign griffin (model gpt-6.2-sol high)
Owned: `src/client/Mascots/AstralSovereign.luau`, `src/client/Spectacles/AstralSovereign.luau`,
`src/client/Mascot.luau` (ONLY AstralSovereign entries), `src/client/Banner.luau` (ONLY the AstralSovereign entries),
`tests/Royal16.spec.luau` (ONLY Astral asserts), new `tests/Astral18.spec.luau`.

A1. Delete the current Astral body build and rebuild a fierce side-view griffin per ref18_2: eagle head with sharp
golden beak, glowing eye, feathered neck ruff (starlight white-pink); deep feathered chest flowing into a lean,
muscular lion torso and rounded haunch (NOT a round puff); 4 properly proportioned legs (~40% body height): front =
scaly eagle legs with small sharp gold talons, back = lion legs with bent hock and paws (no L-shaped boots, gold only
on the claws); long lion tail with tuft.
A2. Two clearly separate wings: Left (far) wing and Right (near) wing, each rooted at its own shoulder socket on the
back, behind/over the shoulders — never merged, never stacked above the head. Each wing = shoulder arm + outer
feather panel (outer placed from the arm's rotated wrist every frame, 0 px seam), layered 3D-pixel feathers
(coverts/secondaries/primaries). Flap spreads them wide up and back; glide tucks them. Far wing darker and offset so
both read separately at all times.
A3. Palette `#000868 #3C0784 #9A3FB3 #DE3CD4 #FCE7F6`, 1px dark outline, scattered glowing stars on plumage,
luminous comet tail streaming stardust, orbiting 3-star halo above the head. IDLE gentle breathing + slow flap;
CLIMB strong flaps, legs tucked.
A4. Spec: wing sockets distinct (left/right shoulder x differ ≥ 6 px, neither wing's top above the head top by more
than its own span), seam gap 0 px, 4 legs present, bounds fit card/badge/stage, teardown releases everything.

## Package B — Noillirk Prime slither + CLIMB scenes (model gpt-6.2-sol high)
Owned: `src/client/Mascots/NoillirkPrime.luau`, `src/client/Spectacles/NoillirkPrime.luau`,
`src/client/Mascot.luau` (ONLY NoillirkPrime entries), `src/client/SkyTakeover.luau` (`prime` and `astral` scenes +
their recipe entries only), `src/client/Spectacles/Kit.luau` (cloud helpers only), `tests/Royal16.spec.luau` (ONLY
Prime asserts), `tests/Scenes16.spec.luau`, `tests/SkyTakeoverScenes.spec.luau` (prime/astral only), new
`tests/Prime18.spec.luau`.

B1. **Travelling-wave slither.** Prime's body from neck to tail tip is a chain of 10-14 segments placed along a spine
whose lateral offset is `A(s) * sin(k*s - w*t)` (s = arc length from the head, crests travel head→tail as in
ref18_5/6; amplitude grows slightly toward the tail; each segment rotated to the local tangent). Every frame re-pose ALL
segments so the wave visibly travels; IDLE ~0.5 Hz small A, CLIMB faster with larger A and full tail-tip whip. Head
counter-sways (small opposite phase). Wings ride on the shoulder segment as single rigid pieces flapping in sync with
the wave (no split, 0 px seam). Spec: sample two times and assert the crest index moved toward the tail, and that
every segment moved.
B2. **Distinct pixel clouds** replace the flat white wall/single-line floor (`Kit.cloudSea`): 3 depth layers
(back/mid/front) of separate overlapping cumulus puffs, each a pixel sprite with 1px darker outline, bright white
sunlit top highlight, `#CBD5E1`/`#94A3B8` shaded underbelly; back layer smaller/dimmer, front larger. Gaps between
puffs so each shape reads against the dark `#090D26` night sky. Slow parallax drift per layer.
B3. **Cloud waves**: noticeably larger (≈1.6-2× current), spawned at seeded-random x and random 0.6-3 s gaps, each
animating the full lifecycle: form/swell (mound grows out of the cloud layer) → rise & pitch (crest rises and leans
forward) → curl (crest hooks over into a barrel) → break & collapse (crest falls forward and sinks back into the
clouds) → pool/respawn. Implement as a multi-frame pixel sprite sequence or per-column height profile — not a single
sprite bobbing. Reduce Motion: static clouds + 2 static waves. Budget ≤ 90.
B4. **Astral CLIMB backdrop**: remove the nebula mist/cloud rectangles entirely. Clean black `#05070D` background
(opaque) with ~25-35 crisp twinkling pixel stars (1-3 px, a few 4-point crosses), balanced density. Spec asserts no
NebulaMist/NebulaClouds remain and base color is `#05070D`.

## Package C — Coming soon X button (model gpt-6.2-sol)
Owned: `src/client/Screens/Home.luau` (the `openRanked` modal only), `tests/HomeRanked.spec.luau`.

C1. Add a gray `X` TextButton in the top-right corner inside the "Coming soon..." card: glyph colour `#94A3B8`,
background `#64748B` at partial transparency, hover/press feedback (lighter/darker), hit area ≥ 44×44 px (may overhang
the 100 px card visually as a 28 px glyph inside a 44 px transparent hit box), ZIndex above the full-screen Dismiss
button. Clicking X OR anywhere else closes the overlay through the same `close()` (dots loop disconnected). Spec: X
exists, ≥44×44, inside the card's top-right quadrant, activating it closes and disconnects; full-screen dismiss still
works.
