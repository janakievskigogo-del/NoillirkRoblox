# Codex goal 3: Noillirk Phase 1 — lobby shell, solo climb, 6-tier ladder, bounce-back, pause, summary

Work only inside `app/`. Read `docs/STATUS.md` and `docs/CODEX_GOAL.md` first; their rules still apply:
Noillirk branding only, `--!strict` Luau, safe area via
`GuiService:GetGuiInset()` with `IgnoreGuiInset = true`, 44x44 px minimum touch targets, single-line numbers
(`TextWrapped = false` + `UITextSizeConstraint`), pooled instances, every round connection disconnected on
leave/teardown, server validates and rate-limits every remote, answers stay in `ServerStorage`.

**Keep intact:** the continuous 0–20,000 m world (`src/client/World/*`), weather, the 7 mascots
(`src/client/Mascots/*`), the 270-prompt bank, `FuzzyMatcher`, the single `ProcessReceipt` handler, Shop and
DataService profile/session locks. Integrate; do not rewrite them.

**Originality:** the reference screenshots are an information-architecture guide only (which panels exist and
where). Do not copy another game's art, logo, copy or palette. Theme is Noillirk sky ascent: balloons, sky,
space. Palette tokens to add to `Theme.luau`: `Slate = #14181E`, `SlateRaised = #1D222B`, `Gold = #F4C542`,
`Orange = #E87722`. Logo is drawn from Frames/Arcade font, "NOILLIRK", in our own style.

## Model routing (you are the router)
- Hard (`gpt-6.2-astra`, high): milestone B (server state machine, bounce-back, timers, settings persistence).
- Standard (`gpt-6.2-sol`, medium): milestones C–F (ScreenGui work).
- Light (`gpt-6.2-sol`, low): milestone G (gates, formatting, STATUS).
Do every milestone completely, in order, without stopping early.

## A. Shared data
- `Scoring.luau`: replace band logic with one 6-tier ladder used by Party and Solo:
  `Breeze 10 pts/100 m`, `Cloud 15/150`, `Stratosphere 30/300`, `Aurora 60/600`, `Lunar 85/850`,
  `Supernova 100/1000`. `Scoring.tier(mode, share, rank, count)` maps a matched answer to a tier:
  Rare mode by answer share (%): >=25 Breeze, >=12 Cloud, >=6 Stratosphere, >=3 Aurora, >=1.5 Lunar, else
  Supernova (last-ranked answer is always Supernova). Crowd mode by rank: 1 Supernova, 2 Lunar, 3 Aurora,
  4–5 Stratosphere, 6–8 Cloud, else Breeze. Altitude gain = tier meters, capped at `Config.MaxAltitude`.
  Remove the round multiplier and lift resistance. Keep `titleFromCounts` working with tier names.
  Update `tests/Scoring.spec.luau`.
- `RunSettings.luau`: lengths `7, 10, 15, 20, 0` (0 = Endless). Format: fixed lengths never lose balloons;
  Endless starts with 3 balloons. Drop the separate `Unlimited` format.
- `Config.luau`: `LimitedDropEndsUtc` (a fixed unix time ~2 weeks out), `SubmitDebounce = 0.4`.
- `Remotes.luau`: add `Settings` (client->server) and `Bounce` (server->client) events.

## B. Server (hard)
- `RoundService`: a Solo/Party submit that does not fuzzy-match the prompt's board fires
  `Bounce(promptId, "Not recognized — bounce back and try another answer!")` and leaves the player in the
  round with no penalty; they may keep guessing until a match or timeout. Matched answer locks in the tier.
  Per-player submit debounce (`SubmitDebounce`) on top of the existing rate bucket; empty/oversize text is
  ignored. Timeout: fixed length scores 0; Endless pops one balloon; run ends at 0 balloons. Party stays
  7 prompts free-for-all, highest score wins, ties share.
- Players land on Home on join; no auto-join countdown.
- `Leave` mid-round ends the run cleanly (no orphaned room, timers, or threads) and returns `Home`.
- Results payload: final altitude, score, coins earned, best altitude, tier counts.
- `DataService`: profile field `settings = { sfx = true, reduceMotion = false, tradeRequests = false }`,
  migrated for old profiles, validated booleans from the `Settings` remote, saved with the profile; works with
  the existing offline/Studio fallback. Sent with `Profile`.

## C. Lobby shell (`Screens/Home.luau`, `Screens/Toolbar.luau`)
- Top-right: gold `SHOP` button, Sky Coins pill, then four 44 px square slate icon buttons drawn from Frames:
  audio mute, settings gear, mascot/wardrobe (opens existing wardrobe), `?` (How to Play).
- Left rail (stacked cards): `LIMITED` card with `NEW!` badge, `GLITCH DROP` subtitle and live `XD XH XM`
  countdown to `LimitedDropEndsUtc`; `TRADE / SWAP SKINS`; `INVENTORY / YOUR SKINS` (opens existing
  inventory); `LEADERBOARD / TOP CLIMBERS`. Trade, Leaderboard, Limited, Ranked, Create/Join Party, Code open
  one shared "Coming in the next update" modal with a short description each. No dead clicks.
- Centre: NOILLIRK title in the upper sky over the live forest horizon with the floating 3-balloon mascot;
  side-by-side `PLAY ONLINE` (existing Party join, live "N climbing" count) and `RANKED 1V1` cards; full-width
  `▲ BEGIN ASCENT ▲`; bottom strip `BEST <m>m · WINS <n>`, `CREATE PARTY`, `JOIN PARTY`, `CODE`, `SHOP`.
- Narrow screens (<700 px wide): rail collapses to a row of icon buttons; cards stack.

## D. Modals (one shared modal builder in `Screen.luau` / `Ui.luau`)
- `SOLO CLIMB` (rewrite `Screens/Setup.luau`): 5-segment length selector `7 10 15 20 ENDLESS`, `CROWD`/`RARE`
  toggle, topic pills if they already exist, dynamic rule text ("7 prompts, no balloons lost. Running out of
  time scores 0." / "Endless climb with 3 balloons. Running out of time pops a balloon!"), `YOUR BEST: N m`,
  `CANCEL`, gold `START CLIMB`.
- `SETTINGS`: 3 toggle rows (`SOUND EFFECTS` / Clicks, countdown, reveals; `REDUCE MOTION` / No animations or
  drifting particles; `TRADE REQUESTS` / Let other players send you trades) + gold `DONE`. Apply at once:
  SFX mutes `Sounds.luau`; Reduce Motion stops weather/particles and tweens snap. Fire `Settings`.
- `HOW TO PLAY` (rewrite `Screens/Info.luau`): scrolling, 4 numbered rules (Answer the prompt; Wrong? Try
  again — it bounces back and you keep guessing; Rarer = higher, 10 m per point; Two ways to play: Solo 7/10/
  15/20 or Endless with 3 balloons, Party 7 prompts free-for-all) + `ALTITUDE TIERS` table with a small pixel
  icon per tier + gold `GOT IT`.

## E. In-round HUD (`Screens/Hud.luau`, `Round.luau`, `Timer.luau`)
- Top-left (below topbar inset): `≡` pause button + `ALTITUDE` readout (smoothly counts with the world).
- Top-centre: current tier badge of the last answer + `ROUND X / Y`, or 3 balloon life icons in Endless.
- Top-right: `SCORE` + mute toggle.
- Centre: prompt card `PROMPT X OF Y` + question next to the mascot. World scrolls by exact meters gained.
- Bottom dock: circular countdown, wide TextBox (`Type one answer...`, `ClearTextOnFocus = false`,
  TextSize >= 16, auto-focused at round start and after a bounce), gold `ASCEND`. Red bounce line directly
  above the input on `Bounce`, input shakes (skip shake with Reduce Motion), focus stays. Dock sits above
  the bottom safe area and lifts with `UserInputService` virtual keyboard on touch.
- `PAUSED` overlay from `≡`: "The timer keeps running!", `RESUME`, `HOW TO PLAY`, `SETTINGS`, red
  `LEAVE CLIMB` (fires `Leave`, tears down round UI and connections, back to Home).

## F. Post-match summary (`Screens/Results.luau`)
- Final altitude, score, tier counts, `+N SKY COINS` card, `QUICK REMATCH: PLAY AGAIN` bar (same settings),
  `BACK TO LOBBY`. Party shows standings. No ad banner.

## G. Gates (light) — run, fix until clean
`stylua src tests`, `selene src`, `rojo build -o build/Noillirk.rbxlx`, `lune run tests/Scoring.spec`,
`lune run tests/FuzzyMatcher.spec`, `lune run tests/Prompts.spec`, and a retired-brand grep over `src tests
docs default.project.json` returning zero. Never run `rojo serve`. Append a "Phase 1" section to
`docs/STATUS.md` with results.
