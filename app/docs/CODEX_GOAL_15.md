# CODEX GOAL 15 — mascot remodels & bug fixes, flight lines, Star Angler, Moon Fisher

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers (`Pixel`, `Plumage`, `Kit`, `Feathers`, `Screen`, `Ui`, `Theme`). Procedural pixel GUI only, no new asset ids.
Smallest complete diff in YOUR package's owned files only — two other workers edit the other packages at the same
time. Finish with `stylua` on changed files, `selene src`, and every `tests/*.spec.luau` via lune; report changed
files and verbatim results. Keep CLIMB size = IDLE size (`showcaseBounds`), HUD ZIndex layering, pooled caps
(`Kit.mascotLimit` 240 active GUI objects per mascot incl. spectacle, `PARTICLE_LIMIT` 65,
`SkyTakeover.activeLimit` 90 per scene), Reduce Motion fallbacks, 1px dark outlines, 3D pixel shading (hi/main/lo
ramps, never flat single-colour blocks). **Zero circles** (no `UICorner` 0.5 discs/puffs), no dark boxes in banners.
`ColorSequence` max 20 keypoints — assert before building. Every particle pooled; nothing leaks after teardown.
Good precedent for sculpted rigs: `Mascots/Plumage.luau`, `Mascots/Phoenix.luau`, `Mascots/Albatross.luau`,
`Mascots/NoillirkPrime.luau` (`Pixel.rig(..., "scanlines")` + `part(x, y, rows, 0)` + `Pixel.hinge`).
Shop stage preview IDLE/CLIMB is the main place these are seen (`src/client/Shop.luau`, `MascotSpectacle.luau`).

References in `docs/`: `ref15_1_monarch_glitch.png` (Monarch now: huge detached wings, tiny squished body),
`ref15_2_hotair_ref.png` (Hot-Air Balloon target: coral-red/cream vertical stripes, dark rope netting, golden sky,
pixel clouds, sun), `ref15_3_paperplane_now.png` (flat triangle + red line in its banner),
`ref15_4_squirrel_now.png` (Squirrel CLIMB now), `ref15_5_frog_ladybug_bugs.webp` (Pond Frog CLIMB with detached
leg shapes; Ladybug CLIMB with its middle body going transparent), `ref15_6_angler_moonfisher.webp` (panel 1 Star
Angler now; middle panel = Moon Fisher target: big crescent moon nestled in soft clouds with a figure fishing from
the curve; panels 2 = Moon Fisher now).

## Package A — Monarch, Ladybug, Pond Frog, Squirrel
Owned: `src/client/Mascots/{Monarch,Ladybug,SkyFrog,Squirrel}.luau`,
`src/client/Spectacles/{Monarch,Ladybug,SkyFrog,Squirrel}.luau`, new specs `tests/Grounded15.spec.luau`.
(`Feathers.insect` is shared and NOT yours — draw Monarch's wings locally with `Plumage`/`Pixel` if needed.)

A1. **Monarch** (`TREETOP`): balanced butterfly. Body ~45% of wing height: segmented black thorax + abdomen with
white dots, round head with two curled antennae (knobbed tips). Forewings + hindwings attached at the thorax, symmetric,
3D-pixel orange `#F28C28`/`#FFB347` hi / `#C4561A` lo cells, gold `#FFD166` inner glow, black `#1A1A1A` veins and
borders with white margin spots, 1px outline. Smooth flutter (wing hinge at the body, near/far wing fold) IDLE slow,
CLIMB faster. Total art no wider than the old Monarch IDLE bounds.
A2. **Ladybug** (`GROUNDED`): in CLIMB the middle of the body turns transparent (see ref) — find the cause (a
`Pixel.fade`/transparency tween, an alpha on a packed scanline, ZIndex under the elytra, or the spectacle hiding
parts) and fix at the root so the red domed shell with black spots + body stay 100% opaque all the time. Add a spec
that samples every body GUI object across IDLE+CLIMB frames and asserts `BackgroundTransparency == 0` for the shell
and body.
A3. **Pond Frog** (`SkyFrog`, GROUNDED): delete the detached leg shapes in CLIMB (and any stray capsule ring under
it). CLIMB: frog sits on a lily pad atop a small rippling pixel pond surface (2-3 stepped blue tones, animated
ripple rows, 3 green lily pads with notches, swamp-moss tufts), its pink pixel tongue periodically shoots
upward/outward (segmented, tip blob) to catch a buzzing pixel fly (2-frame wing flicker, wobbling path) that
respawns after being caught. Balloons stay as today if the frog uses them.
A4. **Squirrel** CLIMB: keep the model; acorns (cap + nut, 3 tones) and hazelnuts tumbling/rotating down in the
background behind the mascot + a few leaf flutters, pooled (<= 14 objects), wrapping when off-stage. Reduce Motion:
none.

## Package B — Hot-Air Balloon, Paper Plane, flight/wind lines
Owned: `src/client/Mascots/{HotAirBalloon,PaperPlane,JellyPuff,Axolotl,Dragonfly}.luau`,
`src/client/Spectacles/{HotAirBalloon,PaperPlane,JellyPuff,Axolotl,Dragonfly}.luau`,
`src/client/Spectacles/Kit.luau` (you may add ONE shared helper `Kit.windLines`), new spec `tests/Flight15.spec.luau`.

B1. **Hot-Air Balloon** (`KITE`): larger (~1.4× current height, within budget) envelope with alternating vertical
coral-red `#E0624F`/`#C44B3C` and cream `#F6E7C8`/`#E5CFA6` stripes shaded as a sphere (lit upper-left, shadow
lower-right), dark `#4A2A22` rope netting diagonals over the top, suspension cables down to a woven wooden basket
(`#8B5A2B`/`#6B4220` weave), 2-3 sandbags hanging off the basket rim, open neck between envelope and basket.
1px dark outline. CLIMB: fade in (alpha over ~0.6 s) behind the balloon a fluffy stepped-pixel cloud and a warm
glowing pixel sun (stepped rings of `#FFE9A3`/`#FFD36B`, no circles — stepped octagon), and a flickering orange-gold
burner flame (3-4 tongue frames) in the open neck; gentle rise bob. IDLE: no flame (or tiny pilot flame), no sun.
B2. **Paper Plane**: 3D folded origami — upper wing face lit `#FFFFFF`/`#F1F5F9`, lower fold `#CBD5E1`, center
crease shadow `#94A3B8`, keel underside `#64748B`, 1px `#0B0B12` outline; slight bank in CLIMB.
B3. **Wind lines**: `Kit.windLines(parent, count, tint)` → pooled thin pixel streak segments (2-3 px tall, 12-40 px
long, dashed) drifting past behind/around the mascot opposite to travel direction, fading in/out; subtle in IDLE,
denser/faster in CLIMB. Apply to Paper Plane, Jelly Puff, Axolotl, Dragonfly (<= 10 objects each).

## Package C — Star Angler, Moon Fisher, banners
Owned: `src/client/Mascots/{StarAngler,MoonFisher}.luau`, `src/client/Spectacles/{StarAngler,MoonFisher}.luau`,
`src/client/SkyTakeover.luau` (StarAngler/MoonFisher scenes only), `src/client/Banner.luau`,
`tests/SkyTakeoverScenes.spec.luau` + new spec `tests/Moon15.spec.luau`.
Reuse the Capybara look from `src/client/Mascots/Capybara.luau` (read it; do not edit it).

C1. **Star Angler** (`OVER THE MOON`) CLIMB: stage darkens smoothly (~1 s) into deep midnight abyss (`#030712` →
`#0B1A3A` gradient overlay, no hard box edges at the stage borders); the dangling lure glows progressively brighter
over the climb (stepped glow cells, golden `#FDE68A` core → cyan `#67E8F9` halo) and casts a soft golden-cyan light
cone; silhouetted + glowing pixel fish (3-5, different sizes, tail flick) swim across, brighter while inside the cone;
twinkling stars emerge in the dark. Reduce Motion: static darker stage + lit lure. Must fade back out on IDLE/stop.
C2. **Moon Fisher** remodel: big luminous 3D-pixel golden crescent moon (`#FFF3B0`/`#FFD84D`/`#E0A82E` with a
cool shadow edge) nestled in soft stepped pixel clouds (white/lavender, no circles) with twinkling stars; our
signature Capybara (from Capybara.luau colours/shape, smaller) sits on the inner curve of the crescent holding a
wooden rod with tiny cute 3D-pixel paws (2-3 cell paws with highlight). Starlight fishing line + glowing bobber dangle
below the moon and sway; clouds drift, stars twinkle; every 3-7 s (seeded random) the capybara tugs the rod upward
(rod tip rises, line jerks taut, capybara squints/bounces) as if hooking a star-fish. Replace the old boy figure
completely. Update the MoonFisher takeover scene if it duplicates the moon (keep at most one big moon on screen).
C3. **Banners** (`Banner.luau`, reuse the Pixel cloud rig approach): Hot-Air Balloon — warm golden sky gradient,
pixel clouds, glowing stepped sun, small coral-cream balloon; Paper Plane — remove the stray red line (find what draws
it), clean breezy sky-blue + pixel clouds + wind streaks; Star Angler — deep-space lantern glow, swimming pixel fish,
stars; Moon Fisher — glowing crescent in clouds, stars, tiny capybara fisher silhouette. Badge never clipped,
username high-contrast, zero dark boxes, zero circles.
