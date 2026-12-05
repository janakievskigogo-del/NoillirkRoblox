# CODEX POLISH 16 — live Studio findings after Goal 16

House rules: `docs/CODEX_GOAL_16.md`. Keep all specs green; budgets 240 / 90 / 65.

1. **Astral CLIMB nebula is washed out** (`src/client/SkyTakeover.luau` `astral`, NEBULA_MIST / NEBULA_CLOUDS).
   Live it reads as pale lavender-grey fog. Target `docs/ref16_6_nebula.webp`: saturated glowing purple-pink.
   Use richer tones (deep violet `#4C1D95`/`#6D28D9`, magenta `#C026D3`/`#E879F9`, hot pink core `#F9A8D4` →
   white-pink `#FFF1FA`), make the inner clouds much more opaque (core band 0.1-0.25 transparency, outer mist
   0.35-0.5) so colour is vivid over the green forest, and brighten/enlarge the starlight core + 4-point flare.
   Keep black areas transparent (base opacity 0) and <= 12 stars.
2. **Astral front legs are thin stilts** (`src/client/Mascots/AstralSovereign.luau` EAGLE_ARM / EAGLE_SHANK and
   leg roots). Make the eagle legs sturdy like `docs/ref16_8_griffin_sprite.png`: feathered "trouser" upper leg
   2-3 cells wider, scaly gold shank 3 cells wide and ~30% shorter, big gripping talons; keep 4 legs visible and
   the body standing (legs ~35-40% of standing height). Re-measure royal bounds in `src/client/Mascot.luau`.
3. **Prime CLIMB waves hidden by the Shop shelf** (`SkyTakeover.luau` `prime`, `Kit.cloudSea`). The sea sits at
   0.72-1.0 of the stage so in the Shop the shelf covers it and only crest tips show. Raise the sea surface to
   ~0.58 h (sea band ~0.58-1.0) and the wave surface to match, so the curling waves are clearly visible above the
   Shop shelf and in-round HUD; keep crest occlusion (submerged crest fully hidden) and the dark starry sky above.
   Reduce wave cell blockiness: wave sprite scale capped so each pixel cell is <= 6 px on a 1600 px stage.
