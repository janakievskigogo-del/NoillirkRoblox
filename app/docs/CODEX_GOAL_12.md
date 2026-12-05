# CODEX GOAL 12 — targeted remodels, wing placement, animation fixes, Sea of Clouds

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers (`Pixel`, `Kit`, `Feathers`, `Screen`, `Ui`, `Theme`). Smallest complete diff in your OWNED files only —
another worker edits the other package's files at the same time. Procedural pixel GUI only, no new asset ids.
Finish with `stylua` on changed files, `selene src`, and every `tests/*.spec.luau` via lune; report changed files and
verbatim results. Keep CLIMB size = IDLE size, the Best-Answer takeover logic, HUD ZIndex layering, pooled caps
(`Kit.mascotLimit` 180, `SkyTakeover.activeLimit`) and Reduce Motion fallbacks.
Rounded frames (`UICorner` 0.5 / `Kit.ring`) must stay SQUARE when they are meant to be circles — a wide rounded frame
renders as a capsule/pill, which the user explicitly rejects.

References in `docs/`: `ref12_1_moonfisher_now.png`, `ref12_2_nightsky_for_moonfisher.png` (the full-screen night sky
that must MOVE to Moon Fisher), `ref12_3_voidcore_now.webp`, `ref12_3b_blackhole_ref.webp` (target look),
`ref12_4_skydragon_ribbons.webp`, `ref12_5_phoenix_arch.webp`, `ref12_6_owl_eyes.webp`, `ref12_7_bonedragon_keep.png`,
`ref12_8_starangler_classic.png` (Star Angler target), `ref12_9_astral_wings.webp`, `ref12_10_prime_boomerang.webp`,
`ref11_6_wings.png` (wing silhouette).

## Package A — anatomy, wings, eyes
Owned: `src/client/Mascots/*.luau`, `src/client/Spectacles/Feathers.luau`, `src/client/Spectacles/Owl.luau`,
`src/client/Spectacles/NoillirkPrime.luau`, `src/client/Spectacles/BoneDragon.luau`, new tests.

A1. **Noillirk Prime → true serpentine leviathan.** Replace the C/boomerang body (ref12_10) with 10–12 articulated
pixel segments head→tail (each segment its own hinge/frame, 1px `#0B101B` outline): horned leviathan head
(`#1E1B4B` scales, `#F8FAFC` mane/whiskers, `#38BDF8` eyes, small `#FACC15` horns), tapering body (`#312E81` back,
`#E0F2FE` segmented underbelly, `#38BDF8` dorsal fins), wide celestial tail fluke. Animate every segment on a
travelling wave `y_i = A*sin(k*i - ω*t)` (also rotate each segment to the wave slope) in IDLE and CLIMB so it slithers
like a sea serpent. Twin Image-6 cloud wings attached at the upper FRONT shoulders (first body segment behind the
head) and moving with that segment — never floating. Stay within the 180 GUI budget (use scanline packing).
A2. **Astral Sovereign wings** (ref12_9): the rear wing currently sticks out of the purple hindquarters. Attach both
wings symmetrically at the upper shoulders / mid-back, right behind the silver chest and neck (far wing slightly
behind and darker, near wing in front), mirrored pivots, no wing near the tail.
A3. **Owl eyes** (ref12_6): the tan/yellow eye rings (`Spectacles/Owl.luau` `eyes` rings at fixed offsets) and the
oval wind ellipses are misaligned. Centre each facial disc / eye ring exactly on the Owl body's actual eye pixels
(resolve from the body's eye anchor, follow the body pose every frame), symmetric, crisp 1px dark border. Remove the
wide oval "wind" capsules below the owl (they read as stray pills).
A4. **Bone Dragon wings**: keep `Feathers.bone` art 100% unchanged; scale the Bone Dragon wings only ×1.12–1.15 (span
from the mascot call). Keep the souls/skulls/bones scene.

## Package B — spectacles, takeovers, banners
Owned: `src/client/SkyTakeover.luau`, `src/client/Spectacles/{StarAngler,MoonFisher,VoidCore,SkyDragon,Phoenix,
AstralSovereign}.luau`, `src/client/Spectacles/Kit.luau`, `src/client/Banner.luau`, `tests/SkyTakeoverScenes.spec.luau`
(+ new specs).

B1. **Swap Moon Fisher / Star Angler.**
- Star Angler = classic look of ref12_8 (see git history: `git show 418ca8b:app/src/client/Spectacles/StarAngler.luau`
  and the Star Angler scene in `git show 418ca8b:app/src/client/SkyTakeover.luau` if present): translucent circular
  star-globe (~210px, SQUARE, thin crisp rim) centred on Star Angler; a yellow pixel crescent with a dark shadow disc
  inside the globe's upper-left edge (≈34%,28% of stage); crisp light-cyan/white constellation lines twinkling inside
  and just around the globe; angled rod with a glowing golden star-lure orb on a dotted line in front of its face.
  No full-screen star sky, no big moon, no screen-wide constellations for Star Angler. Banner to match.
- Moon Fisher = the full-screen night sky now on Star Angler (ref12_2): `#090D24` at 0.82, twinkling 4-point stars
  across the whole screen, large golden crescent (115–130px) at ≈(12%,26%), large golden-cyan constellations left,
  top-centre and right. Moon Fisher keeps its body moon fade, 100% IDLE size, and its luminous rod cast up-right at
  ~35° with golden-cyan starlight orbs and stardust reeling down the line. Banner: big crescent, constellations,
  starry sky.
B2. **Void Core** (ref12_3 now, ref12_3b target): scale event horizon + vertical accretion oval ×1.25–1.35 (never
over HUD panels); add several concentric curved dotted/segmented space-time warp arcs and inward-bending
gravitational lines (`#BAE6FD`/`#94A3B8`/faint `#FDE047`) curving around the upper and lower hemispheres and
pulling inward to the singularity, like the reference. Keep the edge-to-edge plasma beam and dark backdrop.
B3. **Sky Dragon ribbons** (ref12_4): slow the green/gold ribbons to 0.45× speed; fix the wrap where a ribbon reaches
the top and snaps to the bottom — each ribbon fades in (transparency 1→0.25) along the lower curve, glides up a smooth
sinusoidal S-path, tapers and fades out (0.25→1) before recycling. Zero visible jumps.
B4. **Phoenix** (ref12_5): delete the translucent half-circle arch. Add 35–45 pooled pixel flame tongues, embers
and heat motes (`#FFFFFF`→`#FEF08A`→`#F97316`→`#DC2626`) from the wings/body AND across the full screen, varied
sizes, random sway, upward drift 55–130 px/s, flicker, smooth fade-out; plus a warm pulsing full-screen ember tint
(`#451A03`/`#7C2D12`) with soft warm light rays (Phoenix is SKY HIGH → its full-screen part lives in the SkyTakeover
Phoenix scene; the attached part in `Spectacles/Phoenix.luau`). Count against the budgets.
B5. **Astral Sovereign** scene: remove the fast expanding faint circles (WingbeatWave rings and the spectacle waves).
Keep nebula, stars, constellations. Add slow iridescent cyan-gold stardust ribbons weaving behind the griffin
(0.35 Hz), slow-rotating golden-cyan segmented astrolabe ARCS (0.15 rad/s) with glowing 4-point star nodes at their
tips, and soft diagonal shooting-star comets at 38° with sparkle trails. Banner to match.
B6. **Noillirk Prime** scene: delete the spinning yellow ring ticks/triangles and plain wire circles (astrolabe rings)
and the current cloud banks. Build a panoramic "Sea of Clouds": 3 layered rolling ocean waves of sculpted pixel cloud
(trough `#1E293B` → body `#38BDF8`/`#BAE6FD` → glowing foam caps `#F8FAFC`/`#FEF08A`) surging across the lower and
mid stage at a calm 0.4 Hz swell, plus rising starlight sea-spray droplets and mist wisps off the crests. Keep the
storm-cosmos `#090D26` sky and the lightning ribbons subtle. Banner: serpent over rolling silver-gold cloud waves.
B7. Update `tests/SkyTakeoverScenes.spec.luau` for the swapped/rebuilt scenes (anchors, budgets, Reduce Motion,
cleanup).
