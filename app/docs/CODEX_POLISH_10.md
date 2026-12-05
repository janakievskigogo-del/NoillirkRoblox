# CODEX POLISH 10 — three visual fixes found in the live Studio Shop playtest

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers. Smallest complete diff, touch only the files named below. Finish with `stylua` on changed files,
`selene src`, and every `tests/*.spec.luau` with lune; report changed files + verbatim results.

## 1. Shop sky takeover must fill the whole Shop screen, not a box
Now `Shop.luau:290-291` mounts `SkyTakeover.create(spectacle, 1)` inside `stage`, so in CLIMB the sky ends at the
stage's top edge and the forest shows above it as a hard rectangle (desktop 1607x753: sky spans only x 12..1263,
y 122..578). Mount the Shop takeover on a full-screen layer of the Shop overlay instead, so it covers the whole
viewport edge to edge (behind the topbar safe area too). Layering, bottom to top: world/forest backdrop → sky
takeover → stage mascot + controls → shelf/carousel, info panel, title, BACK, feather counter. All HUD stays
readable and clickable (takeover stays `Interactable = false`). Keep the existing pooled controller, Reduce Motion
path and `SkyTakeover.activeLimit`. Remove the now-unused stage `spectacle` frame only if nothing else uses it.

## 2. Image-9 wings read as flat bars — make them scalloped feathers
`Spectacles/Feathers.luau` `feather()` draws each feather as one rotated rectangle, so wings look like stacked
blocks. Match `docs/ref_wings_image9.png`: each primary/secondary and covert feather must read as a rounded,
scalloped feather — rounded tip (e.g. `UICorner` sized to the feather width), a dark `#0B101B`/palette-outline
rim, a bright leading-edge highlight strip, mid body, darker shadow where the next feather overlaps, and a visible
scalloped trailing edge from the staggered tips. Keep the swept-back ~32° upward silhouette, the public API
(`wing`, `bone`, `pose`, `birdPair`, `birdSpectacle`, `insect`, `emitFrom`) and the per-mascot palettes.
GUI budget: every mascot (body + attached effects) must still stay ≤ `Kit.mascotLimit` (180) — the
`MascotSpectacle` assert must not fire for any of the 41 mascots; count it in a lune check.

## 3. Moon Fisher shows two crescent moons
`Mascots/MoonFisher.luau` draws a big body moon (`MOON`, on stage) and the Moon Fisher sky takeover draws its own
175 px crescent. While the sky takeover is visible (CLIMB in Shop, ascent in rounds) the body moon must fade out
(use the climb `lift` already passed to the pose; e.g. fade with `Pixel.fade` toward hidden as lift → 1) so only one
moon shows. IDLE keeps the body moon. Reduce Motion: static, body moon hidden in the climb pose.

Owned files: `src/client/Shop.luau`, `src/client/Spectacles/Feathers.luau`, `src/client/Mascots/MoonFisher.luau`,
plus `src/client/SkyTakeover.luau` / `src/client/Spectacles/Kit.luau` only if strictly needed.
