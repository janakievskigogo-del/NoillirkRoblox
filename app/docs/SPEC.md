# Noillirk build spec

Noillirk is an original Roblox party game in the guess-what-the-crowd-says genre. The rebuild and acceptance criteria are in [CODEX_GOAL.md](CODEX_GOAL.md).

## Rojo project

- `src/client` maps to `StarterPlayerScripts.Client`.
- `src/server` maps to `ServerScriptService.Server`.
- Reusable modules in `src/shared` map to `ReplicatedStorage.Shared`. The prompt bank in `src/shared/Prompts` maps to `ServerStorage.Prompts` so answer boards stay server-side until the reveal.
- The place builds to `build/Noillirk.rbxlx`, using strict Luau and asset-free pixel art.

## Game flow

Players arrive in Home. Party gathers for 10 seconds once someone opts in and then runs 10 Sky Climb rounds. The first player sets the Party scoring mode and topic. Later arrivals enter at the next prompt. Solo begins immediately after setup and supports 10, 20 or endless rounds in either format. Endless Solo can finish from any reveal.

A listed answer earns lift by its rank and points by its scoring band and the round multiplier. In Sky Climb, a miss, pass, or timeout costs a balloon. The Skip Prompt boost skips the guess while preserving the balloon. A last-balloon loss returns the climber to Fernhollow unless a Re-Inflate token is available. Unlimited preserves balloons. Finished runs award progression and day-based streak bonuses.

## Verification

Run the gate list in [CODEX_GOAL.md](CODEX_GOAL.md). The selected Roblox type definitions and project sourcemap also support `luau-lsp analyze`. Open the built place locally in Studio to check Home, Solo, Party, animation, and the narrow layout. Record the outcome in [STATUS.md](STATUS.md).
