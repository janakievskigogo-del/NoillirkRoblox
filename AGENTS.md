# Noillirk Roblox — Boss + Smart Model-Routing Rules

## Strict Branding & World Rules
- **Game Title:** Always **Noillirk** (reverse of Krillion) across all UI, logos, badges, DataStore keys, and scripts. NEVER use `"DIG DEEP"`, `"Krillion"`, `"Crowdict"`, or `"Norical"`.
- **Topbar Safe-Area:** Always query `GuiService:GetGuiInset()` so Roblox top-left core buttons never overlap HUD elements.

## Studio Sync Rule (STRICT)
- **NEVER run `rojo serve`** and never connect the Rojo plugin to this place. Port 34872 is shared with other projects (YeetAPet once synced into this place that way).
- Sync code into Roblox Studio **exclusively through the `Roblox_Studio` MCP** (`execute_luau` in Edit mode): replace `ReplicatedStorage.Shared`, `ServerStorage.Prompts`, `ServerScriptService.Server` and `StarterPlayer.StarterPlayerScripts.Client` from `app/src` using the tree in `app/default.project.json`.
- `rojo build` (offline, to a file) is still fine for checking that the project builds.

## Role Split (Claude = Boss, Codex = Smart Router & Worker)
- **Claude Code (Boss / Architect / Studio MCP Playtester):** Inspects the repo, sets the architecture & `/goal`, audits `git diff`, runs `rojo build`, syncs into Roblox Studio (Edit mode), and executes live Studio playtests. Does NOT write bulky Luau files itself.
- **Codex CLI (Lead Worker & Subtask Router):** Receives Claude's `/goal` and routes each subtask by difficulty:
  1. **Hard / High-Risk Subtasks (`--model gpt-6.2-astra -c model_reasoning_effort="high"`):** Complex multi-file state machines, server-authoritative validation/matchmaking/trading, tricky animation/physics math, and read-only adversarial reviews.
  2. **Standard Multi-File Subtasks (`--model gpt-6.2-sol -c model_reasoning_effort="medium"`):** ScreenGui layouts, HUD panels, modals, prompt/alias data modules, and standard service wiring.
  3. **Quick / Light Subtasks (`--model gpt-6.2-sol -c model_reasoning_effort="low"`):** Small isolated fixes, formatting checks, and narrow test updates.
- **Windows Execution Guardrail:** Always disable the automatic review gate (`/codex:setup --disable-review-gate`), pass `--sandbox workspace-write --ask-for-approval never`, close stdin (`< NUL`) on `codex exec` calls so Windows never hangs waiting for input, and cap reviews to **1 review + 1 targeted fix pass** per phase.
