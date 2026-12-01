# CODEX GOAL 7 — Mascot roster expansion, organic climb spectacles, full-art room banners

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house helpers
(`Screen.*`, `Ui.make`, `Art.box`, `Theme`, `Catalog.*`, `Pixel.*`). All art is ORIGINAL (no copyrighted characters).
Part A and Part B run IN PARALLEL in the same checkout — edit ONLY the files your part owns. The working tree already
has uncommitted changes from goal 6 (Screens/*, Shop.luau, init.client.luau, Perks.luau): keep them, never revert.

## Shared contract

### Final roster (ids are stable save keys — NEVER rename an existing id; `Capybara` must stay `Config.Mascots[1]`)
Order `Config.Mascots` by tier, then as listed. `new` = new id. `*` = rename display name only.

| Tier | Mascots (id — display name) |
|---|---|
| GROUNDED `#6488EA` | Capybara (free starter), **Krill** new — Krill, SkyFrog — Pond Frog*, Snail — Garden Snail*, Ladybug, Squirrel |
| TREETOP `#38BDF8` | **FlyingSquirrel** new — Flying Squirrel, Bumblebee, Balloon, Monarch, **MossTurtle** new — Moss Turtle |
| KITE `#22C55E` | Macaw, HotAirBalloon, Dragonfly, PaperPlane, Owl, **NimbusAlpaca** new — Nimbus Alpaca |
| CLOUD NINE `#F59E0B` | **GoldenEagle** new, **Stork** new, **Airship** new, JellyPuff, Axolotl, CloudShiba, **PrismOwl** new — Prism Owl |
| JET STREAM `#EF4444` | **Satellite** new, **Thundercloud** new, **FlyingSaucer** new — Flying Saucer, Albatross (Jetstream Albatross), **SolarKoi** new — Solar Koi |
| SKY HIGH `#FACC15` | Phoenix, **SkyWhale** new — Sky Whale, **SkyDragon** new — Sky Dragon, **CometGecko** new — Comet Gecko |
| OVER THE MOON `#EC4899` | VoidCore (Void Core), MoonFisher — Moon Fisher*, BoneDragon, **StarAngler** new — Star Angler, RedBalloon (keep `forSale = false`, Robux showcase path unchanged) |
| TRUE NOILLIRK (prismatic) | **NoillirkPrime** new — Noillirk Prime (`price = 250000`, purchasable with Feathers), AstralSovereign (unchanged: 25,000 m Endless unlock), TungTungSahur (unchanged VIP) |

Character briefs for new ids: Krill (pink translucent krill, curled tail), Flying Squirrel (gliding membrane, fluffy tail),
Moss Turtle (cozy mossy shell, sprouting clover, floating spores), Nimbus Alpaca (fluffy sky-wool alpaca, tiny aviator
scarf), Golden Eagle, Stork (white with black wingtips, bundle), Airship (cigar envelope, gondola, rigging), Prism Owl
(iridescent twilight owl, floating crystal feathers), Satellite (solar wings, blinking dish), Thundercloud (storm cloud
with face), Flying Saucer (glowing UFO), Solar Koi (gold-and-crimson sky koi), Sky Whale (cosmic-blue whale), Sky Dragon
(serpentine eastern cloud dragon, jade-gold), Comet Gecko (star-tailed celestial gecko), Star Angler (deep-space angler
fish with lure), Noillirk Prime (royal cosmic Krill-Capybara sovereign, floating prismatic crown, cape).

### Wings rule (both parts)
No pixel layer may ROTATE/FLAP as a wing any more (no `Pixel.hinge` wing flapping, no generic shared wings). A builder
may keep a static folded/rest wing silhouette but must call `Pixel.fade(wingLayer, lift)` (already in `Pixel.luau`) in
its motion so the pixel wing fades out as the organic spectacle wing fades in during CLIMB. Non-wing hinges (tails,
rods, heads) may keep gentle motion.

### Outlines
`Pixel.rig` already draws a 1 px `#0B0B12` silhouette around every opaque part. Every builder must draw its body with
`Pixel.rig`/`part` (opaque parts, so they get the outline). Opaque organic spectacle shapes (wing feathers, bodies,
fins) get `Ui.stroke`-style 1 px black `UIStroke` (Transparency ~0.35); translucent glows/particles get none.

## Part A — HARD (gpt-6.2-astra, high): Per-Mascot Animation & Spectacle Engine
Owns ONLY: `src/client/MascotSpectacle.luau`, new folder `src/client/Spectacles/` (one `<Id>.luau` per mascot id +
`Kit.luau`), `src/client/Mascot.luau`, and the 24 EXISTING `src/client/Mascots/<Id>.luau` builders (wing rule only —
do not change their art otherwise). Do NOT touch `Mascots/init.luau`, `Pixel.luau`, `Config.luau`, Banner, Shop.

1. Keep the public API exactly: `MascotSpectacle.create(root, mascotId) -> { ownsSky, update(dt, t, climbAlpha), destroy }`
   (callers: `Mascot.luau`). `MascotSpectacle.luau` becomes the ENGINE: builds back/front layers, loads
   `Spectacles[mascotId]` (fallback: a tasteful tier-coloured generic recipe — never rectangle wings), runs recipes with
   its OWN dt-accumulated clock (clamp dt to 1/15; ignore `t`), and destroys everything on `destroy`.
2. `Spectacles/Kit.luau`: move existing helpers (`featherWing`, `flapWing`, `soft`, `link`) here and add a **pool**:
   `Kit.pool(layer, capacity, build)` returns `{ emit(init), step(dt, fn), clear() }`; instances are created once up
   front, recycled, never created during `update`. Hard caps: per-spectacle active particles ≤ `10 + rank * 3`
   (max 34), total pooled frames per spectacle ≤ 60. Also curved helpers: `Kit.crescent`, `Kit.ribbon` (chain of
   rotated rounded segments following a sine path), `Kit.ring` (UIStroke ellipse), `Kit.bolt` (jagged lightning from
   short rotated segments). Everything uses `UICorner`/`UIGradient`/rotation — NO flat rectangles as wings.
3. Recipe signature: `return function(kit, ctx) -> { step: (dt, clock, alpha) -> (), rest: ((alpha) -> ())? }` where
   `ctx = { back, front, def, rank, trail, reduceMotion: () -> boolean }`. Move the existing per-mascot branches
   (Phoenix, VoidCore, RedBalloon, BoneDragon, MoonFisher, Albatross, CloudShiba, HotAirBalloon, Balloon, Macaw,
   Dragonfly, TungTungSahur, Capybara, Ladybug/Monarch, Squirrel, PaperPlane, JellyPuff, Axolotl, Bumblebee, Owl) into
   recipe files, upgrading them, and write NEW recipes for every other id in the roster table (SkyFrog, Snail,
   AstralSovereign and all 17 new ids). Behaviour per mascot follows `docs/CODEX_GOAL_7_ANIM.md`.
4. Delete the dead `makeRing`/rings code (the old comment says concentric rings are retired). Layers stay behind/in
   front of the mascot; nothing may cover the HUD prompt (keep spans within ~±230 px x, −260..+80 px y at alpha 1).
5. Reduce Motion (`Screen.reduceMotion`): spectacle still shows while climbing, as a STATIC spread pose (wings open at
   their rest angle, auras at fixed alpha), no particles, no oscillation; alpha fades smoothly with `climbAlpha`.
6. Existing builders: apply the wings rule (remove rotating wing hinges; static rest wing + `Pixel.fade(layer, lift)`).
7. 60 FPS: no `Instance.new` in `update`; no `GetChildren`/`GetDescendants` per frame in recipes (cache lists).

## Part B — STANDARD (gpt-6.2-sol, medium): Catalog, new mascot builders, full-art room banners
Owns ONLY: `src/shared/Config.luau`, `src/client/Mascots/init.luau`, the 17 NEW `src/client/Mascots/<Id>.luau`,
`src/client/Banner.luau`, `src/client/Shop.luau` (only if needed for tier bars), and `tests/`. Do NOT touch
MascotSpectacle, Spectacles/, Mascot.luau, Pixel.luau or existing builder files.

1. Config: apply the roster table (rarity, name, order, `color`, `trail` 2 colours, `blurb` one kid-friendly line,
   `motif` from the existing motif set, `vip = false`). Add `GROUNDED = 6000` and `["TRUE NOILLIRK"] = 250000` to
   `RARITY_PRICE`; every buyable mascot uses `RARITY_PRICE[tier]` (Capybara stays 0). Server purchase/ownership code
   reads Config, so no server edits should be needed — verify `ShopService`/`DataService` accept the new ids.
2. 17 new builders in the style of existing ones (`Pixel.rig` palette + `part` rows, ~25–60 lines, original pixel art,
   distinct silhouettes — never a recolour), `Pixel.motion` idle bob/expressive pose for `idle|climb|pop|cheer`,
   following the wings rule. Register all in `Mascots/init.luau`.
3. Banner.luau: every roster id gets a bespoke `SCENES` entry (illustrated shapes) + `BACKDROPS` gradient + particle mix
   matching `docs/CODEX_GOAL_7_ANIM.md` banner notes. REMOVE the dark fallback gradient (`def.color` lerped 58 % to
   black) and any dark rectangle/box behind the mascot icon or the username. Backdrops are bright/saturated or rich
   cosmic gradients, never a flat dark slab. Username: tier-matched colour + 1.5–2 px contrasting `UIStroke`, readable
   at 375 px wide (TextScaled with `UITextSizeConstraint`, truncates instead of overlapping the icon). Banner art must
   animate through the existing single Heartbeat animator (no new connections per banner) and honour
   `Screen.reduceMotion` (static art).
4. Shop: confirm every card shows the 1 px outlined mascot and a coloured tier top bar for all 8 tiers (prismatic
   gradient for TRUE NOILLIRK); fix only if missing.
5. Add `tests/Catalog.spec.luau` (lune): every Config mascot id is unique, has a known rarity, Capybara is index 1 with
   price 0, all roster ids present, purchasable ones have price > 0.

## Gates (each part runs its own; report results honestly)
`stylua src tests`, `stylua --check src tests`, `selene src`, every `tests/*.spec.luau` with lune, and a retired-brand
scan (`DIG DEEP|Krillion|Crowdict|Norical` must have zero matches). Part A also greps that no file under `Mascots/` flaps
a wing hinge and that recipes never call `Instance.new` inside step functions. Finish with a short summary of changed
files and any gate failure verbatim.
