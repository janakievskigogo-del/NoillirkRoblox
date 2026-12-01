# CODEX GOAL 5 — Climb-tier rarities, tier-wide perks, Shop accent bars, soft snow caps

Game title is always **Noillirk**. Do NOT run rojo. Do not touch files outside `app/`. Keep `--!strict`, tabs, house style
(`Screen.label`, `Theme`, etc.). Smallest complete diff; no new abstractions nobody uses.

## Part A (HARD — data + perks + server)

1. **`src/shared/Config.luau` `Rarities`** becomes exactly these 8 climb tiers, lowest first. Add a `color` hex field:
   | id | mark | color |
   |---|---|---|
   | `GROUNDED` | ● | `#6488EA` |
   | `TREETOP` | ◆ | `#38BDF8` |
   | `KITE` | ▲ | `#22C55E` |
   | `CLOUD NINE` | ★ | `#F59E0B` |
   | `JET STREAM` | ★★ | `#EF4444` |
   | `SKY HIGH` | ★★★ | `#FACC15` |
   | `OVER THE MOON` | ◆★ | `#EC4899` |
   | `TRUE NOILLIRK` | ♦ | `#FACC15` (prismatic: gold `#FACC15` -> magenta `#EC4899` -> cyan `#38BDF8`) |
   Remap every mascot AND emote `rarity =` value: Common->GROUNDED, Uncommon->TREETOP, Rare->KITE, Epic->CLOUD NINE,
   Legendary->JET STREAM, Mythic->SKY HIGH, Cosmic->OVER THE MOON, Secret/Special->TRUE NOILLIRK.
   Rekey `RARITY_PRICE` / `EMOTE_PRICE` with the new ids (keep the same numbers). Fix all comments that name the old rarities.
2. **`src/shared/Catalog.luau`**: `rank`/`mark` keep working with the new ids; `mark` must not double-upper-case
   oddly (ids are already upper). Add `Catalog.color(rarity): Color3` and `Catalog.prismatic(rarity): boolean`
   (true only for TRUE NOILLIRK). Rank 1 fallback = GROUNDED.
3. **`src/shared/Perks.luau`**: key perks by tier id (all mascots in a tier share it; never named after a mascot):
   - GROUNDED `Starter Buoyancy` — standard climb, cosmetic starter tier (no effect fields).
   - TREETOP `Canopy Collector` — +5% Feathers.
   - KITE `Tailwind` — +10% Feathers, +2s per prompt.
   - CLOUD NINE `Cloud Cushion` — cushion (existing semantics).
   - JET STREAM `Jetstream Surge` — +10% altitude, boostFrom Jet Stream (64), +15% Feathers.
   - SKY HIGH `Skyward Shield` — shield + 15% altitude from Sky High (100).
   - OVER THE MOON `Lunar Gravity` — shield + 18% altitude from Sky High (100) + 20% Feathers.
   - TRUE NOILLIRK `Noillirk Blessing` — shield + 25% altitude from Sky High (100) + `Last-Second Hint` (hint = true).
   Expose `Perks.forTier(id)` and keep `Perks.forMascot(id)` (= forTier of the mascot's tier). Every tier returns a Perk
   (GROUNDED included). Keep `Perks.enabled(kind)` (Ranked -> false), `RANKED_NOTE = "Cosmetic only in Ranked 1v1"`,
   CUSHION_POINTS, HINT_SECONDS.
4. **`src/server/RoundService.luau`**: perks already hooked (perkOf, cushion, shield, boost, seconds, hint, feather share).
   Verify they still work with the new table; replace the hard-coded `Apex Aura` notice text with the perk name
   (`Noillirk Blessing: ...`). Ensure a GROUNDED perk with no fields changes nothing. Solo/Casual on, Ranked off.
5. **`src/shared/Scoring.luau`**: drop the `rarity` field from `Tier` (it holds Common/Uncommon/...; remove every reader),
   and set `TierColors` to the hexes above (Grounded `#6488EA` ... Sky High `#FACC15`, True Noillirk `#FACC15`; keep Miss).
   Do NOT rename the Crowd/Rare scoring MODE — `"Rare"` there is a game mode, not a rarity.
6. Grep `src/` for any remaining rarity words `Common|Uncommon|Rare|Epic|Legendary|Mythic|Cosmic|Special` used as a
   rarity (code, comments, mascot header comments in `src/client/Mascots/*.luau`, Banner, MascotSpectacle, Mascot.luau)
   and convert to tier names. Leave alone: the `"Rare"` scoring mode, prompt-bank answer data
   (`src/shared/Prompts/*`), and unrelated English (e.g. "most common answer").

## Part B (STANDARD — Shop UI + Art). Read Part A's result first: use `Catalog.color` / `Catalog.prismatic`.

1. **`src/client/Shop.luau`**: every mascot card in the bottom shelf ScrollingFrame and the top info panel gets a
   full-width 4px accent Frame pinned at the top edge (`BorderSizePixel = 0`, ZIndex above the card background) in the
   tier color. TRUE NOILLIRK: white bar + `UIGradient` gold->magenta->cyan whose `Offset` tweens/loops (one shared
   RunService/tween loop, cleaned up with the Shop). Non-mascot items: no bar or neutral.
2. **Selection fix**: each shelf card's clickable button has `Active = true`, `Selectable = true`, `AutoButtonColor`
   as the house style, ZIndex above any overlay/gradient/label children (children that are decorative get
   `Active = false` / `Interactable = false` so they don't eat input), size >= 44x44 px. Clicking/tapping a card must
   select it and refresh: center-stage mascot, IDLE|CLIMB preview, IN A ROOM banner, tier perk readout, BUY/EQUIP/WEARING.
   Find the real reason clicks fail today (overlapping ScrollingFrame/overlay, `Active` on a covering frame,
   InputBegan on a non-GuiButton, etc.) and fix that root cause.
3. Info panel shows: tier mark+name (tier color), the accent bar, perk title + text, and `Perks.RANKED_NOTE`.
4. **`src/client/World/Art.luau` PEAKS (~line 86-140)**: peaks in the 450m–4,500m band read as tall narrow white spikes.
   Make them broad natural ridges: wider `half` values and a fuller profile (e.g. exponent well below 0.85 / rounded
   shoulder so width stays large until near the summit), snow only on the upper ~30% of each peak with an irregular
   snow line. Keep every peak grounded at RANGE_BASE and keep the row-based Frame approach and instance count similar.

## Done when
- `rg -n "\"(Common|Uncommon|Rare|Epic|Legendary|Mythic|Cosmic|Special|Secret)\"" src` hits only the scoring mode
  ("Rare" in Setup/Round/Reveal/Info/Scoring Mode type) and Prompts data.
- `selene`/`stylua --check` clean if available; no type errors you can see.
- Short summary of changed files written at the end of your reply.
