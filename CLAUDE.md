# Noillirk Roblox — Boss + Two-Model Codex Router Rules

## Strict Branding & Studio Sync Rules
- **Game Title:** Always **Noillirk** across all UI, logos, badges, DataStore keys, and scripts. NEVER use `"DIG DEEP"`, `"Krillion"`, `"Crowdict"`, or `"Norical"`.
- **Roblox Studio MCP ONLY (NO ROJO):** Never run `rojo serve` or `rojo build`. Sync all scripts and assets into the open Roblox Studio place (`Edit` mode) exclusively via `Roblox_Studio` MCP in yielding `task.wait()` chunks.
- **Topbar Safe-Area:** Always query `GuiService:GetGuiInset()` so Roblox top-left core buttons never overlap HUD elements.

## Role Split (Claude = Boss, Codex = Two-Model Subtask Router)
- **Claude Code (Boss / Architect / Studio MCP Playtester):** Inspects the repo, sets the architecture & `/goal`, audits `git diff`, syncs into Roblox Studio (`Edit` mode) via `Roblox_Studio` MCP, and executes live Studio playtests. Does NOT write bulky Luau files itself.
- **Codex CLI (Lead Worker & Subtask Router):** Receives Claude's `/goal` and routes each subtask by difficulty. **ONLY `gpt-6.2-sol` — NEVER use `gpt-6.2-astra`** (it burns through the usage limit far too fast). Every subtask, including hard ones and reviews, runs on `gpt-6.2-sol`:
  1. **Hard / High-Risk Subtasks (`--model gpt-6.2-sol -c model_reasoning_effort="high"`):** Pixel anatomy remodels, wing/spine kinematics, animation physics, server-authoritative scoring/perks/persistence, altitude/percentile curve math, and read-only adversarial reviews.
  2. **Standard Multi-File Subtasks (`--model gpt-6.2-sol -c model_reasoning_effort="medium"`):** Shop UI, End Summary screen, mascot art/banner builders, cloud/backdrop layers, and catalog expansion.
  3. **Quick / Light Subtasks (`--model gpt-6.2-sol -c model_reasoning_effort="low"`):** Narrow isolated fixes, formatting (`stylua`), and small test updates.
- **Windows Execution Guardrail:** Keep the automatic review gate disabled (`/codex:setup --disable-review-gate`), pass `--ask-for-approval never` BEFORE `exec` (`codex --ask-for-approval never exec --sandbox workspace-write ...`), close stdin (`< NUL`) on `codex exec` calls so Windows never hangs waiting for input, and cap reviews to **1 review + 1 targeted fix pass** per prompt.
