# CODEX FIX 11 — one targeted fix pass after the Goal 11 Studio playtest

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers. Smallest complete diff. Finish with `stylua` on changed files, `selene src`, and every `tests/*.spec.luau`
via lune; report changed files and verbatim results.

## 1. Fix every finding in `docs/CODEX_REVIEW_11.md`
Fix each real bug at its root. If a finding is wrong, say why in your report and skip it.

## 2. Visual gaps found in the live Studio Shop playtest (desktop 1607x753)
V1. **Void Core is not yet a 100% copy of `docs/ref11_2_blackhole.webp`.** In CLIMB the forest still shows through
(`SkyTakeover` VoidCore base `#07111D` at opacity 0.48), and the gravitational-lensing rings are barely visible.
Make it match the reference: near-opaque deep-space backdrop (≈0.92, dark navy/black with faint stars) covering the
whole screen; the accretion shape a tall VERTICAL oval (height ≈ 1.6× width) of stacked amber→yellow rim bands
around the round black horizon, as in the reference; 4+ clearly visible concentric dotted white/blue-grey lensing
ring ellipses spreading across the entire screen around Void Core (dots ~2–3px, transparency ≤ 0.45), slowly
rotating/expanding. Keep the edge-to-edge plasma beam. Stay within `SkyTakeover.activeLimit`.
V2. **Feather wings read as random colour blocks** on Macaw, Noillirk Prime and Astral Sovereign (and any other
`Feathers` palette whose `primary` differs from `normal`). `paintWing` switches palette per column
(`column <= 6` → normal else primary), which scatters colours. Match `docs/ref11_6_wings.png`: each feather row is
one clean band — bright leading edge (`l`), mid body (`m`), darker overlap shadow (`s`) — so the staggered feather
rows read clearly. For multicolour birds (Macaw red/blue/yellow) colour whole feather ROWS/bands (coverts one
colour, secondaries next, primaries last), never alternating single columns. Keep the 1px dark outline and budget.
V3. **Noillirk Prime cloud banks look like big rounded pill shapes** (the user asked to remove pill outlines). Rebuild
the Prime takeover clouds as soft pixel cloud banks: clusters of overlapping round puffs of varied sizes with a flat
gradient-faded base and no long uniform capsules; keep them silver-gold, behind the astrolabe rings.
V4. **Remodel readability.** Astral Sovereign must read instantly as a griffin (clear hooked beak + eagle head
profile, four-legged lion body with forepaws and tufted tail, wings attached at the shoulders). Noillirk Prime must
read as a serpentine leviathan (long S-curved body with visible coils, head with crest horns and mane, fluke tail).
Use larger, simpler pixel masses and the specified palettes; avoid speckled noise.
