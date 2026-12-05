# CODEX GOAL 9 — Mascot flight overhaul, pixel feather wings, balloons, scale, persistent gear, tier rewards

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house helpers
(`Screen.*`, `Ui.make`, `Theme`, `Pixel.*`, `Spectacles/Kit`, `Spectacles/Feathers`). ORIGINAL art only. Edit ONLY the
files your worker owns; never revert changes you did not make (the tree has uncommitted goal-8 work — keep it).
Finish every worker with `stylua src tests`, `stylua --check src tests`, `selene src`, every `tests/*.spec.luau` with
lune, and a report: files changed, what was implemented, what is NOT verified (be honest — no Studio access).

Reference notes (the boss saw the screenshots; you cannot):
- **REF-WING (primary wing reference):** classic pixel-art angel wings. Hard stepped pixel edges, NO smooth gradients,
  NO rounded capsules/bubbles. Three readable tiers: small scalloped coverts at the top edge, a row of secondaries, and
  long pointed primaries fanning down/out. Each feather is a separate tapered pixel shape with a pointed tip; a 1-px dark
  outline (#1E3A6E-ish for the white wing) around the silhouette and between tiers; 2–3 flat shading bands (light fill,
  mid shade, darker tip/underside), small pixel highlight along the leading edge. Silhouette reads clearly at 1x.
- **Today's problems seen in Studio:** feather wings are soft rounded capsules with gradients (Phoenix, Macaw,
  Noillirk Prime, Astral Sovereign, Bone Dragon); Macaw's downward particles are a random confetti of squares under the
  body, unrelated to the flap; Flying Squirrel shows a flat brown tan triangle membrane with a big beige tail stick
  hanging below and 3 balloons; Moon Fisher's ascent is barely visible (tiny body, a crescent off to the side, faint
  constellation dots); flying mascots still carry 3 balloons on Home.

## Worker W1 — flight engine + pixel feather wings (winged mascots)
Owns: `src/client/MascotSpectacle.luau`, `src/client/Spectacles/Kit.luau`, `src/client/Spectacles/Feathers.luau`,
`src/client/Mascots/Pixel.luau`, and Spectacles + Mascots files for: Phoenix, GoldenEagle, Stork, Macaw, Owl, PrismOwl,
Albatross, BoneDragon, NoillirkPrime, AstralSovereign, Bumblebee, Monarch, Dragonfly, Ladybug.

1. **Flight states** in the engine, derived from `climbAlpha` and its rate (no new API for callers):
   `idle → prep → ascent → sustain → decel → stop → settle`. prep: short anticipation crouch (~0.15 s); decel when
   alpha starts falling: flap amplitude/frequency ease down; stop: a braking pose (wings flare up/forward for winged,
   overshoot-and-settle bob for hoverers) then damped return to idle. Handle interrupts (alpha rising again during
   decel) without snapping. Recipes receive `ctx.state` (string) and `ctx.phase` (normalized 0..1 flap/cycle phase)
   plus the existing step args.
2. **Animation-synced emitter** in Kit: `kit.emitter(config)` with per-mascot `{ kind, burstPhase, burstEvery, burst,
   trickle, direction, speed, lifetime, size, offset, stateScale }`. It fires a burst when the recipe's flap phase
   crosses `burstPhase` (the downstroke) but only every `burstEvery` strokes, small trickle in between, intensity scaled
   by state (0 in idle/settle, peak in ascent). Driven by phase crossing, never by wait loops. Pooled; stage total
   ≤ 65 active sprites INCLUDING Shop launch pixels and wind streaks (fix: Shop preview currently reaches 85 — expose a
   remaining-budget getter so Shop can respect it; W2 wires Shop).
3. **Pixel feather wings:** rewrite `Feathers.wing` to build REF-WING-style wings from crisp pixel rows (use
   `Pixel.rig`-style 3-px cells or Frames on an integer grid; no UIGradient, no UICorner on feathers). Each feather is its
   own hinged layer so it can lag slightly, but the silhouette must stay sharp: coverts (scalloped), secondaries,
   primaries with pointed tips, 1-px outline, 2–3 flat shade bands, leading-edge highlight. Two joints (shoulder + wrist)
   kept. Palettes per mascot (Phoenix ember gold/orange/red, GoldenEagle bronze, Stork white with black primaries,
   Macaw red/blue/yellow bands, Owl tawny barred, PrismOwl iridescent lilac/cyan, Albatross white/grey long narrow,
   BoneDragon bone struts with tattered spectral-blue feathers, NoillirkPrime gold/magenta/cyan seraph long sharp,
   AstralSovereign violet/cyan with star pixels). Same API as today so B2 callers keep working.
   `Feathers.insect`: crisp pixel membranes with vein lines (Bumblebee pair blur, Monarch orange/black with white dots,
   Dragonfly 4 slim veined, Ladybug hindwings under the spotted shell) — no rounded paddles.
4. Wire every owned recipe to the states + emitter: downstroke burst particles appropriate to each mascot (feathers,
   embers, soul wisps, star motes, pollen, prismatic sparks). Distinct stop for each. Body pose (Pixel.motion) must show
   prep/ascent/stop too — readable with particles disabled.
5. Report a per-mascot table: flight class, wing style, burst config, stop behaviour.

## Worker W2 — balloons, flight classes, scale, persistent gear, goal-8 leftovers
Owns: `src/shared/Config.luau`, `src/client/Mascot.luau`, `src/client/Balloons.luau`, `src/client/init.client.luau`,
`src/client/Screens/Home.luau`, `src/client/Screens/Toolbar.luau`, `src/client/Shop.luau`,
`src/client/Screens/Multiplayer.luau`, `src/client/Banner.luau`, `src/shared/Percentile.luau` (only to keep it working),
`tests/Catalog.spec.luau`.

1. Config: add `flight` to every mascot — one of `balloon_assisted | winged | gliding | jet | magical | hovering |
   other_self_flying` — by design intent. Balloon-assisted ONLY for GROUNDED/TREETOP creatures that cannot fly
   (e.g. Capybara, Krill, SkyFrog, Snail, Squirrel, MossTurtle, CloudShiba-style rides decide by design; Balloon and
   RedBalloon ARE balloons). FlyingSquirrel = gliding (no balloons). Catalog spec asserts every mascot has a valid flight.
2. `Mascot.luau`: balloons render only for `balloon_assisted` (Home, Shop stage, ascents, multiplayer room views);
   no leftover strings/attachment offsets for others. Balloon COUNT is still gameplay (lives) — keep HUD/logic intact,
   only hide the bundle visually. Keep the True Noillirk crown morph working.
3. Scale: optional per-mascot `stageScale` exists (SkyWhale 1.7, StarAngler 1.4, NoillirkPrime 1.3, AstralSovereign
   1.3). Keep those five (incl. BoneDragon) at their CURRENT gameplay size. All others: moderate gameplay boost via a
   default (≈1.3) unless the mascot sets its own. Home preview gets an extra multiplier (≈1.45) applied ONLY while
   phase == Home; gameplay/round always recomputes from base × stageScale (never cumulative — derive, don't mutate).
   Keep the Home mascot centred between title and dock without overlapping either.
4. Persistent settings gear: ONE gear button on a persistent top layer of the main ScreenGui (not inside Home), placed
   in the Roblox topbar row right after the Mic icon exactly as today (`GuiService.TopbarInset` + 8 px, y aligned with
   Roblox icons), visible and in the same pixel position on Home, Shop, PLAY TOGETHER, Setup, Round, Reveal, Results.
   Remove the Home-owned gear. Clicking it opens Settings from any screen (during a round it must not break the round;
   reuse the existing toggle/openSettings path). Remodel the icon as crisp pixel art: 8 even teeth, inner ring, hollow
   centre, light fill + dark 1-px outline, on the dark rounded 44x44 button with hover/pressed states. Zero duplicates.
5. Goal-8 leftovers: Shop preview total active sprites ≤ 65 (use W1's budget getter if present, else cap launch pixels +
   streaks locally); Shop showcase scale fits width AND height incl. stageScale (375 px); Multiplayer seconds slider
   drag tracks only its initiating InputObject; Banner strict-type fixes at the royal cloud palette and scene iterator;
   royal banner name readable at 375 px with the TRUE NOILLIRK pill never clipping; remove the unused
   `Config.Percentile` table (Percentile no longer reads it).

## Worker W3 — tier reward moments + True Noillirk = 200 (runs AFTER W2)
Owns: `src/shared/Scoring.luau`, `tests/Scoring.spec.luau`, `src/client/Screens/Reveal.luau`, new
`src/client/TierFx.luau`, the reveal hook lines in `src/client/init.client.luau` (`trueNoillirkBurst` and the
`payload.tier` branches only), `src/client/Screens/Info.luau` (ladder text only).

1. True Noillirk awards exactly **200** points (Scoring tier; update spec and any UI that prints the value). Verify
   the server settles a tier once per prompt (no double grant on reveal replays/reconnect) and the percentile's
   `prompts*100` max still works (score efficiency may exceed 1 — clamp).
2. `TierFx.luau` with three distinct pooled, Reduce-Motion-aware sequences, triggered once per revealed prompt:
   - **Jet Stream:** horizontal speed streaks, directional airflow, a momentum burst, red/white crisp pixels (~1.2 s).
   - **Sky High:** vertical rising light columns, sky-air swirls, layered gold particles, elegant reveal (~1.6 s).
   - **True Noillirk (the best moment in the game, ~3 s):** buildup (screen subtly darkens/vignettes, energy pixels
     gather toward the mascot), climax (layered radial prismatic pixel bursts gold/magenta/cyan, expanding rings,
     unique prismatic feather + star sparks, dramatic "TRUE NOILLIRK +200" title reveal with scale-in), finish
     (graceful fade back). Clear beginning/climax/end, restraint, ≤ 65 active sprites, guarded against re-trigger.
   Replace the existing `trueNoillirkBurst` with TierFx and keep the balloon→crown morph.

## Worker W4 — non-winged mascots, Flying Squirrel, Moon Fisher, full audit (runs AFTER W1, parallel to W3)
Owns: Spectacles + Mascots files for every mascot NOT owned by W1, plus `docs/MASCOT_AUDIT.md`.
1. Use W1's states + emitter. Mechanism-appropriate effects: jet exhaust pulses (Airship propellers/steam,
   FlyingSaucer, Satellite thrusters), magical energy (VoidCore, MoonFisher, StarAngler, CometGecko, TungTungSahur),
   hover shimmer (JellyPuff, Thundercloud, SkyWhale, SolarKoi, SkyDragon, NimbusAlpaca/CloudShiba cloud rides),
   balloon bob for balloon_assisted. Distinct stop per mascot.
2. **Flying Squirrel:** rebuild as a readable flying squirrel: head, four limbs spread at the membrane corners, a taut
   patagium membrane between them (pixel art, outlined, shaded), bushy tail as a rudder (not a stick), no balloons.
   Glide ascent (body tilts, membrane billows), controlled braking flare and hover.
3. **Moon Fisher (hard to see):** make the ascent obvious with the mascot itself — bigger readable body pose change,
   rod cast arc, line whip, crescent moon rising WITH it, constellation lines that clearly draw; idle vs ascent vs stop
   visible with particles disabled.
4. `docs/MASCOT_AUDIT.md`: every mascot in `Config.Mascots` — flight class, issues found, fix applied (or "none"),
   what remains unverified.
