# CODEX GOAL 11 — Image-6 wings everywhere, two remodels, restored spectacles, Best-Answer takeover

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers (`Pixel`, `Kit`, `Feathers`, `Screen`, `Ui`, `Theme`). Smallest complete diff in your owned files only —
another worker edits the other package's files at the same time, so never touch a file you do not own.
Finish with `stylua` on changed files, `selene src`, and every `tests/*.spec.luau` with lune; report changed files and
verbatim results. Everything procedural pixel GUI (Frames, UIGradient, UICorner, UIStroke) — no new asset ids.

Reference images (all in `docs/`):
- `ref11_6_wings.png` — **Image 6**: THE wing silhouette for every feathered wing (swept back and up, staggered
  overlapping feather rows, crisp 1px dark `#0B101B` outline, 3 tones: bright leading edge, mid body, dark overlap).
- `ref11_1_skydragon.png` (Sky Dragon stiff motion), `ref11_2_blackhole.webp` (Void Core target, copy it),
  `ref11_3_bonedragon.png` (Bone Dragon now — remove green swoosh/lines), `ref11_4_starangler.webp` (Star Angler
  look to restore), `ref11_5_astral_old.webp` (Astral now — replace), `ref11_7_tungtung.webp` (Tung-Tung now — remove
  pill/zig-zags/oval), `ref11_8_prime_old.webp` (Prime now — replace), `ref11_9_macaw_ghost.webp` (black wing-outline
  ghost bug), `ref11_10_flyingsquirrel.webp` (oversized squirrel, floating tail).

Shared rules for both packages:
- CLIMB size = 100% of IDLE size everywhere (Shop preview and round ascents). `Mascot.showcaseBounds` already
  returns one rect for both; do not reintroduce any climb-only shrink or scale tween.
- Full-screen takeovers render behind mascots and all HUD (prompt cards, timers, Shop panels, room banners) on
  desktop and 375px mobile. Pool everything with hard active caps (`SkyTakeover.activeLimit`, `Kit.mascotLimit` 180,
  shared `frameBudget`). Reduce Motion: static frame, no strobing. Clean up on preview/round exit: zero stray frames.

---

## Package A — wings, remodels, sizing, banners
Owned files: `src/client/Spectacles/Feathers.luau`, `src/client/Mascot.luau`, `src/client/Banner.luau`,
`src/client/Mascots/*.luau` (all mascot bodies, incl. Pixel.luau), `src/client/Spectacles/{GoldenEagle,Stork,Macaw,
Owl,PrismOwl,Albatross,Phoenix,NoillirkPrime,AstralSovereign,SkyDragon,FlyingSquirrel}.luau`, `src/shared/Config.luau`
(only mascot descriptions/blurbs for the remodels), new test files.

A1. **Universal Image-6 wings.** Audit every mascot in `Config` + `Mascots/` + `Spectacles/` for feathered wings
(at least Golden Eagle, Stork, Macaw, Owl, Prism Owl, Jetstream Albatross, Phoenix, Noillirk Prime, Astral Sovereign;
add any other feathered-winged mascot you find). Rebuild `Feathers.wing` so the left/right wing matches Image 6's
exact silhouette: swept-back upward curve, 3–4 staggered overlapping feather rows (coverts → secondaries →
primaries), rounded scalloped tips, 1px dark outline, per-mascot 3-tone palette. Insects (Bumblebee, Dragonfly,
Ladybug, Monarch) keep their insect wings. Keep the public API (`wing`, `bone`, `pose`, `birdPair`, `birdSpectacle`,
`insect`, `emitFrom`).
A2. **Bone Dragon wings** (`Feathers.bone`): same Image-6 outer silhouette and 1px outline, built from an ivory
`#EDE6D6` arm bone, knuckle spur and 6 curved finger-ribs, with translucent ghostly teal membranes between them.
A3. **Ghost-outline bug (Image 9, Macaw).** Flapping wings leave black outline remnants. Find the cause (outline
frames/strokes not parented to the rotating wing container, a separate outline layer that is posed on a different
clock, or frames left behind when a pose rebuilds) and fix it at the root so every outline moves with its wing every
frame and is destroyed with it. Zero black trails in IDLE or CLIMB for every winged mascot.
A4. **Sizing.** Every mascot body reads at a balanced size against its peers inside the shared showcase rect.
Flying Squirrel: shrink to Squirrel/Bumblebee/Monarch/Moss Turtle size and join the bushy tail into the lower torso
with continuous shading and one unbroken 1px outline (no gap, no floating tail). Star Angler: standard mascot size
(it is tiny in Image 4).
A5. **Sky Dragon smooth glide.** Body, head, limbs and serpentine tail undulate as one continuous sine wave
(1.3 Hz, phase-offset per segment, eased — no snapping or per-limb jitter) alongside the jade-gold wind ribbons.
A6. **Noillirk Prime → Celestial Cloud-Leviathan** (TRUE NOILLIRK). Replace the gold/rainbow block creature with a
serpentine sky-dragon / cloud-whale leviathan, 1px `#0B101B` outline: scales `#1E1B4B`→`#312E81`, cloud-white
underbelly + mane `#F8FAFC`→`#BAE6FD`, starlight-cyan eyes and dorsal fins `#38BDF8`, small antique-gold crest horns
`#FACC15`. Twin Image-6 cloud-and-starlight wings `#E0F2FE`→`#38BDF8`→`#312E81`; tail undulates in an S-wave.
No random rainbow blocks, no crown floating behind the SHOP title.
A7. **Astral Sovereign → Starlight Astral Griffin** (TRUE NOILLIRK). Eagle head with silver-gold hooked beak
`#FEF08A`, swept starlight ear-tufts, cyan-white eyes `#38BDF8`, twilight-indigo lion body and forepaws
`#1E1B4B`→`#3B0764`, starlight-silver chest plumage `#E0F2FE`, small floating 3-star halo above the brow, tufted
comet tail. Large heroic Image-6 layered wings `#312E81`→`#38BDF8`→`#F8FAFC` tips. Keep the named wing handles the
spectacle expects (or update the spectacle you own to match).
A8. **IN A ROOM banners** (`Banner.luau`): full-art animated banners, zero black boxes, for Noillirk Prime (midnight
sky, silver clouds, swirling starlight currents, royal cyan-gold username), Astral Sovereign (deep-space nebula,
twinkling star clusters, starlight-cyan/silver username) and Tung-Tung Sahur (brainrot battle: tiny pixel props
from A9's list bouncing off his bat). Banner GUI counts stay within current banner budgets.
A9. Update Config descriptions for Prime and Astral to match the new creatures (keep ids, prices, perks).

## Package B — spectacles, takeovers, Best-Answer multiplayer
Owned files: `src/client/SkyTakeover.luau`, `src/client/Spectacles/{VoidCore,BoneDragon,StarAngler,TungTungSahur,
MoonFisher}.luau`, `src/client/Spectacles/Kit.luau`, `src/client/MascotSpectacle.luau`, `src/shared/SkyTakeoverOwner.luau`,
`src/client/init.client.luau`, `src/client/RoomPanel.luau`, `src/client/World/init.luau`, `src/client/Shop.luau`,
`src/server/RoundService.luau`, `tests/SkyTakeover.spec.luau` (+ new specs).

B1. **Stray shapes.** Remove the rounded-rectangle pill outlines and zig-zag lines from the Astral scene (Image 5),
the yellow pill + zig-zags under SHOP and the striped oval in front of Tung-Tung (Image 7), and the crown behind SHOP
and off-centre circles in the Prime scene (Image 8). Every ring/halo is centred on the mascot body anchor, never on
the screen centre or the title.
B2. **Void Core = Image 2 copied 100%**, centred on Void Core: big vertical glowing amber accretion oval
`#F59E0B` with `#FDE047` inner rim around a pitch-black round event horizon `#030308` with faint red-orange core
sparks; an edge-to-edge horizontal relativistic plasma beam (`#FEF08A` white-gold core tapering to `#F97316` orange
tips) across the full screen width through Void Core; several concentric circular/elliptical dotted lensing rings
(`#BAE6FD` / `#94A3B8`) expanding and rotating across the whole screen.
B3. **Bone Dragon** (Image 3): delete the green foot swoosh and the vertical white/green lines. Full-screen haunted
necropolis tint `#071314`; rising teardrop soul-flames `#5EEAD4`→`#CCFBF1` with wavy tails drifting bottom→top;
floating pixel skulls (horned/jawed) and graveyard bones (ribs, femurs, vertebrae) `#EDE6D6` with `#94A3B8` shade and
1px dark outline rising through mist; Bone Dragon breathes ghostly teal soul-fire from its jaw anchor.
B4. **Star Angler** (restore Image 4 and upgrade): translucent circular star-globe aura around Star Angler, glowing
star-tipped lure, crisp connected constellation lines; crescent moon much larger (110–130px, `#FEF9C3`→`#FACC15`) in
the upper-left sky; deep starry night sky with twinkling 4-point pixel stars and several glowing zodiac
constellations across the entire screen behind mascot and HUD.
B5. **Tung-Tung Sahur** (TRUE NOILLIRK): sunset-gold/crimson hype stage. Original pixel brainrot props — sneaker-shark,
bomber-croc, ballerina coffee-cup, cactus-in-shoes — fly in from both screen sides toward him; he swings his wooden
bat on `Kit.drumFrequency`/`drumStrikePhase`, and each strike smacks the nearest prop: bold golden impact shockwave
ring, comic `BONK!` / `POW!` / `+AURA` burst text, hit-sparks, prop launched spinning off-screen. Pool props/rings.
B6. **Prime and Astral takeovers** (match Package A's new creatures): Prime — deep royal twilight storm-cosmos
`#090D26`, luminous silver-gold cloud banks, concentric starlight astrolabe rings orbiting Prime's body anchor,
cascading cyan-gold lightning ribbons. Astral — panoramic deep-space nebula `#050314`, swirling violet-cyan nebula
clouds, 45+ twinkling stars, connected golden-cyan constellations, diagonal shooting-star comets, expanding
starlight shockwaves from the griffin on each wingbeat.
B7. **Best-Answer takeover (multiplayer, Party rooms).** Replace the current owner rule:
- Server (`RoundService`): add `submittedAt` (the accepted submit timestamp; nil for pass/timeout) and `rarity`-free
  data only — the client derives rarity from `Catalog`. Keep all existing fields; no scoring/persistence change.
- `SkyTakeoverOwner.select(climbers)` → Best-Answer Winner: highest prompt `points` (> 0); tie 1: rarest equipped
  mascot on the full ladder `TRUE NOILLIRK > OVER THE MOON > SKY HIGH > JET STREAM > CLOUD NINE > KITE > TREETOP >
  GROUNDED`; tie 2: earliest `submittedAt`; final: lowest userId. Deterministic so every client agrees.
- If the winner's mascot has a full-screen scene (SKY HIGH / OVER THE MOON / TRUE NOILLIRK) every client plays the
  winner's full-screen background behind the stage. Otherwise nobody gets a background takeover that prompt.
- Show a non-blocking pill below the top HUD (safe-area aware, clear of the board drawer on 375px) to everyone:
  `★ BEST ANSWER: <WinnerName> • <MascotName>`, tinted in the winner mascot's tier colour. Show it whenever a winner
  exists, even without a takeover scene.
- Every player still sees their OWN mascot's character-attached climb animation (wingbeats, Tung-Tung bat, Bone
  Dragon breath, Sky Dragon glide …) and never a second full-screen background unless they are the winner. Other
  climbers get compact character-attached auras (≤ 150px radius) from the one shared VFX pool; keep 60 FPS.
- Solo/Daily/Classic/Ranked: the local player is the only climber; their SKY HIGH+ scene plays as today, no pill.
B8. Update/extend `tests/SkyTakeover.spec.luau` for the new owner rule (points, both tie-breaks, no-scene winner).
