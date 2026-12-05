# CODEX GOAL 16 — front-facing slithering Noillirk Prime, curling cloud waves, sleek Astral Sovereign + nebula

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers (`Pixel`, `Plumage`, `Kit`, `Screen`, `Ui`, `Theme`). Procedural pixel GUI only, no new asset ids. Smallest
complete diff in YOUR package's owned files only — another worker edits the other package concurrently. Finish with
`stylua` on changed files, `selene src`, and every `tests/*.spec.luau` via lune; report changed files and verbatim
results. Keep CLIMB size = IDLE size, pooled caps (`Kit.mascotLimit` 240 active GUI objects per mascot incl.
spectacle, `PARTICLE_LIMIT` 65, `SkyTakeover.activeLimit` 90 per scene), Reduce Motion fallbacks, 1px dark outlines,
3D pixel shading (hi/main/lo ramps). Zero circles (`UICorner` 0.5), zero stair-step rectangle slabs.
`ColorSequence` max 20 keypoints. Every object pooled and released on teardown.

References in `docs/`: `ref16_1_prime_now.webp` (Prime now: side-on, wings split mid-flap), `ref16_2_prime_climb_blocky.png`
(blocky stair-step white/grey cloud slabs to DELETE), `ref16_3_curl_cloud.png` + `ref16_4_curl_waves.webp` (target:
sculpted pixel cloud WAVES that rise and curl over like an ocean wave, lavender-white with blue-grey shading, out of a
soft white pixel cloud sea), `ref16_5_astral_now.webp` (Astral now: blocky goofy legs, misshapen torso),
`ref16_6_nebula.webp` (Astral CLIMB target: glowing purple-pink pixel galaxy nebula, bright starlight core),
`ref16_7_serpent.webp` (Prime pose target: S-coiled sea serpent, head toward viewer, fin-wings either side),
`ref16_8_griffin_sprite.png` (Astral anatomy target: clean side-view griffin — eagle head/chest/front talons, lion
haunches/back legs/tail, folded wing on the back).

## Package A — mascots
Owned: `src/client/Mascots/{NoillirkPrime,AstralSovereign,Plumage}.luau` (Plumage additive only),
`src/client/Spectacles/{NoillirkPrime,AstralSovereign}.luau`, `src/client/Mascot.luau` (ONLY the NoillirkPrime /
AstralSovereign entries of `SHOWCASE_ART` and `ROYAL_IDLE_ART`), `tests/MascotFlight.spec.luau`,
`tests/PhoenixAlbatross.spec.luau` (royal bounds asserts), new `tests/Royal16.spec.luau`.

A1. **Noillirk Prime front-facing leviathan.** Head + face point toward the camera (front/three-quarter view:
both eyes visible, symmetric horns in gold, open jaw hint, silver mane), placed top-centre. Feathered seraphim wings
symmetric on the LEFT and RIGHT, each rooted at a shoulder socket just behind the head. The long scaled body coils
down/behind in an S (ref16_7) and ends in the fanned tail fin — fully visible, never cut off (keep every cell inside
the rig and inside `showcaseBounds`). Keep palette: celestial silver-white/cream belly plates, cosmic royal purple
dorsal scales with multi-colour stars, golden-sun horns/fin trim, 1px dark outline.
A2. **Whole-body slither.** Build the body as 8-12 chained segments along a spine curve (head → tail); every frame
re-pose ALL segments with one travelling sine wave `offset_i = A * sin(k*i - w*t)` (rotate each segment to the local
slope) so head/horns, every scale segment and the tail tip undulate together; IDLE slow (~0.5 Hz, small A), CLIMB
faster/stronger. Wings and head ride on the first segment so they move with the body.
A3. **Wing split bug.** Each wing currently is two hinged parts (arm + outer) that visibly separate mid-flap. Make
each wing one rigid piece OR compute the outer part's position from the arm's rotated wrist every frame (as
`Mascots/Phoenix.luau` does), anchored to its shoulder socket; add a spec that samples the flap and asserts the
arm/outer seam gap is 0 px and the shoulder stays on the socket ± 1 px.
A4. **Astral Sovereign sleek griffin** (ref16_8 anatomy, keep the 5-stripe palette `#000868 #3C0784 #9A3FB3
#DE3CD4 #FCE7F6`, stars, comet tail, 3-star halo). Rebuild torso, chest, haunches and all 4 legs: deep eagle chest
tapering to a lean lion waist, muscular rounded haunch, front legs = scaly eagle legs ending in gold talons, back legs
= lion legs with paws and a proper bent hock, natural proportions (legs ~40% of body height, not stubby blocks), tail
with tuft. Crisp 3D-pixel shading + 1px outline. Keep the existing wing, head, halo and comet tail behaviour; legs
tuck/stride naturally in CLIMB.
A5. Refit `SHOWCASE_ART` / `ROYAL_IDLE_ART` for both so nothing clips in the Shop (desktop + 375px) or the 44×40 badge.

## Package B — CLIMB scenes
Owned: `src/client/SkyTakeover.luau` (`prime` and `astral` scenes + their recipe entries only),
`src/client/Spectacles/Kit.luau` (cloud helpers only), `tests/SkyTakeoverScenes.spec.luau`, new `tests/Scenes16.spec.luau`.

B1. **Prime CLIMB clouds.** Delete the stair-step dome/slab clouds (`Kit.cloudWave` dome sprites). New look:
a soft white pixel cloud SEA along the bottom ~25% (stepped puffy top edge, white `#FFFFFF`/`#F1F5F9` with lavender
`#C7D2FE`/`#A5B4FC` shading, dithered top edge — no straight horizontal slabs), plus 3-5 pooled sculpted curling
CLOUD WAVE sprites (ref16_3/4: a tall cloud column that curls forward into a hooked crest, lavender-white with
blue-grey `#8B9BD8`/`#6F7FC2` shadows, 1px darker outline) that spawn at seeded-random x positions and scales
(0.7-1.3), each animating rise out of the sea (~1 s) → curl forward (crest tips over, ~1 s) → sink back (~1 s), then
respawn elsewhere after a random 0.5-3 s gap. Keep the deep dark cosmic night backdrop (`#090D26`) with ~15 simple
twinkling stars (never bright blue). Reduce Motion: static sea + 2 static waves.
B2. **Astral CLIMB nebula** (ref16_6): replace the current backdrop with a glowing purple-pink pixel galaxy nebula —
a bright white-pink starlight core with a 4-point flare, surrounded by layered, dithered violet/magenta/deep-purple
pixel nebula clouds in a diagonal band, slowly drifting/pulsing. **The black areas must be transparent**: set the
scene base opacity to 0 (or near 0) so the game world map shows through everywhere except the nebula clouds
themselves (nebula clouds semi-transparent 0.25-0.6). Fewer stars: <= 12 clean twinkling stars. Budget <= 90.
