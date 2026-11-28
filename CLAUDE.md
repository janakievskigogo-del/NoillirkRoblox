# Noillirk Roblox — Boss + Two-Model Codex Router Rules

## Strict Branding & Studio Sync Rules
- **Game Title:** Always **Noillirk** (reverse of Krillion) across all UI, logos, badges, currencies (`Feathers`, which replaced `Sky Coins`), DataStore keys, and scripts. NEVER use `"DIG DEEP"`, `"Krillion"`, `"Crowdict"`, or `"Norical"`.
- **Roblox Studio MCP ONLY (NO ROJO):** Never run `rojo serve` or `rojo build`. Sync all scripts and assets into the open Roblox Studio place (`Edit` mode) exclusively via `Roblox_Studio` MCP.
- **Topbar Safe-Area:** Always query `GuiService:GetGuiInset()` so Roblox top-left core buttons never overlap HUD elements.

## Role Split (Claude = Boss, Codex = Two-Model Subtask Router)
- **Claude Code (Boss / Architect / Studio MCP Playtester):** Inspects the repo, sets the architecture & `/goal`, audits `git diff`, syncs into Roblox Studio (`Edit` mode) via `Roblox_Studio` MCP, and executes live Studio playtests. Does NOT write bulky Luau files itself.
- **Codex CLI (Lead Worker & Subtask Router):** Receives Claude's `/goal` and splits subtasks across two models by difficulty to maximize quality while conserving usage:
  1. **Hard / High-Risk Subtasks (`--model gpt-6.2-astra -c model_reasoning_effort="high"`):** Server-authoritative round/timer/climb state machines, zero-penalty bounce-back validation, DataStore persistence with offline fallback, and read-only adversarial reviews.
  2. **Standard Multi-File Subtasks (`--model gpt-6.2-sol -c model_reasoning_effort="medium"`):** ScreenGui lobby/HUD layouts, Solo Climb Setup modal, Settings modal, How-to-Play + 6-Tier Ladder modal, Pause overlay, Post-Match Summary, and responsive constraints.
  3. **Quick / Light Subtasks (`--model gpt-6.2-sol -c model_reasoning_effort="low"`):** Narrow isolated fixes, formatting checks (`stylua`), and small test updates.
- **Windows Execution Guardrail:** Keep the automatic review gate disabled (`/codex:setup --disable-review-gate`), pass `--sandbox workspace-write --ask-for-approval never`, close stdin (`< NUL`) on `codex exec` calls so Windows never hangs waiting for input, and cap reviews to **1 review + 1 targeted fix pass** per phase.
