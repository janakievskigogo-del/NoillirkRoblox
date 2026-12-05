# CODEX FIX 15B — Monarch layout + Hot-Air Balloon polish (live Studio findings)

House rules: `docs/CODEX_GOAL_15.md`. Owned files ONLY: `src/client/Mascots/{Monarch,HotAirBalloon}.luau`,
`src/client/Spectacles/{Monarch,HotAirBalloon}.luau`, `tests/Grounded15.spec.luau`, `tests/Flight15.spec.luau`.
Another worker edits other files concurrently.

1. **Monarch is still broken in live Studio (IDLE and CLIMB):** the forewings sit ABOVE the head and the hindwings
   BELOW the abdomen, all narrow and hugging the body's centre line, so it reads as a vertical stack, not a butterfly.
   Rebuild the layout as a classic front-view butterfly: body (head+antennae, thorax, longer abdomen) vertical in the
   middle; each side has a large forewing spreading UP-AND-OUT from the thorax (top edge level with the head, outer
   tip ~2.2× body length out to the side) and a smaller rounded hindwing spreading DOWN-AND-OUT from the thorax, both
   hinged at the thorax so the inner edges touch the body. Total wingspan ~2.4× body height; forewing ~12×10 cells,
   hindwing ~9×8 cells (3px cells). Keep the orange/gold/black-vein/white-spot palette and per-cell shading. Flutter =
   rotate/scale-X the wing pairs about the thorax (never translate them away). Spectacle flight panels must match the
   same layout. Add a spec assert: every wing panel's inner edge is within 3 px of the body's centre column and the
   forewing's outer x extent >= 2× the body half-height.
2. **Hot-Air Balloon** (live Studio): envelope still small and the rope netting is so dense it hides the stripes.
   Make the envelope ~1.5× larger (more rows/cols, same 3px cells), clear vertical coral/cream stripes (5-7 gores)
   shaded as a sphere, and reduce netting to a few thin dark lines over the top crown only + one equator band. The CLIMB
   sun must be a stepped octagon with hard pixel edges (no soft blurred glow blob). Keep budget <= 240.
