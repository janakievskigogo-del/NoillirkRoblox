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
- Never build a button by stretching or patching pieces of a painted picture: draw it whole on whole screen pixels, and check highlights inside round bars and the centring of side tabs by measuring, at 4x zoom.
