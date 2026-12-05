# CODEX GOAL 14 — Home RANKED + Coming soon, 3D pixel cloud sea, global 3D-pixel wings, Phoenix, Albatross

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers (`Pixel`, `Plumage`, `Kit`, `Feathers`, `Screen`, `Ui`, `Theme`). Procedural pixel GUI only, no new asset
ids. Smallest complete diff in YOUR package's owned files only — other workers edit the other packages at the same
time. Finish with `stylua` on changed files, `selene src`, and every `tests/*.spec.luau` via lune; report changed
files and verbatim results. Keep CLIMB size = IDLE size (`showcaseBounds`), HUD ZIndex layering, pooled caps
(`Kit.mascotLimit` 240 GUI objects per mascot incl. spectacle, `PARTICLE_LIMIT` 65) and Reduce Motion fallbacks.
**Zero circles**: no `UICorner` 0.5 puffs/discs for clouds; no wide rounded capsules.
Gradients: a `ColorSequence` holds at most 20 keypoints (10 hard-stepped bands) — assert before building.

References in `docs/`: `ref14_1_home.png` (Home now), `ref14_2_ranked_feedback.webp` (player wants RANKED out of
multiplayer — "Coming soon"), `ref14_3_prime_circles.png` (flat translucent circle cloud sea to delete),
`ref14_4_macaw_flat.png` (3 flat colour-block wings to eliminate), `ref14_5_phoenix_ref.webp` (Phoenix target),
`ref14_6_albatross_now.png` (V wings to replace), `ref14_7_albatross_photos.png` (real albatross wing silhouettes).
Good 3D-pixel wing precedent: `Mascots/Plumage.luau` (`Plumage.wing` capsule feathers with hi/main/lo ramps per
root/mid/tip zone, star motifs, auto 1px outline, packed via `Plumage.rows` + `part(..., 0)` scanlines) as used by
`Mascots/NoillirkPrime.luau` and `Mascots/AstralSovereign.luau`.

## Package A — Home RANKED, Coming soon overlay, cloud sea
Owned: `src/client/Screens/Home.luau`, `src/client/Screens/Multiplayer.luau`, `src/client/init.client.luau`
(only ranked-tab plumbing), `src/client/SkyTakeover.luau`, `src/client/Spectacles/Kit.luau` (cloud helpers only),
`tests/SkyTakeoverScenes.spec.luau` + new specs.

A1. **Remove RANKED from PLAY MULTIPLAYER.** Delete the RANKED tab/body from `Multiplayer.luau` (tabs become
ROOMS | LEADERBOARD, evenly spaced) and the `pendingRankedTab` reopen plumbing in `init.client.luau`. The
leaderboard's RANKED TOP 100 switch may stay (read-only board). Do not delete server ranked code or `RankedUi`.
A2. **Home row `[ DAILY ] [ RANKED ] [ CLASSIC ]`.** Add a RANKED pill exactly in the middle, same height, corner,
stroke, font and colours as DAILY/CLASSIC (unselected style), equal gaps between all three, outer edges flush with
BEGIN ASCENT / PLAY MULTIPLAYER below. Touch targets >= 44px tall on desktop and at 375px width (raise
`pillHeight` to 44 in compact too if needed). Clicking it never changes the selected DAILY/CLASSIC mode.
A3. **Coming soon overlay.** RANKED opens a centred card (house panel style, dim full-screen scrim behind) reading
`Coming soon.` → `Coming soon..` → `Coming soon...` looping (~0.45 s per step). No auto-timeout. A click/tap
ANYWHERE (full-screen transparent TextButton/ImageButton over everything, incl. the card) closes it immediately,
destroys it and disconnects the dot loop. Reopenable; never stacks two overlays; leaving Home destroys it.
A4. **3D pixel cloud sea** (`SkyTakeover.luau` `prime` scene; `Kit.cloudWave`): delete the translucent rounded
circle puffs/foam caps entirely. Replace with sculpted pixel-art cumulus: stepped square cells (cell 6–8 px) in
3–4 tones — bright white highlight tops (`#FFFFFF`/`#F8FAFC`), mid `#E2E8F0`/`#CBD5E1`, cool shadow undersides
`#94A3B8`/`#64748B` — billowing heads along each wave line, packed as scanline frames with hard-stepped
`UIGradient`s to stay in budget. Ocean undulation: whole sea swells slowly (sum of sines), and every 3–6 s
(seeded random) a rolling cloud WAVE crest travels left→right or right→left across the surface, lifting the cloud
heads it passes. Add 15–25 simple twinkling pixel stars (plus/4-point, 1–2 cells) across the upper sky behind the
clouds. Reduce Motion: static sea, stars steady. Update `SkyTakeoverScenes.spec` to assert no `UICorner` with
`CornerRadius.Scale >= 0.5` exists in the Prime scene.

## Package B — global 3D-pixel wing overhaul
Owned: `src/client/Spectacles/Feathers.luau`, `src/client/Mascots/Plumage.luau` (additive only),
every `src/client/Mascots/*.luau` and `src/client/Spectacles/*.luau` EXCEPT Phoenix, Albatross, NoillirkPrime,
AstralSovereign, Kit; `tests/MascotFlight.spec.luau` (+ new specs).

B1. Audit every winged mascot (Macaw, Golden Eagle, Stork, Owl, Prism Owl, Bone Dragon, Bumblebee, Monarch,
Dragonfly, Ladybug, Flying Squirrel gliding membrane, Sky Dragon, any other). List them in your report.
B2. Root fix in `Feathers.paintWing`: the l/m/s glyph → core/mid/tip mapping paints each scanline as 3 flat colour
blocks. Replace with per-pixel 3D shading: individual layered feathers (each primary/secondary/covert row band a
separate feather with a lit leading edge `hi`, body `main`, shadowed trailing edge `lo`, 1px darker separator line
between feathers), coverts overlapping secondaries, a darker under-shadow at the wing root, sparse element motif
pixels per mascot (Macaw: tiny bright sheen flecks; Golden Eagle: gold glints; Prism Owl: prism sparkles; Stork:
none/soft grey barring; Owl: barring) and a crisp 1px `#0B101B` outline on every feather group. Derive hi/lo
from each palette colour (Lerp toward white / toward palette-dark) so all `Feathers.wing` users upgrade at once.
Macaw keeps red/yellow/blue identity but blended across feathers (red coverts → yellow → blue/green primaries with
per-feather shading), never 3 solid blocks. Bone Dragon: keep `Feathers.bone` look, only add shading if trivially
safe. Insects (`Feathers.insect`): add vein lines, pixel-stepped membrane shading and a highlight edge.
B3. Respect budget: hard-step gradients (<=10 colour runs per frame), split runs into extra frames only when needed;
every winged mascot IDLE+CLIMB must stay <= `Kit.mascotLimit`. Add a spec that builds each winged mascot and asserts
(a) no wing scanline frame uses only 3 distinct colours across the whole wing, (b) budget holds.

## Package C — Phoenix remodel, Albatross Sky Navigator, both banners
Owned: `src/client/Mascots/Phoenix.luau`, `src/client/Mascots/Albatross.luau`, `src/client/Spectacles/Phoenix.luau`,
`src/client/Spectacles/Albatross.luau`, `src/client/Banner.luau`, `src/shared/Config.luau` (Albatross name only),
new specs. Use `Plumage` (like NoillirkPrime/AstralSovereign), NOT `Feathers.birdPair`.

C1. **Phoenix 1:1 to `ref14_5_phoenix_ref.webp`**: front-facing symmetrical firebird, wings raised high and wide in
a U, multi-layered flame feathers — yellow-white `#FFF7C2`/`#FFE45C` inner cores → orange `#FF9A1F`/`#F26B1D` →
deep crimson `#C2261B`/`#8E1414` outer tips, flame-licked jagged tips; golden-yellow chest plumage; head turned in
profile with hooked beak and a regal swept-back flame crest; sharp golden talons; **exactly 7 long wavy ribbon tail
flames** fanning down, each its own hinged layer; 1px dark outline (`#3A0A06`). Animation: full multi-jointed
wing flap (arm + outer hinge per side, symmetric), head tilt/breathing, each of the 7 plumes rippling independently
(travelling wave, phase offset per plume), rising glowing embers + fire particles (spectacle emitters, under
`PARTICLE_LIMIT`). IDLE gentle hover; CLIMB powerful beats. Keep the Phoenix spectacle's existing arch/flame look
only if it doesn't spawn duplicate wings.
C2. **Albatross** — Config display name `ALBATROSS` (id `Albatross`, rarity/tier JET STREAM and perk unchanged;
grep shop/banner text for "Jetstream Albatross"). Side-profile glider: white head/body, dark slate back, pale pink
hooked beak, **tiny brown leather aviator scarf** fluttering behind the neck (2-3 hinged tail ends), **mini brass
goggles** on the brow (brass rim `#B8862B`, glass `#7DD3FC` glint). **Long slender straight horizontal wings**
(span ~1.6× current, 5-7 rows deep): crisp white `#FFFFFF`/`#E2E8F0`/`#CBD5E1` feathers with dark charcoal-slate
`#334155`/`#1E293B` trailing edge + primary tips, per-feather 3D shading via `Plumage.wing`/`feather`, arm + outer
hinge. IDLE: wings straight and horizontal, steady glide, subtle wind bob, scarf flutter. CLIMB: smooth deep
downstroke (wings sweep down ~35–45°, outer hinge lagging) then return to straight horizontal; never an upward V.
Spectacle: glowing cyan-white `#A5F3FC`/`#FFFFFF` jetstream ribbons trailing from both wingtips (`Kit.taperedRibbon`
anchored via `kit.bodyAnchor` on the wing-outer parts), thin flight lines.
C3. **Banners** (`Banner.luau`, reuse `drawCosmicClouds`-style Pixel cloud rig, zero circles, zero dark boxes):
Phoenix — sweeping pixel fire waves, glowing embers, gold→orange username gradient with dark outline; Albatross —
high-altitude sky-blue → sunset gradient, cyan/peach jetstream wind ribbons, pixel clouds, crisp navigator username
(white→sky with dark outline). Badge text never clipped.
