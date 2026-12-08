# Noillirk Roblox — Solo Claude Code Rules

## Execution & Tool Rules (STRICT)
- **Solo Claude Code Only:** Work directly as sole architect, builder, and playtester. **NEVER** invoke Codex CLI (`codex`, `codex exec`, `/codex:*`, or any OpenAI model).
- **Roblox Studio MCP Only (NO ROJO):** Never run `rojo serve` or `rojo build`. Edit Luau source files in `C:\MONEY\NoillirkRoblox` and sync directly into the open Roblox Studio place (`Edit` mode) via `Roblox_Studio` MCP in yielding `task.wait()` chunks.
- **Game Branding:** Always title the game **Noillirk** everywhere (never `"Norical"`, `"Crowdict"`, `"Krillion"`, or `"DIG DEEP"`).
- **Topbar Safe-Area:** Always query `GuiService:GetGuiInset()` so Roblox top-left core buttons never overlap HUD elements.
