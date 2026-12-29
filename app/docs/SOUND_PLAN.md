# Noillirk sound plan

Status: BUILT with option C for the climb (wind, launch, streak and stop sounds), except that Noillirk Prime climbs in silence. Playtested in Studio 2026-12-28. 100 of the 133 sounds are uploaded to MASTERHRISPRO (2026-12-28) and their IDs are in `src/client/SoundList.luau`; all 100 load in Studio. The other 33 are pet sounds (`id = 0`): Roblox allowed 100 audio uploads per 30 days and resets on 2027-01-27, or sooner if the account is ID-verified. Until then those pets have no sound of their own, in Studio too. Their files are in `build/sound-upload/batch-3` (`node tools/sounds/upload.js prepare` makes them again); `upload.js ids <file>` writes the IDs. Players hear the new sounds once the game is published. The user confirmed the rights on 2026-12-28.

Volumes are the starting `Volume` for each sound (100% = as loud as the file) with the SFX slider at 100%. They come from measuring each file, so sounds of the same kind should come out about equally loud. Nobody has checked them by ear yet.

## Rules for every sound

1. **One big moment at a time.** The bigger sound wins: Moon Gate > personal best and rank up > answer tier > milestone bell > new zone.
2. **A button makes one sound.** A button that opens a window plays the window sound, not a click as well.
3. **The SFX slider controls all of it**, zone backgrounds and wind included. Music keeps its own slider.
4. **Late joins stay quiet.** Rejoining a round never replays its start, answer or result sounds.
5. **Loops always end:** the queue, wind and rank-bar loops stop when you leave, cancel or go home.
6. **Every sound goes with something visible**, so muted players miss nothing.
7. **Reduce Motion** has no moving climb, so it has no wind either.

## Menus and shop

| Moment | Sound | Volume | Where in the code |
|---|---|---|---|
| Any normal button | `ui_click` | 75% | `Screen.button` (the default) |
| Main gold and coral buttons: BEGIN ASCENT, FIND MATCH, NEXT, CLIMB AGAIN | `ui_primary_btn` | 39% | that button's `Cue` |
| Opening a window: Settings, Shop, Market, Rewards, Pause, Multiplayer, Ranked | `ui_modal_open` | 67% | the button that opens it |
| Closing with Close or a tap outside | `ui_modal_close` | 62% | `Screen.modal`, `armToggle` |
| BACK, HOME, MENU, CANCEL, Escape | `ui_back_close` | 84% | that button's `Cue`, `dismiss` |
| Switching tabs: Shop, Rewards, Multiplayer | `ui_tab_switch` | 67% | tab buttons |
| Switch turned on | `ui_toggle_on` | 37% | `Settings.luau` |
| Switch turned off | `ui_toggle_off` | 36% | `Settings.luau` |
| Picking a card in the shop | `ui_shop_select` | 55% | `Shop.luau`, replaces `chime` |
| Shop arrows moving the shelf | `ui_shop_scroll` | 70% | `Shop.luau` arrows |
| Locked item, or not enough Feathers | `ui_disabled` | 79% | `Locks.luau`, shop buy button |
| Bought with Feathers | `ui_buy` | 64% | when the server confirms, not on the press |
| Bought with Robux | `ui_robux_grant` | 65% | when the server confirms |
| Equipping a balloon colour, card or emote | `ui_equip` | 53% | when the server confirms |
| Message at the top of the screen | `ui_notice` | 47% | `duel.notice` |
| SHARE on the results | `ui_share` | 44% | `Results.luau` |

## Finding a match

| Moment | Sound | Volume | Where in the code |
|---|---|---|---|
| Searching for a ranked opponent (loop) | `queue_loop` | 22% | ranked window, while searching |
| Opponent found | `match_found` | 31% | `show`, ranked Gather, replaces `chime` |
| You-versus-rival cards, 0.9 s later | `vs_faceoff` | 65% | same place |
| Someone joins your party or room | `lobby_join` | 19% | waiting card count, `RoomPanel.set` |
| Someone leaves | `lobby_leave` | 19% | same |
| Party code works | `party_code_ok` | 28% | the room opens after JOIN |
| Party code fails | `party_code_bad` | 31% | the error message after JOIN, instead of `ui_notice` |

## Answering

| Moment | Sound | Volume | Where in the code |
|---|---|---|---|
| First question of a run | `game_start` | 45% | `show`, new climb |
| Every later question | `prompt_appear` | 30% | `show`, Round |
| Last 5 seconds, once a second | `timer_tick` | 51% | `Timer.luau`, both timers, replaces `tick` |
| Time ran out (instead of `tier_miss`) | `time_up` | 33% | reveal, outcome "timeout" |
| Sending an answer (ASCEND makes only this sound) | `answer_submit` | 28% | `Round.sendGuess` |
| Answer accepted and locked | `answer_locked` | 34% | `Round.lock`, replaces `submit` |
| Answer bounced back | `answer_bounce` | 23% | `Round.bounce` |
| Hint shown | `hint_twinkle` | 30% | `Round.hint` |
| Question skipped | `skip_pass` | 28% | reveal, outcome "passed" |
| Balloon pops | `balloon_pop` | 65% | `Mascot.setCount`, replaces `pop` |
| Only one balloon left, 0.5 s after the pop | `last_balloon_warn` | 42% | `setClimb` |
| Balloon comes back | `balloon_reinflate` | 29% | reveal: saved, restored or reserve |

## The result of an answer

The tier sound plays when the result board appears, at the end of the climb. Rarer answers are a little louder.

| Moment | Sound | Volume | Where in the code |
|---|---|---|---|
| Not listed | `tier_miss` | 38% | `view.reveal` |
| Grounded | `tier_grounded` | 51% | same |
| Treetop | `tier_treetop` | 56% | same |
| Kite | `tier_kite` | 48% | same |
| Cloud Nine | `tier_cloud_nine` | 58% | same |
| Jet Stream | `tier_jet_stream` | 61% | same |
| Sky High | `tier_sky_high` | 58% | same |
| True Noillirk | `tier_true_noillirk` | 68% | `trueNoillirkBurst` climax, replaces `sting` |
| Ranked: you win the round or take the lead, 0.6 s later | `best_answer_pill` | 44% | `DuelArena` |

## Rewards and results

| Moment | Sound | Volume | Where in the code |
|---|---|---|---|
| Passing a milestone that pays Feathers | `milestone_bell` | 32% | `AltitudeBar` gold flash |
| Reaching the Moon Gate | `moon_gate` | 55% | same, at 100,000 m |
| Results of a normal climb | `results_open` | 46% | `Results.create` |
| Results with NEW BEST | `personal_best` | 59% | same, instead of `results_open` |
| Ranked win | `ranked_win` | 38% | ranked results |
| Ranked loss | `ranked_loss` | 64% | same |
| Ranked draw | `ranked_draw` | 49% | same |
| Rank bar filling (0.6 s) | `rp_fill_loop` | 18% | `DuelWindow` progress bar |
| Rank bar draining (0.6 s) | `rp_drain_loop` | 18% | same |
| New rank, after the bar | `rank_up` | 61% | same, when promoted |
| Season rewards window | `season_rewards` | 70% | `duel.claim` |
| Collecting a play-time or group gift | `feathers_award` | 42% | Rewards "paid", replaces `chime` |
| Collecting the daily gift | `daily_streak` | 51% | Rewards "paid", key "day" |
| Feather total counting up, at most 8 blips | `points_count_blip` | 18% | the Rewards wallet |

## The climb: your decision

In an earlier task (`CODEX_GOAL_24.md`) you asked for **no climb sounds**, and the old whoosh was removed. Batch 4 has new climb sounds, so there is a choice to make:

- **A. Quiet wind (my pick).** Soft wind that rises and fades with the climb, plus the new-zone sound. No launch, streak or stop sounds. Noillirk Prime stays completely silent.
- **B. Silent climb.** As it is now: no wind and no new-zone sound.
- **C. Everything.** A, plus launch, streaks and stop.

| Moment | Sound | Volume | In | Where in the code |
|---|---|---|---|---|
| Wind, Grounded to Cloud Nine | `wind_lvl_1_2` | 32% | A, C | `World`, follows the climb's strength |
| Wind, Jet Stream and Sky High | `wind_lvl_3_4` | 27% | A, C | same |
| Wind, True Noillirk | `wind_lvl_5` | 23% | A, C | same |
| Entering a new zone (not if a bell plays) | `new_zone_banner` | 28% | A, C | `World`, when the place name changes |
| Launch ring under the pet | `launch_ring` | 38% | C | `World`, launch ring |
| Speed streaks | `speed_strike` | 58% | C | `SpeedStrikes.start` |
| Climb coming to rest | `settle_stop` | 46% | C | `World`, end of the climb |

In all three:

| Moment | Sound | Volume | Where in the code |
|---|---|---|---|
| Falling back to Fernhollow | `fall_shake` | 33% | reveal, "fell" |
| Airliner crossing, at most once per question | `spot_airliner` | 25% | `Planes.luau` |
| Shooting star, at most once per question | `spot_shooting_star` | 23% | `UpperSky.luau` |

## Zone backgrounds

Very quiet loops under the music, fading over 2 s when the zone changes. Only the current one is loaded, to save memory on phones.

| Zones | Sound | Volume |
|---|---|---|
| Lobby and Fernhollow | `biome_fernhollow` | 21% |
| Timber Hall, Leafcrown | `biome_timber_leafcrown` | 23% |
| Quilted Vale | `biome_quilted_vale` | 21% |
| Cloudharbor | `biome_cloudharbor` | 23% |
| Frostspire | `biome_frostspire` | 23% |
| Stormreach | `biome_stormreach` | 23% |
| Aurora Veil | `biome_aurora_veil` | 20% |
| Velvet Deep, Starwake | `biome_velvet_starwake` | 20% |
| Stratoveil, Lunar Reach, Deep Field | `biome_stratoveil_deep` | 20% |

## Pets

A pet's voice plays once when you **equip** it (instead of `ui_equip`) and once when you press **CLIMB** in the shop. It never plays during a round. Noillirk Prime's voice plays on equip only, so its climb stays silent.

| Pet sound | Volume |
|---|---|
| `mascot_airship` | 48% |
| `mascot_albatross` | 44% |
| `mascot_astral_sovereign` | 34% |
| `mascot_axolotl` | 19% |
| `mascot_bone_dragon` | 37% |
| `mascot_bumblebee` | 34% |
| `mascot_capybara` | 33% |
| `mascot_cloud_shiba` | 36% |
| `mascot_comet_gecko` | 32% |
| `mascot_dragonfly` | 67% |
| `mascot_flying_saucer` | 25% |
| `mascot_garden_snail` | 38% |
| `mascot_golden_eagle` | 53% |
| `mascot_hot_air_balloon` | 63% |
| `mascot_jelly_puff` | 26% |
| `mascot_krill` | 43% |
| `mascot_ladybug` | 53% |
| `mascot_macaw` | 33% |
| `mascot_monarch` | 80% |
| `mascot_moon_fisher` | 26% |
| `mascot_moss_turtle` | 75% |
| `mascot_nimbus_alpaca` | 40% |
| `mascot_noillirk_prime` | 34% |
| `mascot_owl` | 46% |
| `mascot_phoenix` | 44% |
| `mascot_pond_frog` | 34% |
| `mascot_prism_owl` | 27% |
| `mascot_red_balloon` | 19% |
| `mascot_sad_balloon` | 50% |
| `mascot_satellite` | 27% |
| `mascot_sky_dragon` | 32% |
| `mascot_sky_whale` | 25% |
| `mascot_solar_koi` | 31% |
| `mascot_squirrel` | 52% |
| `mascot_star_angler` | 22% |
| `mascot_stork` | 74% |
| `mascot_thundercloud` | 37% |
| `mascot_tung_bat_whoosh` | 41% |
| `mascot_tung_cappuccino` | 28% |
| `mascot_tung_croc` | 28% |
| `mascot_tung_impact` | 45% |
| `mascot_tung_shark` | 54% |
| `mascot_tung_tung_drum` | 48% |
| `mascot_void_core` | 31% |

Tung-Tung Sahur has six: the drum is its voice. In its big sky scene, the bat whoosh plays just before each hit and the impact on the hit. The shark, croc and cappuccino sounds play as each of them flies off.

## Emotes

Your own emotes play at the volume below, other players' at half of it. Muting emotes in the room panel mutes their sounds too.

Over 100% means the file is quiet in itself. Measured with `tools/sounds/loudness.luau` to come out about equally loud. The music steps back to 30% while an emote sounds. In the Shop, a click on an emote plays it once with its sound; its repeats are silent.

| Emote sound | Volume |
|---|---|
| `emote_gg` | 47% |
| `emote_haha` | 24% |
| `emote_nice` | 38% |
| `emote_oops` | 28% |
| `emote_popcorn` | 75% |
| `emote_slow_clap` | 65% |
| `emote_tiny_violin` | 120% |
| `emote_score_card` | 35% |
| `emote_tomato` | 50% |
| `emote_crybaby_bath` | 120% |
| `emote_big_brain` | 40% |
| `emote_the_stare` | 460% |
| `emote_clowned` | 150% |

## Moments with no sound of their own

These need new files, or can borrow one for now:

| Moment | Borrow for now |
|---|---|
| Egg cracking | `balloon_pop`, played faster |
| Egg hatching | `personal_best`, then the capybara's voice |
| Trade finished | `match_found` |
| Trade closed | `ui_modal_close` |

## Before the sounds can play

1. **Confirm you may use them.** Roblox only allows audio you made or have the rights to. Where did these six packs come from?
2. **Upload them** with the account or group that owns the game, or they can be silent in the live game. Roblox allows 2,000 free uploads per 30 days if you are ID-verified and 100 if you are not. There are 133 to upload, so without ID verification it takes two rounds.
3. **Skip three files:** the MP3 copies of `queue_loop`, `rp_fill_loop` and `rp_drain_loop`. The OGG versions loop better.

## Build order

1. `Sounds.luau`: the new list with volumes, plus loops and fades. A sound without an ID yet keeps today's sound, so nothing goes quiet halfway.
2. Menus and shop.
3. Answering, results and rewards.
4. Zone backgrounds and the climb choice.
5. Pets and emotes.
6. A full playtest in Studio, solo and with two players, with no errors in Output, then your ears for the final volumes.

**What this touches:** every screen uses `Screen.button`, and `Mascot`, `World`, `Timer`, `Round`, `Shop` and `Hatch` play or will play sounds. More than 20 test files use a simple stand-in for `Sounds`; those that reach the new loops need updating too. Scoring, saving and altitude are not touched.
