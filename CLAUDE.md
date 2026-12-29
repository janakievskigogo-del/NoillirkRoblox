# Noillirk Roblox — Solo Claude Code Rules

## Execution & Tool Rules (STRICT)
- **Solo Claude Code Only:** Work directly as sole architect, builder, and playtester. **NEVER** invoke Codex CLI (`codex`, `codex exec`, `/codex:*`, or any OpenAI model).
- **Roblox Studio MCP Only (NO ROJO):** Never run `rojo serve` or `rojo build`. Edit Luau source files in `C:\MONEY\NoillirkRoblox` and sync directly into the open Roblox Studio place (`Edit` mode) via `Roblox_Studio` MCP in yielding `task.wait()` chunks.
- **Game Branding:** Always title the game **Noillirk** everywhere (never `"Norical"`, `"Crowdict"`, `"Krillion"`, or `"DIG DEEP"`).
- **Topbar Safe-Area:** Always query `GuiService:GetGuiInset()` so Roblox top-left core buttons never overlap HUD elements.

## LihFolk Vault V2 & Skills

Vault: %USERPROFILE%\Desktop\ClaudeClone\.claude\plugins\marketplaces\lihfolk\LihFolk Vault V2
All skills: %USERPROFILE%\.claude\skills
UI skill: %USERPROFILE%\.claude\skills\lihfolk-ui

Before planning or editing, read the vault's ROUTER.md and INDEX_SLIM.md (or INDEX.md), then the relevant vault notes and skills. For UI work, read lihfolk-ui\SKILL.md and use roblox-ui-builder as appropriate. For Noillirk's 2D pixel art, start with 51 2D Game Development\2D Game Development Start Here.md.

These are external references; do not copy the vault into app/src/. Existing Noillirk rules take precedence: placeId 72300886098431, Roblox_Studio MCP only, no Rojo, and never touch C:\MONEY\RobloxGame.
## Self-Improvement & Quality Rules (Learned Habits)
1. **Mistake Log Loop:** Whenever I correct a bug, layout mismatch, or bad assumption, end the task by adding a 1-line rule to the Mistake Log below so it is never repeated.
2. **Pro-Vocab Check:** For vague visual/animation requests, translate my description into the exact 2D animation / Roblox UI terms first, and ask up to 3 brief clarifying questions before editing.
3. **Blast Radius First:** Before editing shared modules (UI layout, mascot rigging, altitude math, DataStores), briefly list what else depends on them and verify none of those break.
4. **Closed-Loop Proof Only:** Never declare UI, animation, or gameplay work "done" from code inspection alone. Always verify in live Roblox Studio Play mode with zero Output errors/warnings and describe what was actually tested.

## Mistake Log
- (Auto-append lessons here after every corrected bug)
- Pixel art cut out of a screenshot keeps ragged scraps: redraw UI art on a clean pixel grid, keep it unrotated at rest, and inspect every edge at 5x zoom on magenta before showing it.
- When redrawing existing art, match the old colours too: measure old vs new brightness per area before showing it.
- Check every phone screen with Roblox's capture buttons showing and the keyboard open: no button may sit under them, sideways or upright, and the question must stay big (also after a wrong answer).
- When the user circles or draws positions, match the drawing exactly (corner, edge, centre), and check which items a request covers before moving others: only Settings was meant for the Roblox top row.
- Look at every pet's joints and both states of every toggle at 5x zoom before calling them done (no gaps, stray lines or half-filled panels), and check moving pets frame by frame on a recorded video, not on single screenshots.
- Never build a button by stretching or patching pieces of a painted picture: draw it whole on whole screen pixels, and check highlights inside round bars and the centring of side tabs by measuring, at 4x zoom.
- Draw platform icons the way Roblox shows them today, never from memory: Robux is the gray hexagon ring with a square hole, not green.
- Scenery that frames the screen (trunks, cliffs) must never end in a flat cut: step the camera through every height it is visible at, on PC and upright phone, before calling a scene done.
- A pet's climb must move at the map's own speed, and big celebrations wait until the pet has landed: check the fastest climb (True Noillirk) on a recording, also in multiplayer.
- Buttons cut out of a painted board carry scraps of their neighbours (gray lines, half a mushroom): draw the button whole and check all four corners at 4x zoom.
- Never use a nine-slice with SliceScale for painted frames (it comes out cut off on small phones): build it from three image pieces and look at it on an iPhone 7.
- After a playtest with a changed test value (like TRUE_SHARE = 1), put it back at once and compare Studio with the files: Studio keeps it even after a crash or restart.
- When one button in a group is redrawn, redraw its whole group the same way and measure the gaps between all of them in pixels: equal gaps, words centred.
- The same number must look the same on every screen (feathers in the lobby, Shop and Play Together): when one gets clearer, change the others too.
- Only put "Click on me!" on buttons that really do the thing: Roblox has no way to like a game from inside it.
- Wood between buttons on a painted board must be the same wood as the side posts, with the plank lines running straight through, but only about half as thick as the posts (8 px next to 18 px on PC, all gaps equal): as thick as the posts pulls the buttons apart.
- When a piece of a painted board is shown twice, check that nothing else stands on the same rows (the lantern's foot left a dark line floating in the grass): zoom in around the board too, not only on it.
- After a two-player Studio test, the Play button can stay on "Server & Clients" and open a window per player: tell the user to set the dropdown left of Play back to "Test" (F5), and check it before handing over.
- When building from a showcase, name every shown design that is being left out and ask about old art next to its replacement: the user expected all the ones they liked, and the old balloons gone.
- Clicking something in the Shop must play it at once with its sound (no second button), and every new sound gets its loudness measured against the other sounds and the music (app/tools/sounds/loudness.luau) before handing over.
