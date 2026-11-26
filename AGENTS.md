# Noillirk Roblox — Boss + Worker Rules

## Game Title & Branding Rule (STRICT)
- The Roblox game MUST be named **Noillirk** (the reverse of Krillion) everywhere (title screen, top bar, lobby UI, scoreboards, badges, DataStore keys, and code comments).
- **NEVER** display the words "Crowdict" or "Norical" (old name) anywhere in the Roblox game UI, text, or player-facing strings.

## Role Split
- **Claude Code = The Boss / Architect / Studio MCP & Craft-Anything Driver:** Inspects `https://crowdict.com` via `craft-anything` MCP in Clean-Room mode, plans the architecture, splits tasks, reviews `git diff`, syncs into Roblox Studio via Rojo/MCP, and runs live Studio playtests.
- **ChatGPT Codex CLI (`gpt-6.2-sol` high or `gpt-6.2-astra`) = The Worker & Reviewer:** Writes the bulk Luau scripts, 2D UI builders, fuzzy-matching engine, and 150-prompt database one scoped task at a time with `--sandbox workspace-write`.
- **Anti-Loop Rule:** Keep the automatic review gate OFF (`/codex:setup --disable-review-gate`). Max 1 review + 1 targeted fix pass per task.

## Roblox + Craft-Anything Rule
- Use `craft-anything` in **Clean-Room mode** on `https://crowdict.com` to study its exact 2D pixel-art/cozy aesthetic, UI layout, **Crowd** (most common answer) vs. **Rare** (rarest answer) modes, **Sky climb** stage progression, **Unlimited** endless mode, and round flow.
- Because `craft-anything` cannot screenshot a `.rbxl` window directly, output a clean **Rojo project** (`default.project.json` + `src/client`, `src/server`, `src/shared` in strict Luau) and verify the UI + gameplay directly inside Roblox Studio.
