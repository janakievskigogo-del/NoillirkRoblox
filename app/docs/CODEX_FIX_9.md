# CODEX FIX 9 — boss review corrections (from live Studio screenshots)

Same rules as `docs/CODEX_GOAL_9.md` (Noillirk title, no rojo, strict Luau, original art, ≤ 65 pooled sprites per stage,
Reduce Motion fallback, no per-frame allocation). You own every file needed for these fixes. Do not revert unrelated work.
Finish with stylua, stylua --check, selene, all lune specs, and an honest report per item.

1. **Wings read as scattered chunks, not one wing (Macaw, Phoenix and every Feathers.wing user).** In Studio each
   feather is a separate pointed shard with gaps and mixed angles, so the wing has no silhouette. Rebuild
   `Feathers.wing` so each wing is ONE coherent shape like REF-WING: a solid outlined arm/leading-edge bar from shoulder
   to wrist, a continuous scalloped covert row overlapping the arm, secondaries hanging from the arm edge-to-edge (no
   gaps), primaries fanning from the wrist edge-to-edge and overlapping 1–2 px. Feathers in a tier share one
   orientation that fans smoothly; outline only the outer silhouette + tier boundaries. Keep the pixel look (flat
   shades, no gradients/corners) and the shoulder/wrist hinges; tier groups may lag, single feathers must not detach.
2. **Bodies are tiny next to wings and mascots look small on the Shop stage.** Macaw/Phoenix bodies are ~1/10 of the
   wing span. Scale wing span to ~2.2–2.8× the body width and/or enlarge winged bodies; verify the Shop showcase fit
   (W2) is not shrinking mascots: at a 1607×753 viewport a standard mascot body should be ≥ 70 px tall on the Shop stage
   and on Home; keep the 5 gameplay-size exceptions and 375 px fit.
3. **Flying Squirrel:** the patagium is invisible (thin lines). Draw a filled, outlined, shaded membrane stretched
   between fore and hind paws on both sides so the glide silhouette (square kite shape) reads instantly; membrane
   billows on ascent and flares on the stop.
4. **Moon Fisher still subtle:** body still tiny, crescent small and off to the side, constellation faint. Make the
   body ~1.5× bigger, a large glowing crescent moon behind/above it that rises with it, a bright thick fishing line +
   lure, and a clearly drawn bright constellation (≥ 2 px lines, glowing nodes) during ascent.
5. **True Noillirk reward is almost invisible.** At 1.4 s and 2.0 s only a faint dim and a few tiny confetti pixels show.
   It must be the biggest moment in the game: clear vignette darkening (edges ≥ 0.5 opacity), a bright energy gather
   into the mascot, then a climax that fills ~60–70 % of the screen — large prismatic radial burst rays (gold/magenta/
   cyan, chunky 6–12 px pixel blocks), 2–3 expanding outlined rings, big prismatic feather/star sparks, and a large
   centred title "TRUE NOILLIRK" with "+200" (big font, prismatic gradient, scale-in pop), then a graceful fade.
   Use bigger sprites rather than more sprites to stay ≤ 65. Make sure the title shows even if the Reveal title hook is
   absent. Scale Jet Stream and Sky High up the same way (clearly visible streaks / columns, ~40–50 % of screen) while
   keeping each distinct and smaller than True Noillirk.
6. Strict type errors: `Screens/Multiplayer.luau` ~196 and ~243 (TextButton expected, got unknown) and
   `MascotSpectacle.luau` ~183 and ~199 (flight-state union got string). Fix with proper typing.
