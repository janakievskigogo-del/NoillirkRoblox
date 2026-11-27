# Noillirk status

The four milestones are implemented in the Rojo project. The current place file is `build/Noillirk.rbxlx`.

## What shipped

1. **Home and rooms.** Players arrive in Home above the live Fernhollow scene. Home includes the daily feature, server leaderboard, how-to and scoring modals, Crowd and Rare cards, topic pills, Solo setup, the streak track, cosmetics, and Shop. Party gathers for 10 seconds after the first opt-in. Independent Solo rooms start immediately, and late Party members enter at the next prompt.
2. **One continuous world.** Fernhollow, Timber Hall, Leafcrown, Quilted Vale, Cloudharbor, Frostspire, Stormreach, and Starwake share one meter-driven track. A single frame loop drives the mascot, pixel scenery, pooled weather, and climbing effects. The altitude tween also drives the HUD readout and local ruler.
3. **Round and results UI.** The HUD has safe-area offsets, progress, a ring timer, keyboard and touch input, room markers, a prompt flag, and sound controls. Reveals show the ranked board, matched player chips, lift and points. Results show an outcome breakdown, replay controls and personal stats.
4. **Prompts and progression.** The original 185 prompts are intact. Seven new categories bring the total to 270. Answer boards are stored server-side and revealed after submissions close. Profiles migrate missing fields and save progression, cosmetics and tokens. One purchase handler records each receipt atomically. Products and passes support Studio-free testing.

## Defaults

- Party uses 10 Sky Climb questions. The first player chooses the scoring mode and topic. Solo defaults to Crowd, 10 questions, Sky Climb, and All Topics. The Unlimited shortcut starts with the endless length and no balloon loss. Endless Solo can finish from a reveal.
- Rank determines lift. The scoring band and round multiplier determine points. Unlisted guesses, passes and timeouts cost one balloon in Sky Climb. Skip Prompt preserves the balloon. A final pop sends the player back to Fernhollow with a fresh set unless a Re-Inflate token protects the last balloon.
- Featured topics and streaks roll over at midnight UTC. Days played counts distinct UTC days with a finished run. The leaderboard uses best altitudes from the current server. Players tied for the highest positive Party score all earn a win.

## Verification

| Check | Result |
| --- | --- |
| `stylua src tests` and `stylua --check src tests` | Passed |
| `selene src` | Exit 0, zero lint errors, warnings, or parse errors. Selene used its cached Roblox standard library after the API dump refresh failed. |
| `rojo build -o build/Noillirk.rbxlx` | Passed. The built file also deserialized with the expected script and server-only prompt hierarchy. |
| `lune run tests/FuzzyMatcher.spec` | Passed, including accented input |
| `lune run tests/Scoring.spec` | Passed |
| `lune run tests/Prompts.spec` | Passed, 270 prompts and zero problems |
| `luau-lsp analyze` with Roblox types and Rojo sourcemap | Passed with zero type diagnostics |
| Retired-brand scan in source, tests, docs and project file | Zero matches. The previous place build was removed. |

Headless smoke tests ran the server and client scripts with simulated Roblox services. They covered desktop and narrow layouts, independent Solo and Party rooms, late joins, stale prompt rejection, reveal and results transitions, Studio-free boosts, altitude mapping through Starwake, legacy field migration, and retry and duplicate delivery of a purchase receipt.

The review fix pass added 30-minute profile session locks, retryable final saves, and prompt-scoped boost redemption. Receipts credit inventory. Accepted guesses settle before profile release, and final reveal standings survive disconnects. StyLua, Selene, the Rojo build, all three Lune suites, and simulated server checks passed after the fixes.

## Known limits

- **Studio visual playtest pending.** Opening the rebuilt place from the shell returned Access Denied. The connected Studio session had a different cloud place open. The rebuilt place was verified headlessly.
- Product and pass IDs are `0`. Studio grants test items for free. Live purchases require valid IDs.
- Prompt flags are de-duplicated in memory and logged by the current server.

## Sub-goal 1 — UI polish

The dark round prompt follows the mascot, with a subtle tint for equipped themes. All buttons share hover and press feedback. The server-timed countdown drains in fractions, fades from gold to coral, and pulses during the last five seconds. The pixel toolbar adds sound and music preferences, prompt reporting, and a Home exit confirmation. The ruler shows the next landmark, meter labels, the current altitude, and dots in each climber’s equipped mascot color.

StyLua, Selene, the Rojo build, all three Lune suites, Luau type checking, and the retired-brand scan passed. A headless smoke test of the built place covered four viewport sizes, timer and landmark transitions, toolbar actions, ruler markers, and teardown.

Music saves its setting for the client session without playback because a bundled loop could not be verified. Studio visual testing is pending. Windows denied opening the local build, the connected Studio session had a different place open, and the computer-use CLI was unavailable.

## Sub-goal 2 — Mascots and visual shop

Seven animated pixel mascots share their in-game models with the Home wardrobe and Shop previews. Capybara is free, five mascots unlock with coins, and Tung-Tung Sahur unlocks through either the Shop gamepass or the wardrobe developer product. Both grant the same permanent inventory item. Legacy equipped mascots fall back to Capybara. The six balloon skins now have distinct patterns, and hidden shop tabs pause their previews.

StyLua, Selene, the Rojo build, all three Lune suites, strict type checking, and the retired-brand scan passed. A headless test of the built place exercised every mascot in all four states, every balloon pattern, migration, pass grants, and duplicate receipts. Live Studio visual verification is pending because Windows denied opening the build and the connected Studio session had a different place open. Both purchase IDs remain 0 for Studio free testing.

## Sub-goal 3 — Richer 0–8,000 m world

The forests gained striped bark, hanging moss, layered foliage, spotted mushrooms, falling leaves and flocks of 3–7 birds. Quilted Vale has larger fields, smoking chimneys, working farmers and four-blade windmills beside the turbines. Cloud banks move at different depths, Frostspire's jagged snowcaps rise above the foreground cloud sea, and snow gusts sideways. Stormreach lightning illuminates the cloud edges during rain.

StyLua, Selene, the Rojo build, all three Lune suites, the world module type check and the retired-brand scan passed. A headless check animated the built scenery and weather for 901 samples with zero new instances during updates. Live visual and frame-time verification is pending because Windows denied opening the local build and the connected Studio session had a different place open.

## Sub-goal 4 — Space and climb feel

Starwake now leads into Stratoveil, Lunar Reach and Deep Field. Players pass an aurora above Earth's rim, satellites, a cratered Moon, asteroids, nebulae and planets before a banner and spark burst mark Cosmic Summit at 20,000 m. The server applies resistance at the starting altitude, rounds lift to whole meters and caps the award at the remaining distance. Climb easing and speed lines follow the gain, and drops ease in and out.

All required gates passed, including the new scoring tests and zero retired-brand matches. Strict type checking also passed. A headless check of the built place sampled 501 altitudes and verified the summit burst, six tween cases and teardown. Live visual verification remains pending because Windows denied opening the local build and the connected Studio session had another place open.
Tung-Tung Sahur purchases now verify pass ownership before a product prompt, block overlapping prompts, and show pending status in both menus. Altitude ruler ticks stop at 20,000 m.


## Phase 1

- The Noillirk lobby has a live mascot and forest scene, a Glitch Drop countdown, the live climbing count, a responsive rail, and entry points for Party, Solo, Shop, and wardrobe. Planned features open a shared next-update modal. Party joins use the selected scoring mode and topic with seven prompts. Solo defaults to Crowd, 10 prompts, and All Topics, and retains the latest accepted setup for the session.
- Solo setup offers 7, 10, 15, 20, and Endless. The settings screen applies sound effects, Reduce Motion, and trade request preferences immediately and sends them through the profile-backed settings remote. How to Play includes the shared six-tier ladder.
- The climb HUD uses the Roblox GUI inset and the server clock. An unrecognized answer shows inline feedback and refocuses the input while the prompt remains active. Pause keeps the server clock running. Leaving disconnects the climb listeners and releases controller and keyboard bindings.
- Solo and Party results show altitude, score, tier counts, Sky Coins, and a same-settings rematch. Party results also show the standings.

| Check | Result |
| --- | --- |
| `stylua src tests` and formatting check | Passed |
| `selene src` | Zero errors, warnings, or parse errors using the cached Roblox standard library |
| Scoring, FuzzyMatcher, and Prompts Lune suites | Passed, including 20 matcher cases and 270 prompts |
| Retired-brand scan across source, tests, docs, and project file | Zero matches |
| Strict Luau analysis with Roblox definitions | Zero diagnostics |
| Source and project mapping check | Compiled all 66 Luau files and verified the client and server-only prompt mappings |
| Simulated round UI | Passed focus, debounce, bounce, shake, Reduce Motion, keyboard lift, timer, lock, and teardown checks |
| Rojo place build | Skipped under the repository's Studio MCP-only rule. Live Studio playtesting remains pending. |

### Phase 1 review fixes and live Studio playtest (2026-11-27)

One read-only review found 7 issues; all were fixed: Leave has its own rate bucket and the client retries until Home arrives; unconfirmed settings resend until the profile echoes them; a late bounce clears only the guess that bounced; Party matching respects scoring and topic; the prompt card shows CROWD/RARE; the Extra Balloon text and reveal explain the Endless reserve; the pause overlay has PASS PROMPT and REPORT PROMPT.

Synced into Studio via the Roblox_Studio MCP only (line patches, then a checksum match on all 63 scripts). Live playtest passed: lobby, Settings (Reduce Motion saved to the server profile), How to Play, Solo Climb (ENDLESS rule text), round HUD, inline red bounce line with input kept open, valid answer locked as Supernova +100 pts / +1,000 m, Endless timeout popping a balloon, PAUSED overlay, LEAVE CLIMB teardown, and Post-Match Summary. The final playtest Output was empty. A core `rbxassetid://203785492` content warning appeared in earlier sessions; it is not in the place or the source.

## Phase 1B — inventory cleanup, 463 kid-friendly prompts, natural-phrase matcher (2026-11-27)

Done by Claude directly (Codex was over its usage limit). The lobby top-right bar is now SHOP, the Sky Coins pill and three 44 px icons (mute, settings, How to Play); the left-rail INVENTORY card is the only way into mascots and skins.

`FuzzyMatcher` keeps its typo pass and adds a token pass: shorthands (PS/PS5 to PlayStation, PC, MC, GTA, YT, TT, CR7, McD/Maccas, KFC, Bball, phone/cell, TV, FN, IG), a single negation concept (didn't, never, forgot, no), filler-word removal and light stemming. "because he didn't charge it", "forgot his charger" and "never plugged it in" match "Forgot to charge"; "playing soccer" matches "Soccer"; gibberish and filler-only input never match.

The bank has 463 prompts in 16 categories (Classic, Roblox, Gaming, Minecraft, Gen-Z / TikTok, Animals, Food & Drink, School & Life, Movies & Cartoons, Football, NFL, Music, Sports, Superheroes, Science & Nature, Geography), each with 25+ prompts and 10-15 ranked answers. Obscure adult prompts (film-crew jobs, referee kit, cooking herbs, African capitals and similar) were dropped or reworded, and off-topic prompts moved to Classic.

Gates: stylua, selene (0/0), `FuzzyMatcher.spec` (63 cases), `Scoring.spec`, `Prompts.spec` (every answer and alias matches its own rank, kid sentences on the real 1% prompt, gibberish rejected across all 463 boards) and the brand scan all pass. No rojo commands were run. Synced to Studio via MCP (67 scripts checksum-matched; old RobloxGaming and FilmTV modules removed). Live playtest: three-icon bar, rail Inventory, gibberish bounce with the red line, "i like playing dodgeball" locked as Dodgeball and "we went to the museum" locked as Visit a museum. Output showed only the external `rbxassetid://203785492` content warning.
