# CODEX GOAL 17 — 1:1 Phoenix remodel, Albatross gull-wing flap, Star Angler lure CLIMB, Shop card fit, Paper Plane removal

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers (`Pixel`, `Plumage`, `Kit`, `Screen`, `Ui`, `Theme`). Procedural pixel GUI only, no new asset ids. Smallest
complete diff in YOUR package's owned files only — another worker edits the other package concurrently; never revert
changes you did not make. Finish with `stylua` on changed files, `selene src`, and every `tests/*.spec.luau` via lune;
report changed files and verbatim results. Keep CLIMB size = IDLE size, pooled caps (`Kit.mascotLimit` 240 active GUI
objects per mascot incl. spectacle, `PARTICLE_LIMIT` 65, `SkyTakeover.activeLimit` 90 per scene), Reduce Motion
fallbacks, 1px dark outlines, 3D pixel shading (hi/main/lo ramps). Zero circles (`UICorner` 0.5), zero stair-step
rectangle slabs. `ColorSequence` max 20 keypoints. Every object pooled and released on teardown.

References in `docs/`: `ref17_1_phoenix_target.png` (THE Phoenix target, match it 1:1), `ref17_2_phoenix_now.png`
(current stubby Phoenix to replace), `ref17_3_albatross_photos.png` (top-left photo = arched gull-wing crescent),
`ref17_4_albatross_now.png` (Albatross now: wings hinge stiffly), `ref17_5_angler_climb_now.png` (Star Angler CLIMB
now: fishing rod + dangling ball to delete), `ref17_6_prime_card_overflow.webp` (card strip: Prime/Astral/Bone Dragon
art overflowing their cards, Albatross tiny).

## Package A — Phoenix + Albatross
Owned: `src/client/Mascots/{Phoenix,Albatross}.luau`, `src/client/Spectacles/{Phoenix,Albatross}.luau`,
`src/client/Mascot.luau` (ONLY the Phoenix / Albatross entries of its art/bounds tables),
`src/client/Banner.luau` (ONLY Phoenix code paths: the `phoenix` branch near line 1127 and the Phoenix palette
entry — Package B edits the PaperPlane lines of the same file concurrently, keep your hunks away from them),
`tests/PhoenixAlbatross.spec.luau`.

A1. **Phoenix 1:1 with ref17_1** (symmetrical, front-facing, wings raised). Replace the current model entirely:
- Two wide sweeping U-curved wings rising up and out from the shoulders, each built from layered feather rows:
  bright yellow-gold inner shafts → vibrant orange mid feathers → serrated deep crimson-red outer primary tips
  (stepped sawtooth trailing edge, NOT a slab). Tips curl inward at the top like the reference.
- 4-6 small detached flame licks floating near the upper wing curves (pooled, flicker/drift).
- Head in side profile facing left of centre: sharp golden beak, fierce eye, flowing 4-strand flame crest sweeping back.
- Compact golden-orange feathered chest, legs, crisp 3-toed golden talons.
- **7 long undulating ribbon tail flames** hanging below, fanning out; one wider plume sweeping right with a bright
  golden eye-spot. Each tail is a chain of 6-10 segments posed every frame with its own travelling sine
  (`offset_i = A*sin(k*i - w*t + phase_tail)`, distinct phase/frequency per tail) so all 7 wave independently.
- 1px dark (`#3A0A06`-ish) outline everywhere, palette from the reference (`#FFF3A0 #FFD23F #FFA21F #F26B1D #D9301C
  #8E1414`).
- Wings: multi-jointed (shoulder + wrist) flap; outer part positioned from the arm's rotated wrist every frame so
  there is never a seam gap. IDLE slow glide flap, CLIMB stronger/faster.
- Head: at random intervals (seeded RNG, every 1.5-4 s) the head smoothly turns/tilts toward a random left/right
  target (±8-12° plus a small x offset), eased, then holds.
- Rising glowing ember particles (pooled, within caps) in IDLE and CLIMB; keep Reduce Motion fallback.
- Update the Phoenix `IN A ROOM` banner art to the new silhouette/palette. Refit Phoenix bounds so it never clips in the
  Shop stage (desktop + 375px) or the 44×40 badge.

A2. **Albatross CLIMB gull-wing flap** (keep Sky Navigator design: scarf, brass goggles, long white/charcoal wings,
cyan-white wind ribbons). Each wing = shoulder segment + wrist/outer segment (+ tip). Cycle: straight horizontal →
downstroke where shoulder rotates down AND the wrist bends further down so the whole wing forms a smooth half-circle
crescent arch (tip ends well below the shoulder, ~70-90° total bend) → sweeps straight back up to horizontal, eased
(not a stiff hinge). Outer segment placed from the rotated wrist every frame (0 px seam). Add spec asserts: at the
downstroke peak the tip is below the wrist which is below the shoulder (arch), at the rest pose all three are level
± 2 px, seam gap 0 px.

## Package B — Star Angler, Shop card fit, Paper Plane removal
Owned: `src/client/Spectacles/StarAngler.luau`, `src/client/Mascots/StarAngler.luau` (only if needed),
`src/client/Preview.luau`, `src/client/Shop.luau` (card strip only), `src/client/Mascot.luau` (ONLY non-Phoenix,
non-Albatross entries), `src/client/Banner.luau` (ONLY PaperPlane lines/branches),
`src/client/Mascots/init.luau`, `src/shared/Config.luau`, `src/server/DataService.luau`, delete
`src/client/Mascots/PaperPlane.luau` and `src/client/Spectacles/PaperPlane.luau`, any test that mentions PaperPlane
(`Catalog`, `Flight15`, `MascotFlight`, `Moon15` specs), `docs/MASCOT_AUDIT.md`.

B1. **Star Angler CLIMB**: delete the fishing rod, rod rim, line dots and dangling ball entirely. In CLIMB the angler
keeps its exact IDLE purple-and-gold body and curved head stalk (`IdleLure` hinge) — same model, same size. Keep the
dark backdrop and the swimming background fish. The lure tip on the head stalk glows brightly (pulsing core + halo)
and casts a warm golden-cyan light cone forward (pixel/dithered wedge, semi-transparent, anchored to the lure and
following its sway) that brightens the fish and stars it passes over. Pooled, within caps.

B2. **Card fit audit**: for EVERY mascot (iterate `Config` catalog in a spec), the art in its bottom-strip card
(`Preview.addMascotTile`) must fit inside the art area between the top perk/rarity label and the name/price row with
≥2 px margin, never overflowing the card borders, and look balanced (fill ~60-85% of the art box height or width).
Implement as a per-mascot fit computed from the mascot's bounds (scale = min(boxW/w, boxH/h) * fill, centred on the
bounds' centre) rather than hand-tuned magic numbers, with optional per-id overrides only where needed. Shrink
Noillirk Prime, Astral Sovereign, Bone Dragon; enlarge Albatross. Add a spec asserting the fitted rect of every
mascot stays inside the art box. Use whatever bounds source already exists (`Mascot.luau` showcase/idle rects).
Phoenix/Albatross bounds are being changed by Package A — read them, don't edit them.

B3. **Remove Paper Plane completely**: catalog/config entry, Mascots/init require, both module files, Banner palette
and `plane` branches (remove the dead branch code, keep HotAirBalloon/StarAngler working), Mascot.luau tables, tests,
audit doc. DataService: when loading a profile, drop any id not in the mascot catalog from `ownedMascots` and refund
its last catalog price (PaperPlane's price — hardcode it in a small `RETIRED_MASCOTS = { PaperPlane = <price> }`
table, the one allowed remaining mention) to Feathers once; if `equippedMascot` was removed, fall back to the free
default. Add a spec for that migration. After this, `grep -ri "paper.\?plane" src tests` must return only the
`RETIRED_MASCOTS` line and its spec.
