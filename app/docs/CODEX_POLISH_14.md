# CODEX POLISH 14 — fluffy Prime cloud sea + Phoenix shop tile icon

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house helpers
(`Pixel`, `Plumage`, `Kit`, `Screen`, `Ui`). Smallest complete diff. Zero circles (`UICorner` scale 0.5) anywhere.
`ColorSequence` max 20 keypoints. Finish with `stylua` on changed files, `selene src`, and every `tests/*.spec.luau` via
lune; report changed files and verbatim results.

## P1 — Prime cloud sea reads as flat grey slabs (`src/client/Spectacles/Kit.luau` `Kit.cloudWave`, `src/client/SkyTakeover.luau` `prime`)
Live Studio shows each bank as wide flat rectangles with a thin white strip on top — not cumulus. Make it fluffy
sculpted pixel-art cumulus:
- Each bank is a row of overlapping rounded **billow domes** of varied size (small/medium/large, seeded), drawn as
  stair-stepped pixel silhouettes (no circles): bright `#FFFFFF`/`#F8FAFC` lit crown top-left, `#E2E8F0`/`#CBD5E1`
  midtone body, cool `#94A3B8`/`#64748B` shadow underside and between domes; 1-cell crisp darker edge where a dome
  overlaps the one behind it. Upper banks lighter/smaller (distance), front bank biggest and brightest.
- Prefer prebuilt dome sprites via `Pixel.rig(..., "scanlines")` + `part(x, y, rows, 0)` (as `Banner.drawCosmicClouds`
  does with `CLOUD`) and move whole dome parts each frame; never re-create frames per frame.
- Keep the existing motion: slow ocean swell, per-dome ripple, seeded rolling crest every 3–6 s that lifts the domes it
  passes, 15 twinkling stars, Reduce Motion freeze.
- Budget: the Prime scene must stay <= `SkyTakeover.activeLimit` (90) GUI objects; fewer bigger domes beat many slabs.
  Update `tests/SkyTakeoverScenes.spec.luau` (budget, no round corners, domes present per bank).

## P2 — Phoenix shop tile icon overflows its tile (`src/client/Shop.luau` shelf tiles, `src/client/Mascot.luau`)
In the Shop shelf the Phoenix tile shows the bird far larger than its tile (spills over the name/price); the
Phoenix stage preview is fine. Probably the tile icon scales by the generic `BODY_ART` bounds while the new Phoenix art
(wings to y≈-99, tail to y≈125) is much bigger; check Albatross (span ±108) too. Make tile icons fit inside the tile
for every mascot (use the per-mascot `showcaseBounds` rectangle or clip the icon with `ClipsDescendants`), without
changing other mascots' current tile look. Add a spec assertion that each tile icon fits its tile.
