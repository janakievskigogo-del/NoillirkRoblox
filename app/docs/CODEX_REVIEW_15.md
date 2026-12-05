# CODEX REVIEW 15 — final read-only quality gate across Prompts 1, 2 and 3

Specs: Prompt 1 = TRUE NOILLIRK remodels (`Mascots/NoillirkPrime.luau`, `Mascots/AstralSovereign.luau`,
`Mascots/Plumage.luau`, `Spectacles/NoillirkPrime.luau`), their banners (`Banner.luau`) and the question-box frames
(`PromptFrame.luau`, `Screens/Round.luau`, `init.client.luau` `view.mascotFrame`). Prompt 2 = `docs/CODEX_GOAL_14.md`
+ `docs/CODEX_POLISH_14.md`. Prompt 3 = `docs/CODEX_GOAL_15.md`; its diff vs what is already live in Studio is
`docs/CODEX_DIFF_15.patch`. Read the source files as needed.

Do NOT edit any source file. Write findings to `docs/CODEX_FIX_15.md` ONLY, ranked by severity, each with
`file:line`, the concrete failure, and the minimal fix. Only real defects; no style nits.

Check:
1. Roblox runtime errors (not just lune): nil indexing, `ColorSequence`/`NumberSequence` > 20 keypoints or
   non-monotonic keys, invalid enum/property names, strict casts hiding nil, modules required by paths that do not
   exist under `StarterPlayerScripts.Client` / `ReplicatedStorage.Shared`.
2. Leaks: Heartbeat/RenderStepped/property-changed connections and pooled particles not released on mascot switch,
   Shop close, round end, Home leave; overlays (Coming soon, PromptFrame) left behind.
3. Mobile (375px wide) and desktop overlap: Home 3-pill row, Coming soon card, Shop stage previews (wide Phoenix /
   Albatross / Hot-Air Balloon / Moon Fisher art inside `showcaseBounds`, shelf tiles), banners in narrow room rows,
   PromptFrame borders vs HUD, topbar safe area (`GuiService:GetGuiInset()`).
4. Budgets: every mascot IDLE+CLIMB active <= `Kit.mascotLimit` 240; takeover scenes <= 90; particles <= 65.
5. Prompt 3 acceptance: Monarch proportions, Ladybug never transparent, Pond Frog tongue/fly/pond with no detached
   legs, Squirrel nuts pooled, Hot-Air Balloon cloud/sun/flame in CLIMB only, Paper Plane origami + no red banner line,
   wind lines on Paper Plane/Jelly Puff/Axolotl/Dragonfly, Star Angler darkening + lure glow + fish + stars and fade
   back on IDLE, Moon Fisher capybara on crescent with paws, sway and periodic tugs, one big moon only, banners with
   no dark boxes/circles.
