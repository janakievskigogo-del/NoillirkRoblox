# Noillirk playtest review

**Release recommendation — keep in playtesting.** The strongest part is seeing the world change after a good guess. The weakest part is being asked to trust comparisons and scoring rules that the game itself contradicts.

## Test record

Studio place 72300886098431, existing single-client session, saves disabled. Desktop 1607 × 764 with a 58 px top inset. Simulated iPhone 7 in both orientations. Returned to desktop and the home screen with Daily selected. No game edits, purchases, publishing or external sharing. The session's temporary feather balance increased from 960,141 to 972,607.

Classic, Crowd, Everyday & School, seven prompts. A nonsense guess bounced and accepted a retry on the same prompt. The result and share preview both claimed a higher climb than 85% of players.

| Prompt | Response | Points | Height after reveal |
|---|---|---:|---:|
| School subject | Math | 100 | 89 m |
| After-school activity | Soccer | 64 | 486 m |
| Purse contents | Wallet | 100 | 1,998 m |
| Where phones are prohibited | Timeout in pause menu, Cloud Cushion | 16 | 2,429 m |
| Birthday party | Cake | 100 | 5,714 m |
| Kitchen junk drawer | Rubber bands | 64 | 8,174 m |
| Summer vacation | Swim | 100 | 10,815 m |

Final score 544, reward 12,465 feathers. A separate Rare run accepted “driver” as “Bus driver” and awarded 4 points and 1 m. Left that run after the first reveal.

## Fix before public promotion

1. **Remove unsupported player comparisons.** The server returned 85 for 544 points and 10 for zero over seven prompts. The calculation uses fixed anchors and score per prompt. It never reads other players' heights. The chart and share text both imply a measured comparison. Replace both with personal best progress until comparable runs exist. Retest zero, first run and repeat runs. No population claim should appear without a measured cohort. See `app/src/shared/Percentile.luau:4–12,39–51` and `app/src/client/Screens/Results.luau:166,299`.
2. **Fix the score denominator.** The server uses prompts × 100. I counted 72 of 360 live boards with a 200-point first answer in Crowd, also 8 per topic in the local packs. One such answer and six 100s would give 800 of 700. This is a calculated case. I did not play an 800-point run. Show raw score or calculate the maximum from the actual board and mode. Test Crowd with and without bonus boards and Rare. See `app/src/server/RoundService.luau:692,1052` and `app/src/shared/Scoring.luau:19–22,50–54`.
3. **Keep the rule visible during phone input.** On a simulated phone the mode disappeared in both orientations. “Boosts” stayed visible while the school bus question wrapped to five lines in portrait. The compact layout explicitly hides the caption. Reserve one line for “Rare · Find an uncommon answer” or “Crowd · Pick the most common answer”. Move Boosts out of the question. Retest with a long prompt, wrong-answer feedback and an actual phone keyboard. See `app/src/client/Screens/Round.luau:86–87,340–361`.
4. **Make the menu honest.** I opened PAUSED with 18 seconds left, saw 13, 8 and 3, then TIME'S UP behind it. A warning was present. For untimed breaks in solo Classic, freeze the deadline. Otherwise title it “Menu” and show a live countdown. Setup promised zero but the active perk awarded 16. The recap said “Miss +16”. Show the equipped exception in setup and recap, then confirm the second timeout scores zero. See `app/src/client/Screens/Pause.luau:17–20`, `Setup.luau:92`, and `app/src/server/RoundService.luau:631–635`.
5. **Remove the Ranked dead end.** Home showed “Coming soon”, Help directed me to multiplayer, and multiplayer exposed a ranked leaderboard with no match entry in the tabs. Remove the instructions and mark the mode unavailable before the click. Check every entry route together. See `app/src/client/Screens/Home.luau:166–172`, `Info.luau:74`, and `Multiplayer.luau:240`.

## Improve the game itself

- **Teach with the reveal.** Soccer earned 64 points and 397 m after Math earned 100 and 89 m. The increasing lift is intentional. Show “#2 Soccer · #1 Sports practice” and a separate height gain. Explain the first acceleration once. Move the reward line off the mascot. For Daily, defer solutions until sharing them cannot spoil the challenge.
- **Be transparent about the board.** The local generator assigns shares by board size, type and seed. Those shares influence altitude and the double-point threshold. Use “board rank” for these values. Claims about surveyed players would need separate evidence. See `app/tools/prompt_bank/build.js:283,819` and `app/src/shared/Scoring.luau:64–86`.
- **Give Daily a level playing field if it is competitive.** Code review shows Daily stores the equipped mascot and permits perks. Identical guesses can therefore yield different results. Compare unboosted scores or standardize perks. Verify with two profiles on the same board. See `app/src/server/RoundService.luau:171–174,631–655,1259–1260` and `app/src/shared/Perks.luau:79–81`.
- **Explain the first click.** The existing home screen has excellent art and no example of the game. Add “Guess the crowd’s answer to climb” and show the Daily attempt limit beside its action. Keep Classic practice easy to find. Test with a fresh player who has never read Help.
- **Check the Studio place title.** The connected place used a legacy title. The in-game title correctly read Noillirk. Verify public metadata separately.

## Evidence limits

Read the matching project instruction files, vault router, processed the 1,318-entry index and consulted relevant sections and skills. Reference notes included *2D Game Development Start Here*, *HUD Design*, *Safe Areas and Insets*, *Core Loops and Session Design*, *First-Time User Experience and Onboarding*, *Multi-Client and Device Playtesting Protocols*, *QA Checklists Before Release* and *QoL Audit Checklist*. This was a targeted review. No exhaustive reading of every vault note, fresh profile, physical phone keyboard, live persistence, full Daily run, two-player match, controller or performance benchmark. Studio console history included asset-type mismatch warnings for asset 203785492 with no confirmed connection to this run.
