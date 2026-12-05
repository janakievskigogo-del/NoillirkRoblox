# CODEX GOAL 10 — IDLE-scale lock, Image-9 wings, Astral Sovereign redesign, full-environment spectacles

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house helpers
(`Screen.*`, `Ui.make`, `Theme`, `Pixel.*`, `Spectacles/Kit`, `Spectacles/Feathers`). All art ORIGINAL pixel art built
from Frames (no image uploads, no copying other games). Smallest complete diff. Edit ONLY the files your package owns;
another Codex worker edits the other package's files AT THE SAME TIME — never touch, format or revert them. The working
tree already has large uncommitted changes from earlier goals: they are the baseline, keep them.
Finish by running `stylua <only your files>`, `selene src`, and every `tests/*.spec.luau` with lune; report verbatim.

Shared rules for both packages:
- Keep unlocks, Feather balances, server validation, Ranked perks and every HUD/topbar `ZIndex` exactly as they are.
- Every effect is delta-time driven, pooled (create once, toggle `Visible`/transparency, never create per frame), with a
  hard active-instance cap, and has a `Screen.reduceMotion` fallback (static tinted backdrop + static mascot pose, no
  moving particles).
- Outline colour for new pixel art: `#0B101B` (or a dark mascot-matched border), 1 px at art scale.

---------------------------------------------------------------------------------------------------------------------
## Package A — scale lock, Image-9 wings, bone wings, Astral Sovereign body + banner

Owns: `src/client/Mascot.luau`, `src/client/Spectacles/Feathers.luau`, `src/client/Mascots/*.luau` (all body files),
`src/client/Banner.luau`, and the Spectacles files for GoldenEagle, Stork, Macaw, Owl, PrismOwl, Albatross.
Does NOT own: `Shop.luau`, `MascotSpectacle.luau`, `init.client.luau`, `RoomPanel.luau`, `World/*`, `TierFx.luau`, or
the Spectacles files for Phoenix, SkyWhale, SkyDragon, CometGecko, VoidCore, MoonFisher, BoneDragon, StarAngler,
RedBalloon, NoillirkPrime, AstralSovereign, TungTungSahur (Package B owns those).

### A1. IDLE → CLIMB shrink (root cause)
`Shop.luau:891` fits the stage with `scale = min(1.85, w / bounds.Width, h / bounds.Height)` where `bounds` comes from
`Mascot.showcaseBounds(climbing, …)`. When climbing it returns the `460x410` climb rect (or `CLIMB_ART`/`MOON_ART`), so
the mascot drops to <50% (Cloud Shiba 1.0 → ~0.45). Fix inside `Mascot.luau` only: `showcaseBounds` must return the
SAME body bounds for climbing and idle (the idle/body rect for that mascot, home flag still respected). Climb art is
allowed to overflow and gets clipped by the stage. Result: every mascot is 100% of its IDLE size in CLIMB (~115–130 px
on the Shop stage), in Shop preview and in round ascents. Also check `Mascot.luau` never applies a smaller
`stageScale`/`displayScale` when a climb starts. Remove constants (`CLIMB_ART`, `MOON_ART`, `fullClimbArt`, …) that
become unused.

### A2. Image-9 wing geometry (`Feathers.wing`)
Keep the public API exactly (Package B calls it in parallel):
`Feathers.wing(parent, x, y, { span, rows?, side, palette = {core, mid, tip, quill, outline?}, glow?, tattered? }) -> Wing`,
`Feathers.pose(wing, shoulder, wrist, lag)`, `Feathers.insect(...)`. You may ADD optional fields only.
Redraw the wing so it matches the reference (`docs` image 9: a pair of pixel angel wings):
- Swept-back outer leading edge rising ~32° from the shoulder root to a crisp pointed upper wingtip; the wing curves
  upward and outward, trailing edge scalloped.
- 1 px dark outline around the silhouette and between primary feather tips.
- 2 rows of small rounded covert feathers at the shoulder, fanning into 6–7 staggered scalloped primaries/secondaries
  along the lower/outer curve.
- 3-tone shading per feather: bright leading-edge highlight (`palette.core`), mid body (`palette.mid`), darker shadow
  under each overlapping layer (`palette.tip`/derived darker). Repaint per mascot palette.
- 2 joints (shoulder + wrist). Flap cadence in callers: −24° downstroke to +28° upstroke at 1.4–2.0 Hz, plus a few
  pooled shedding feather/sparkle motes.
Apply to GoldenEagle, Stork, Macaw, Owl, PrismOwl, Albatross (your spectacle files) with a custom palette each; any
wing drawn in their `Mascots/*.luau` idle body must use the same silhouette.

Add `Feathers.bone(parent, x, y, { span, side, glow? }) -> Wing` (same `Wing` type, works with `Feathers.pose`):
Image-9 silhouette + outline, interior = ivory skeletal arm (humerus/radius/ulna along the leading edge, `#EDE6D6`
highlight, `#B8AE9A` joints) with a sharp claw spur at the ~32° bend, then 6 long curved separated finger-rib bones
fanning down in the Image-9 feather stagger, joined by translucent teal membranes (`#2DD4BF`, transparency 0.62) that
shimmer (transparency oscillates) while flapping. Package B calls it from `Spectacles/BoneDragon.luau`; you update the
idle wings in `Mascots/BoneDragon.luau` to match.

### A3. Astral Sovereign redesign (`Mascots/AstralSovereign.luau` + its banner)
Delete the diagonal pill/capsule silhouette entirely. New body: regal Celestial Star-Phoenix / Astral Seraph, 1 px
`#0B101B` outline, immediately readable at Shop-card size:
- Head: proud avian-dragon head, royal twilight indigo `#1E1B4B`, golden-cream beak/crest `#FEF08A`, glowing eyes
  `#38BDF8` with `#FFFFFF` glint; a floating 3-point star-halo crown (`#FACC15`, `#38BDF8` core) 6 px above the head.
- Torso: sculpted chestplate `#2E1065` with constellation filigree (`#FDE047`, `#22D3EE`) and a luminous star-core gem.
- Two wing pairs via `Feathers.wing`: upper pair 1.25x body span, lower seraph winglets 0.75x span angled 20° lower;
  iridescent palette violet `#7C3AED` → cyan `#38BDF8` → gold tips `#FDE047`.
- Tail: three long curved ribbon comet plumes (`#6366F1` → `#EC4899` → `#FDE047` tips) trailing −75°..−105° in a
  gentle wave.
- Idle animation: gentle figure-eight wing beat, crown bob, tail wave. Export whatever B needs (e.g. wing handles on the
  returned model table) and document it in a 3-line comment at the top of the file.
- `Banner.luau`: full-art animated astral-nebula + golden star-crown `IN A ROOM` banner for AstralSovereign (no dark box
  behind icon or username; readable on desktop and at 375 px width). Keep other banners unchanged.

---------------------------------------------------------------------------------------------------------------------
## Package B — full-environment spectacle engine + multiplayer sky rule

Owns: new `src/client/SkyTakeover.luau` (name it so), `src/client/MascotSpectacle.luau`, `src/client/Shop.luau`,
`src/client/init.client.luau`, `src/client/RoomPanel.luau`, `src/client/World/*`, `src/client/TierFx.luau`,
`src/client/Spectacles/Kit.luau`, the Spectacles files for Phoenix, SkyWhale, SkyDragon, CometGecko, VoidCore,
MoonFisher, BoneDragon, StarAngler, RedBalloon, NoillirkPrime, AstralSovereign, TungTungSahur, plus any server/shared
replication field strictly needed for B3 (read-only data, no scoring change).
Does NOT own: `Mascot.luau`, `Feathers.luau`, `Mascots/*`, `Banner.luau` (Package A). Use `Feathers.wing` with its current
signature; call `Feathers.bone(parent, x, y, { span, side, glow? })` for Bone Dragon (A adds it in parallel; if it is
not there yet when you test, guard with `if Feathers.bone then … else Feathers.wing(...) end`).
Do not change the Shop stage fit math at `Shop.luau` ~891 except what B2 needs (A fixes the shrink in `Mascot.luau`).

### B1. Engine
`SkyTakeover.create(parent: GuiObject, zIndex: number)` → controller `{ play(mascotId, alpha), stop(), update(dt),
destroy() }`. It fills its parent edge-to-edge, sits BEHIND the mascot layer and every HUD element (prompt cards, timers,
Shop cards/info panel, IN A ROOM banners, topbar inset), fades in/out with climb alpha, is pooled with a cap of ≤ 90
active GuiObjects per takeover, and on `Screen.reduceMotion` shows only the static tinted backdrop + static set pieces.
Each high-tier mascot registers a scene recipe (`SKY HIGH`, `OVER THE MOON`, `TRUE NOILLIRK` in `Config`). Mount it:
- Shop: behind the stage mascot, filling the whole stage (not the carousel / info panel), shown in CLIMB mode.
- Rounds (`init.client.luau`): behind the world mascot, over the world backdrop, during the local ascent.
The mascot itself stays at 100% IDLE size; character-attached effects stay in the mascot's Spectacles file and must be
bold and high-contrast against both the forest and the takeover sky.

### B2. Scenes (exact designs; original art)
SKY HIGH (`#FACC15`):
- Phoenix: backdrop `#451A03` overlay 0.48 + 6 diagonal golden rays (`#FDE047`, 0.20 opacity, 35° up-right) edge to edge.
  Mascot: fire wings (`#FEF08A` → `#F97316` → `#DC2626` tips) −26°..+30°, two translucent solar-flame wing arcs 1.8x
  mascot width behind it, golden embers `#FBBF24` rising 85°–95° at 90–140 px/s.
- Sky Whale: gradient `#0C4A6E` → `#1E3A8A` at 0.52, 3 layered pixel cloud banks (`#E0F2FE`, `#BAE6FD`) drifting
  left→right 45–85 px/s full width. Mascot ±12° sine swim, cyan-aqua aurora mist wake (`#38BDF8` → `#A5F3FC`) from the
  fluke, sea-star bubbles rising.
- Sky Dragon: jade tint `#064E3B` 0.50, diagonal (28° up-right) emerald/gold wind ribbons (`#34D399`, `#FDE047`) across
  the stage. Mascot S-curve ±14° roll inside a large translucent coiling jade-gold wind spiral rising, gold scale glints.
- Comet Gecko: cobalt `#0F172A` 0.58, 14 diagonal meteor trails (42°, top-right → bottom-left, `#22D3EE`/`#FACC15`).
  Mascot tilted 22° up surfing a curved cyan-gold plasma comet tail (`#06B6D4` → `#FEF08A`) shedding 4-point star shards.
OVER THE MOON (`#EC4899`):
- Moon Fisher (today's climb is too faint — make it bold): midnight `#090D24` at 0.80, a 175 px crescent moon
  (`#FEF9C3` → `#FDE047`, tilted −22°) descending to X 24% Y 22%, a wide 28° moonbeam (`#FEF08A` 0.18), 30+ twinkling
  4-point pixel stars (`#FFFFFF`, `#BAE6FD`, `#FDE047`) and 2 px cyan constellation lines (`#38BDF8`). Mascot casts its
  line 35° up-right; golden-cyan star-orbs spiral along the line into the hook.
- Void Core: void `#070514` at 0.85, 3 counter-rotating octagonal rift rings (`#A855F7`/`#EC4899` neon edges, rotated
  15°/45°/75°) spanning the stage, magenta/cyan star-streaks (`#F472B6`, `#22D3EE`) spiralling inward on 35° curves.
  Mascot centred in a −18° tilted twin plasma corona (`#EC4899` inner, `#38BDF8` outer), vertical polar beams pulsing.
- Bone Dragon: emerald-obsidian mist `#061412` at 0.82, low teal fog `#134E4A` 0.45, 8–10 tall jagged gothic bone
  spires / floating rune-vertebra obelisks (`#E7E5E4` with `#10B981` rune cracks) rising from the bottom across the full
  width, teal soul wisps (`#2DD4BF` → `#A7F3D0`) rising. Mascot beats `Feathers.bone` wings and breathes a sweeping arc of
  emerald-cyan soul fire. (No ribcage set piece.)
- Star Angler: abyss `#040B1A` 0.85, swaying (±12°) bioluminescent beams (`#38BDF8`, `#818CF8`, 0.16), 3 drifting zodiac
  constellations (2 px `#67E8F9` lines, pulsing `#FFFFFF` nodes). Mascot swings a star lure (`#FDE047` → `#22D3EE`)
  emitting expanding circular sonar-starlight rings.
- Red Balloon: crimson storm `#450A0A` → `#7F1D1D` at 0.74, drifting dark-ruby clouds, 20+ glossy crimson balloons
  (small far → large near, white specular, strings) rising 85°–95° with gentle sway across the width. Mascot bobs centre
  with a scarlet wind-ring and upward red ribbon trails.
TRUE NOILLIRK (prismatic gold-magenta-cyan; visibly two levels richer than OVER THE MOON):
- Noillirk Prime: astral indigo `#09051D` 0.86 + animated 30° prismatic aurora curtains (`#FACC15`, `#22D3EE`, `#F43F5E`
  at 0.35); 3 concentric golden astrolabe rings (260/360/460 px, tilted −15°/+20°/0°) counter-rotating with degree ticks
  and orbiting 8-point stars; a colossal golden-prism crown (`#FEF08A` → `#F59E0B`) at Y 14% casting 7 god-rays fanned
  −35°..+35°. Mascot beats wide royal `Feathers.wing` wings shifting `#FACC15`/`#38BDF8`/`#EC4899`, releasing rainbow-gold
  comets and prism bursts on each downstroke.
- Astral Sovereign (best in game): nebula cosmos `#050314` base + layered swirling nebula clouds (`#6D28D9`, `#DB2777`,
  `#0284C7` at 0.55), 45+ multi-size twinkling stars, golden-cyan constellation geometry edge to edge; a 340 px
  golden-violet star-gate halo tilted −12° at Y 18% raining 38° diagonal comets (`#FEF08A`, `#38BDF8`, `#F472B6`) with
  stardust trails; aurora ribbons behind the mascot. Mascot (A's new body) beats BOTH wing pairs in a figure-eight
  cadence, expanding golden-cyan shockwaves + floating prismatic crystal shards on each downstroke.
- Tung-Tung Sahur: design an ORIGINAL full-environment TRUE NOILLIRK takeover of the same richness as Prime/Astral,
  themed on its existing look (pre-dawn drum/rhythm: e.g. a midnight-to-dawn sky with a giant glowing drum-moon,
  concentric beat shockwaves synced to its drum hits, rising lantern lights). Keep it clearly distinct from the other two.

### B3. Multiplayer sky rule (rounds)
- At most ONE full-screen takeover at a time. Owner selection per prompt:
  1. If the local player's mascot is SKY HIGH+ and climbed this prompt → local player's takeover.
  2. Else the room's best climber this prompt: TRUE NOILLIRK > OVER THE MOON > SKY HIGH, tie → most metres gained this
     prompt (then lowest UserId for determinism). Their takeover plays for the whole lobby with a sleek top status pill
     `★ <MASCOT NAME> TAKEOVER — <Username>` placed below the `GuiService:GetGuiInset()` topbar safe area, not covering
     prompt cards or timers, readable at 375 px.
- Every other climber: no competing full-screen overlay. Their mascot's signature wingbeats/trails/attached effects play
  inside a 160 px radius around their mascot where it is rendered (if other climbers are only shown as `IN A ROOM`
  banner rows, play a compact aura on that row's mascot icon) and their full-art `IN A ROOM` banner pulses.
- One shared pooled particle/beam budget across all climbers in the room (takeover + auras), hard cap so a full lobby
  holds 60 FPS. Use existing replicated round results for tier/metres; add a read-only field only if missing.

### B4. Self-check
Add `tests/SkyTakeover.spec.luau` covering the pure owner-selection function (tier order, metre tie-break, local-first
rule, no SKY HIGH+ climbers → nil). Put that pure function in a ModuleScript lune can require (e.g. `src/shared/`).
