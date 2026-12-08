# CODEX GOAL 20 — centered Question Card + above-card perch, no-snap ascent, Comet Gecko on Solar Koi's anchor

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers (`Screen`, `Ui`, `Theme`). Smallest complete diff; never revert changes you did not make (many unrelated
uncommitted edits exist). Finish with `stylua` on changed files, `selene src`, and the relevant `tests/*.spec.luau`
via lune (tools: `C:/Users/Hristijan/.rokit/bin/{stylua,selene,lune}.exe`). Several specs already fail for unrelated
reasons (Flight15, MascotFlight, Grounded15, PhoenixAlbatross, RetiredMascot, Royal16, ShopCards, SkyTakeoverScenes) —
don't make any new ones fail; update a spec only if it asserts the old card/perch positions. Report changed files and
verbatim results.

## 1. Centered Question Card, Boosts corner, above-card mascot perch
- `src/client/Screens/Round.luau`: the prompt card (`prompt`, AnchorPoint 0.5,0; positioned by `positionPrompt` with
  `cardX`) is currently shifted right. Center it at X = 50% (`cardX` = 0), shrinking `cardWidth` as needed so it never
  overlaps the right altitude ruler (`right` inset) or the left HUD on desktop and 375px wide screens (keep
  symmetric margins around center, clamp width).
- Keep `Boosts` anchored on the card's top-right corner (as today), never overlapping the question text.
- `src/client/init.client.luau` ~line 987: while the prompt card is open (`roundView`), the mascot + 3 balloons perch
  above the LEFT section of the centered card: X ≈ card left edge + 30% of card width (≈ 32–35% of the screen on
  desktop), and its Y just above the card's top border (balloons above it). Expose the card's resolved left/width/top
  from Round (or compute from the same layout numbers) so the perch tracks the real card, including on 375px.
  The card currently follows `mascotCenter + cardOffset`; invert as needed so the card is the layout anchor and the
  mascot sits on it — no overlap between mascot body and card text.

## 2. Seamless Beat 1 → Beat 2 and card close
- On valid answer submit: smoothly fade/close the card and its Boosts button (≈0.15–0.2s) and keep them hidden
  through the climb and the Tier Reveal.
- The ascent starts from the mascot's exact current on-screen X/Y perch (no snap to 14%, no Y jump): `Mascot.perch`
  glide must start from the live `perchX` (and live vertical position) and ease to X = 50% over
  `Config.CenterGlideSeconds` while the world scrolls. Remove/replace the old `width * 0.14` perch everywhere.
- On NEXT ▸ (next prompt): glide the mascot back to the above-card perch and reopen the centered card smoothly.
- Multiplayer/ranked round views must use the same layout (no regressions to Home/Shop perches).

## 3. Comet Gecko exactly on Solar Koi's anchor
- In the Shop stage (IDLE and CLIMB), Home, and the in-round perch, Comet Gecko's body must sit at exactly the same
  screen X/Y as Solar Koi's body. Today the `CometGecko` entries in `SHOWCASE_ART` / `HOME_IDLE_ART` in
  `src/client/Mascot.luau` (added for the comet tail) re-fit the stage and push the gecko up and right over the pond.
  Make the gecko use the same body anchor/fit as Solar Koi (e.g. drop those entries or fit on the body only) while the
  IDLE undulating stream and full CLIMB stream stay attached behind it (`src/client/Spectacles/CometGecko.luau`). If
  the gecko's sprite origin itself is offset vs Solar Koi's (`src/client/Mascots/CometGecko.luau` vs
  `Mascots/SolarKoi.luau`), correct that so the visible body centers coincide. Add a small lune spec asserting the
  two mascots resolve to the same stage anchor.
