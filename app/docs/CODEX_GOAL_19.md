# CODEX GOAL 19 — Comet Gecko IDLE stream, tier-scaled answer speed strikes, eyebrow-free Sad Balloon

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers (`Pixel`, `Kit`, `Screen`, `Art`, `Theme`). Procedural pixel GUI only, no new asset ids. Smallest complete
diff; never revert changes you did not make (the worktree has many unrelated uncommitted edits). Every new GUI object
pooled once and released on teardown; respect `Kit.mascotLimit`, Reduce Motion fallbacks (static/hidden effects).
Finish with `stylua` on changed files, `selene src`, and every `tests/*.spec.luau` via lune; report changed files and
verbatim results.

## 1. Comet Gecko comet stream in IDLE (`src/client/Spectacles/CometGecko.luau`, plus `MascotSpectacle.luau` only if needed)
Today the cyan-gold comet tail (plasma/glow/core ribbons + head glow) only shows/animates during CLIMB; `rest()` and
idle leave the gecko without it. Make the stream visible in IDLE (Home screen, Shop IDLE preview, pre-answer hover):
- IDLE: ~55–65% of full length, softer (slightly more transparent), gentle undulating wave (slow travelling sine,
  small amplitude), no star-shard burst emitter (a very light trickle at most). Must stay inside the Shop stage and
  never overlap the IDLE|CLIMB buttons or the bottom shelf (desktop + 375px), and fit the bottom-strip card and 44×40
  badge (or be hidden at those sizes if the recipe already has a small-size path — keep it tidy).
- CLIMB / gameplay ascent: smoothly lerp from the IDLE stream to today's full-length stream with the climb alpha (no
  pop), then back on settle.
- Reduce Motion: static short stream, no wave.

## 2. Tier-scaled diagonal speed strikes after answering (new `src/client/World/SpeedStrikes.luau`, wired in `src/client/World/init.luau` and wherever the settled answer's rarity tier is known)
When the player submits a valid answer and the ascent starts, show slim diagonal cyan/yellow speed strikes rushing
past the viewport (down-left diagonal, bright head at the leading end, cyan `#22D3EE`-ish and gold `#FACC15`-ish
alternating), slightly thinner and shorter than the existing white AirRush streaks so they accent, not clutter.
Count scales by the answer's achieved rarity tier (6 tiers, lowest→highest), pick a random count in range per climb:
- GROUNDED: 0–1 · TREETOP: 2–3 · KITE: 5–7 · CLOUD NINE: 9–12 · JET STREAM: 14–18 · SKY HIGH and TRUE NOILLIRK: 20–26
Pace rises subtly with tier. Pool 26 strikes once; drive from the World's existing single RenderStepped loop (no new
connections). Plumb the achieved tier index (1–6) through the existing climb call (alongside `tierLevel`) — find the
caller that computes the answer's rarity. Fade all strikes out cleanly when the climb reaches its target altitude /
transitions into the Tier Reveal; hidden under Reduce Motion and when the sky is covered (same rules as `rushLayer`).
Add `tests/SpeedStrikes19.spec.luau` asserting the tier→count ranges and that strikes clear after the climb ends.

## 3. Sad Balloon: remove eyebrows only (`src/client/Mascots/Balloon.luau`, plus `Banner.luau`/`Shop.luau` only if they draw their own Balloon face)
Delete only the two dark brow strokes (the `k` pixels in the sprite rows above the eyes — rows 3 `.blbbkbkbbbbs` and
4 `bbbkkbbbkkbbb`; replace with body `b`, keeping the `l` highlight and `s` shade pixels). Keep watery eyes (`wk`/`kk`),
the tear `a`, the downturned frown, size, sky-blue body, and the connected swaying black rope exactly as is. Update
the header comment (no "droopy brows"). Verify every view (IDLE, CLIMB, gameplay, Shop card, IN A ROOM banner) uses
this sprite or apply the same removal there.
