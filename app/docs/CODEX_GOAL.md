# Codex goal: Noillirk rebuild (4 milestones)

You are the worker. Build ALL 4 milestones below completely in this Rojo project (`app/`), in order,
without stopping early. Do not ask questions; pick sensible defaults and note them in `docs/STATUS.md`.
Read every file in `src/`, `tests/`, `docs/SPEC.md`, `docs/STATUS.md` first. Keep the existing structure
(Rojo: `src/shared` -> ReplicatedStorage.Shared, `src/server` -> ServerScriptService.Server,
`src/client` -> StarterPlayerScripts.Client). Every file stays `--!strict` Luau. Split big client code
into focused ModuleScripts (e.g. `src/client/World/*.luau`, `src/client/Screens/*.luau`) instead of one
giant file. All art is built from Frames/UIGradient/UICorner/ImageLabel-free pixel blocks (no external
asset IDs unless they are Roblox built-in fonts/sounds already used).

## Hard rules
- Game name is **Noillirk** everywhere: Config.GameName, project name in `default.project.json`
  (build output `build/Noillirk.rbxlx`), remotes folder `NoillirkRemotes`, DataStore
  `Noillirk_PlayerData_v1`, key prefix `Noillirk_`, comments, docs. When done, a case-insensitive
  search of `src tests docs default.project.json` for the two retired names must return 0 hits.
- **Original look and wording.** This is an original game in the "guess what the crowd says" genre.
  Do NOT copy any other game's names, art, copy, or palette. Use the band names, palette, and copy
  given below. The answer box placeholder is `Your best guess...`. Prompt subtitle:
  `Popular picks lift you higher.` (Crowd) / `Rare picks lift you higher.` (Rare).
- Never trust the client: server validates every remote (types, lengths, rate limit already exists).
- Touch targets >= 44x44 px. Single-line numbers: `TextWrapped = false`, `TextScaled = true` +
  `UITextSizeConstraint`. Below 640 px viewport width, stack layouts vertically.
- Top safe area: ScreenGui `IgnoreGuiInset = true`; offset every top HUD element by
  `math.max(GuiService:GetGuiInset().Y, 60)` px (and left HUD by the inset X when it is the top-left
  core-icon area) so Roblox's Menu/Chat/Mic icons never overlap our UI. Recompute on viewport resize.
- Each RenderStepped/Heartbeat connection is stored and disconnected when its screen/world is torn down.

## Palette (extend `src/shared/Theme.luau`, rename header comment to Noillirk "Ember Dusk")
Panel `#1A1D26`, PanelDeep `#13151C`, PanelEdge `#C9C2AE`, Gold `#F2B134` (keep), GoldEdge `#B7791F`,
Mint `#62D6A8`, Ink-on-dark `#F3EEDF`, MutedOnDark `#9A9484`, Danger `#E0574F`. Keep existing card themes.
Title font stays `Enum.Font.Arcade`.

## Milestone 1: rebrand, safe area, home screen (no auto-join)
- Rebrand as above.
- Server: remove the always-running vote loop. Players join to the Home screen; no round runs until
  a player opts in. Server state machine per **room**: `Party` room (one shared room per server;
  players press Play Party / Join Match; it starts a short 10 s gather countdown only once >=1 player
  has opted in; late joiners join the next round) and `Solo` rooms (one per player, start instantly
  with the player's chosen settings). Players can leave any room back to Home.
- Client Home screen at 0 m over the living world (Milestone 2): big pixel **NOILLIRK** logo (Arcade font,
  gold with dark 3 px drop shadow) with mode pill (`Crowd` / `Rare`) under it; mascot hanging from 3
  balloons (blue, yellow, pink) bobbing centre-stage; bottom dark hub card:
  - left: featured "Today's Climb" card (topic tag + `LIVE SERVER` tag), 3 stat boxes (Players
    Online, Best Altitude, Daily Streak), buttons Leaderboard / How to play / Scoring (each opens a small
    modal).
  - right: Crowd vs Rare selector cards (`Most popular answer wins` / `Rarest listed answer wins`),
    Mint `Play Party / Join Match`, gold `Play Solo`, an `UNLIMITED` row with `Play ->` that opens the
    Solo setup modal, topic pills row (`Classic`, `Minecraft`, `Football`, `NFL`, `All Topics`),
    and buttons `Mascot & Skins`, `Shop` (reuse `Shop.luau`).
- Mascot & Skins modal: daily streak track (days 1–7 with star milestones) and selectable balloon
  skin cards from `Config.Skins` (gold border on equipped, price/lock on locked) + mascot choices
  (add `Config.Mascots`: `Pip` free, `Moss` 200, `Nimbus` 400, `Ember` 700; VIP pack ones flagged).
- Solo / Unlimited setup modal: Scoring (Crowd/Rare), Length (`10`, `20`, `∞`), Format
  (`Sky Climb - 3 Balloons` / `Unlimited - No Balloon Loss`), Topic pills (All Topics + every
  category), wide gold `Play`.

## Milestone 2: one continuous meter-driven world (0 m -> 7,500 m+)
- `src/client/World/` : one `WorldTrack` Frame, much taller than the screen, holding every band
  stacked bottom-to-top as ONE connected canvas (bands blend into each other with gradient overlap,
  no hard seams). Its Y position is a pure, continuous, monotonic function `altitudeToPixels(m)`:
  piecewise-linear px-per-meter per band (more px/m low down, fewer high up) so the canvas stays a
  sane size; document the table in code. Camera shows the slice centred on the mascot.
- `World.setAltitude(target)` tweens a `currentAltitude` NumberValue from current to target over
  `clamp(1.4 + |delta|/600, 1.4, 2.2)` s, Quad Out; every frame the track Y = f(currentAltitude).
  So +75 m moves exactly 75 m of world, +300 m exactly 300 m; drops scroll the other way. No cuts,
  no screen swaps, no teleports (except resetting to 0 on a fresh run, which also tweens).
- Bands (our names, shown in a small top-centre banner that updates as altitude crosses them):
  - 0 m `Fernhollow`: mossy floor, flower/mushroom path, small pond with lily pad, bushes, trunk bases.
  - 1-45 m `Timber Hall`: tall trunks with branches and slanted light shafts.
  - 45-95 m `Leafcrown`: layered green canopy opening into blue sky.
  - 95-350 m `Quilted Vale`: patchwork fields, winding river, cottages, rail line with a train,
    wind turbines, foothills, distant hot-air balloons.
  - 350-1,500 m `Cloudharbor`: bright sky, multi-depth cloud banks.
  - 1,500-4,000 m `Frostspire`: snow-capped jagged peaks above the cloud sea; snowfall.
  - 4,000-7,500 m `Stormreach`: rolling dark slate storm clouds over peaks; diagonal rain + occasional
    lightning flash.
  - 7,500 m+ `Starwake`: deep twilight with twinkling stars.
- One `WorldAnimator` RenderStepped loop (dt-based): 2-frame flapping birds (forest/vale/low clouds),
  multi-speed parallax clouds, breeze sway on bushes/branches, pulsing light shafts + floating motes,
  pond/river shimmer, train moving and wrapping along the track, rotating turbine blades, bobbing
  hot-air balloons, snow fading in across 1,500-4,000 m, diagonal rain across 4,000-7,500 m (both from
  pooled particles, screen-space, alpha by altitude with smooth ramps), upward speed-lines while
  climbing. Pool everything; no per-frame Instance.new.
- Mascot (`src/client/Mascot.luau`): 3 balloons on strings above a small pixel creature; idle float
  and sway; climb = stretch + sparkle burst; pop = burst particles + 0.25 s screen shake + wobble;
  balloon count from server state (4 with ExtraBalloon pass).

## Milestone 3: in-round HUD, ruler, reveal, results
- Top-left card: altitude (`6,500m`, comma format), points (`1,150 pts`), `Best 1,300m`.
  Top-centre: segmented progress bar + `Q 9/10` (or `Q 12` in ∞). Top-right: sound/music toggle,
  report-prompt flag, Home buttons. All respect the safe area.
- Right-side vertical altitude ruler: ticks every 25 m around the current altitude (scales tick step
  up when zoomed out), current altitude highlighted as a pill, scrolls in lockstep with the world
  (same `currentAltitude` value), and shows every player in the same room as a small coloured marker
  that tweens as they rise/fall. Rework or replace `AltitudeBar.luau`.
- Centre prompt card: topic tag, prompt text, subtitle (see Hard rules).
- Bottom bar: `Pass`, circular countdown timer (number + ring), gold-edged auto-focused TextBox with
  placeholder `Your best guess...`, gold `->` submit. Enter submits.
- Reveal card: title by outcome (`Top Answer!`, `On the Board`, `Rare Find!`, `Not Listed`), rank bar,
  `+75` and `Now at 11m`, ranked answer list with the player's pick marked with a gold diamond,
  `4 of 10 players said ...` with small player chips, gold `Next` (solo) / auto-advance (party).
- Results modal (two columns): final altitude, points, colour-coded bar (on the board, top answer,
  passed, timed out), buttons `Play again`, `Party`, `New topic`, and My stats (Days played, Streak,
  Best altitude, Total wins).
- Balloon pop VFX/SFX reuse `Sounds.luau`.

## Milestone 4: rooms, prompts, matcher, persistence, monetization
- RoundService refactor to support many concurrent rooms (Party + per-player Solo), each with its own
  settings {scoring, length 10|20|inf, format SkyClimb|Unlimited, topic}. Clean up rooms on leave.
- Prompts: keep existing 185; add new category modules `NFL`, `Football`, `Music`, `FoodDrink`,
  `FilmTV`, `ScienceNature`, `Geography` with >= 12 prompts each and 10-15 ranked answers + aliases each
  (total >= 270). Keep `Sports` as general sports. Update `Prompts/init.luau` and `tests/Prompts.spec.luau`.
- FuzzyMatcher: keep and extend aliases as needed; tests must pass.
- DataService: persist Coins, BestAltitude, TotalWins, DaysPlayed, Streak, LastPlayDay, OwnedSkins,
  OwnedMascots, OwnedThemes, Equipped*. All DataStore calls in pcall; Studio offline fallback defaults.
  Migrate missing fields with defaults.
- MonetizationService: ONE `MarketplaceService.ProcessReceipt` handler with receipt-ID de-dup for
  products `ReInflateRevive`, `HintPeek` (top-5 peek), `SkipPrompt`; gamepasses `ExtraBalloon`,
  `DoubleCoins`, `VIPMascotPack` (unlocks VIP mascots). IDs stay 0 with the existing Studio free-test path.

## Gates (run them yourself, fix until clean)
```
stylua src tests
selene src
rojo build -o build/Noillirk.rbxlx
lune run tests/FuzzyMatcher.spec
lune run tests/Scoring.spec
lune run tests/Prompts.spec
```
(If `lune` or `luau-lsp` is missing, say so in STATUS.md instead of failing.) Delete the previously branded place file from `build/`. Then rewrite `docs/STATUS.md` (what exists, gates result, known limits,
defaults you chose). Do not touch anything outside `app/`.
