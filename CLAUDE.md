# Noillirk Roblox — Solo Claude Code Rules

## Execution & Tool Rules (STRICT)
- **Solo Claude Code Only:** Work directly as sole architect, builder, and playtester. **NEVER** invoke Codex CLI (`codex`, `codex exec`, `/codex:*`, or any OpenAI model).
- **Roblox Studio MCP Only (NO ROJO):** Never run `rojo serve` or `rojo build`. Edit Luau source files in `C:\MONEY\NoillirkRoblox` and sync directly into the open Roblox Studio place (`Edit` mode) via `Roblox_Studio` MCP in yielding `task.wait()` chunks.
- **Game Branding:** Always title the game **Noillirk** everywhere (never `"Norical"`, `"Crowdict"`, `"Krillion"`, or `"DIG DEEP"`).
- **Topbar Safe-Area:** Always query `GuiService:GetGuiInset()` so Roblox top-left core buttons never overlap HUD elements.

## LihFolk Vault V2 & Skills

Vault: C:\Users\janak\Desktop\ClaudeClone\.claude\plugins\marketplaces\lihfolk\LihFolk Vault V2
All skills: C:\Users\janak\Desktop\ClaudeClone\.claude\plugins\marketplaces\lihfolk\skills
UI skill: C:\Users\janak\Desktop\ClaudeClone\.claude\plugins\marketplaces\lihfolk\skills\lihfolk-ui

Before planning or editing, read the vault's ROUTER.md and INDEX_SLIM.md (or INDEX.md), then the relevant vault notes and skills. For UI work, read lihfolk-ui\SKILL.md and use roblox-ui-builder as appropriate. For Noillirk's 2D pixel art, start with 51 2D Game Development\2D Game Development Start Here.md.

These are external references; do not copy the vault into app/src/. Existing Noillirk rules take precedence: placeId 72300886098431, Roblox_Studio MCP only, no Rojo, and never touch C:\MONEY\RobloxGame.