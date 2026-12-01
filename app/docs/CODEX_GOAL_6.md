# CODEX GOAL 6 — Floating sky End Summary + Endless economy & 25,000 m summit

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house helpers
(`Screen.*`, `Theme`, `Ui`). Smallest complete diff. Part A and Part B run in PARALLEL: A edits only `src/server`,
`src/shared`, `tests`; B edits only `src/client`. Do not edit the other side's files.

## Shared contract (results payload = `state.view` in `RoundService.results`)
Existing fields stay. Add:
| field | type | meaning |
|---|---|---|
| `mode` | `"CLASSIC" \| "DAILY" \| "ENDLESS" \| "PARTY"` | run mode label |
| `prompts` | number | prompts played this run |
| `maxScore` | number? | Classic/Daily/Party: prompts × 100 (Sky High points); nil in Endless |
| `newBest` | boolean | final altitude beat the profile's best altitude from BEFORE this run |
| `percentile` | number | 0–99 integer, "higher than XX% of climbers" |
| `percentileZ` | number | the matching z-score (clamped -3..3) for plotting on a standard normal curve |
| `rounds` | `{ { n: number, prompt: string, tier: string?, answer: string?, points: number } }` | per round, in order; `tier` = Scoring tier name or nil for miss/pass; `answer` = canonical board text of the matched answer, nil if none |
| `milestones` | `{ number }` | milestone metres granted this run (e.g. `{5000, 12000}`) |
| `summit` | boolean | 25,000 m summit cleared this run |
| `spoilerSafe` | boolean | true when answers may be shown in SHARE text (false for an active Daily before 00:00 UTC) |

Milestone toasts use the existing `Remotes.Notice:FireClient(player, text)`.

## Part A (HARD — server/shared)
1. `Config`: add `EndlessFeathersPerMetre = 0.25`, `EndlessMilestones = { {metres=5000, feathers=500}, {metres=12000,
   feathers=1200}, {metres=25000, feathers=3000, summit=true} }`, `Badges = { EndlessSummit25k = 0 }`, and
   `Percentile = { CLASSIC = {mean=, sd=}, DAILY = ..., ENDLESS = ..., PARTY = ... }` in metres (sensible tunables;
   comment: `-- shortcut: modelled curve, not live player data; upgrade to a DataStore histogram once traffic exists`).
   Add mascot `{ id = "AstralSovereign", name = "Astral Sovereign", rarity = "TRUE NOILLIRK", price = 0, forSale = false,
   vip = false, motif = "stars", color/trail/blurb original }` (follow the RedBalloon entry pattern).
2. Feathers: Classic/Daily/Party stay 1 Feather per metre. Endless (`room.settings.length == 0`) grants
   `math.floor(lift * Config.EndlessFeathersPerMetre)` instead of `lift`. Tier perk Feather share still applies at run end
   (existing code). Keep the DoubleCoins handling correct.
3. Milestones: once per run per threshold, only in Endless, when `state.altitude` crosses `metres` (check after each
   settled round). Grant via `DataService.addFeathers`, add to `state.feathers`, record in `state.milestones`, fire a
   Notice toast (`"5,000 m milestone: +500 Feathers"`, summit: `"KARMAN SUMMIT cleared: +3,000 Feathers"`). Players keep
   climbing past 25,000 m.
4. Summit (25,000 m): permanently add `AstralSovereign` to `data.ownedMascots` (DataService helper; ensure the save
   migration at DataService ~line 104 KEEPS it — today it may filter non-purchasable ids; RedBalloon/TungTungSahur show
   how), send profile, and award the badge: skip when the ID is 0 or `RunService:IsStudio()`; otherwise
   `pcall(BadgeService.AwardBadge, BadgeService, player.UserId, id)` and `warn` nothing on failure except one concise
   `warn` with the error text. Never yield the round loop on it (`task.spawn`).
5. Percentile: normal CDF (Abramowitz–Stegun erf approximation is fine) of `(altitude - mean)/sd`, clamp to 0..99,
   z clamped -3..3. Put the math in a small shared module `src/shared/Percentile.luau` with a Lune test in `tests/`.
6. Track `rounds` in State: on settle push `{ n, prompt = prompt.text (or the field the prompt uses), tier, answer,
   points }`. For resumed Daily runs earlier rounds may be missing — that's fine.
7. `newBest`: capture `profile.bestAltitude` before `DataService.finishRun` updates it.
8. `spoilerSafe`: false when `room.daily` and that daily is still today's (UTC); true otherwise.
9. Run stylua + all `tests/*.spec.luau` with lune.

## Part B (STANDARD — client)
1. Rewrite `src/client/Screens/Results.luau`: DELETE the dark `Screen.modal` "CLIMB COMPLETE" box and the
   "ALTITUDE TIERS" table. Draw directly over the live sky scene (it is already behind the screen) with a subtle
   readability scrim (dark gradient, ~0.35–0.55 transparency), no opaque card:
   - Top strip: one square per round coloured `Scoring.colorHex(round.tier)` (miss colour for nil); True Noillirk square
     gets an animated gold→magenta→cyan `UIGradient` (`#FACC15`,`#EC4899`,`#38BDF8`).
   - Header: `CLASSIC • 500 OF 700 POINTS` (use `maxScore`) or `ENDLESS CLIMB • 14 PROMPTS`; gold `NEW BEST` tag when
     `newBest`.
   - Giant cyan-white altitude `Screen.format(altitude) .. "m"`: `TextScaled = true`, `TextWrapped = false`,
     `UITextSizeConstraint` (MaxTextSize ~96) so `25,410m` never wraps or clips on a 375 px wide screen.
   - Zone reached: `string.upper(Bands.list[Bands.index(altitude)].name)` (client `World/Bands`); `KARMAN SUMMIT` when
     `summit`.
   - `+N feathers` with a small feather icon (reuse whatever icon the HUD feather pill uses).
   - Bell curve: standard normal drawn as thin Frame columns or line segments, glowing cyan `#5CE1E6` line with a
     translucent gradient fill beneath; coral-pink `#FF4D8D` vertical marker at `percentileZ`, glowing dot, `YOU` label;
     subtitle `HIGHER THAN {percentile}% OF CLIMBERS`.
   - Toggle `▾ HIDE ANSWERS` / `▸ SHOW ANSWERS` (default shown) over a compact ScrollingFrame: `#n`, prompt text,
     tier colour chip + tier name, canonical answer (or `—`), `+points`.
   - Bottom row: `CLIMB AGAIN` (coral-pink `#FF4D8D`, calls `again`, hidden when `again` is nil — Daily done),
     `SHARE`, `MENU` (calls `home`). All buttons >= 44x44 px.
   - SHARE: opens a small overlay with a read-only, selectable TextBox (`TextEditable = false`,
     `ClearTextOnFocus = false`) holding e.g. `Noillirk • ENDLESS • 14,210m • Higher than 82% of climbers` plus the
     emoji-free tier squares as letters; include answers only when `spoilerSafe`.
   - Party: keep a compact standings list (reuse existing standings code) under the header.
   - Layout: respect `GuiService:GetGuiInset()` top inset; works at 375x667 and desktop (scale + UISizeConstraint).
   - Every RenderStepped/Heartbeat connection disconnects when the root is destroyed.
2. New mascot art `src/client/Mascots/AstralSovereign.luau`: ORIGINAL design (a small crowned star-sovereign spirit with
   a flowing constellation cloak and orbiting star motes), same API/pattern as `RedBalloon.luau`/`VoidCore.luau`, and
   register it wherever `Mascots/init.luau` maps ids. Header comment: `-- Astral Sovereign (TRUE NOILLIRK): ...`.
3. Run stylua on changed files. Do not touch server/shared.

## Done when
- No `CLIMB COMPLETE` / `ALTITUDE TIERS` in `Results.luau`; tests pass; stylua clean.
- End with a short summary of changed files.
