# Codex goal 2: Noillirk polish, mascots, richer world, space (4 sub-goals)

Work only inside `app/`. Read `docs/STATUS.md`, `docs/CODEX_GOAL.md` (rules still apply: Noillirk branding,
strict Luau, safe area via `GuiService:GetGuiInset()`, 44 px touch targets, single-line numbers with
`UITextSizeConstraint`, pooled instances, connections disconnected on teardown, server validates every remote).
You will be run once per sub-goal: do ONLY the sub-goal named in your prompt, completely, then run the gates
below and fix until clean, then append a short section to `docs/STATUS.md`.

**Originality rule (strict):** Noillirk is an original game in its genre. Do not copy another game's art, copy,
palette, character roster or layout. All pixel art is drawn by us from Frames (no external asset IDs). Use
the Noillirk Theme palette; you may add tokens (e.g. `PromptFill = #171B24`, `PromptEdge = #7F8A99`,
`Coral = #F07A5A`). Answer placeholder stays `Your best guess...`.

## Sub-goal 1: UI polish
- Prompt card: dark Noillirk panel (`PromptFill`), thin 1 px `PromptEdge` stroke, small corner radius,
  gold uppercase topic label left-aligned, bold off-white question, muted subtitle; left-aligned layout,
  card sits just below the mascot. Remove the white parchment fill and thick orange border in rounds.
- All buttons: shared hover (slight lighten) and press (scale 0.96 + darken) states via `Screen.luau`.
- Countdown: smooth ring. Build the arc from two half-disc masks (or segmented ring with per-frame fill
  fraction) updated every RenderStepped from server end time, so it depletes continuously. Gold normally;
  last 5 s lerps to `Coral` with a subtle scale pulse each second. Digits single-line.
- Top-right toolbar: one dark rounded pill with 4 pixel icons drawn from small Frames (no text):
  speaker (SFX toggle, shows slash + dim when off), music note (music toggle; add a quiet looping
  music track using an `rbxasset://` sound already shipped with Studio, or no-op toggle if none exists, and
  persist both toggles client-side for the session), flag (report prompt), door (exit to Home, with confirm
  in a round). Tooltips on hover. 44 px targets.
- Next-landmark callout: dark box pinned under the toolbar, above the ruler: "<Landmark> <height>m"
  for the next landmark above the current altitude. Add `src/shared/Landmarks.luau`, a sorted list
  from 0 to 20,000 m. Use real heights where real (Statue of Liberty torch 93, Big Ben 96, Great Pyramid
  139, Eiffel Tower 330, Empire State 443, Burj Khalifa 828, Angel Falls 979, Ben Nevis 1,345,
  Mount Fuji 3,776, Mont Blanc 4,808, Kilimanjaro 5,895, Everest 8,849) then game-scale ones:
  Airliner cruise 10,500, Weather balloon 11,200, The Moon 12,000, Asteroid belt 14,000, Mars 15,500,
  Jupiter 17,000, Saturn's rings 18,500, Cosmic Summit 20,000. Ruler ticks label every tick with "m".
- Ruler: tick labels right-aligned, current altitude pill, other players as small mascot-colored dots.

## Sub-goal 2: distinct mascots + visual shop
- Replace `Config.Mascots` and `Mascot.luau` with 7 genuinely different multi-part pixel mascots, each
  its own builder module in `src/client/Mascots/` returning a model Frame + `animate(dt, state)` where state
  is idle | climb | pop | cheer:
  1. `Capybara` (default, free): chunky warm-brown body, half-lidded goofy eyes, twitching nose, small
     round ears, tiny orange yuzu on its head; idle ear wiggle + stubby leg kicks.
  2. `Sky Frog` (unlock 200 coins): green tree frog with big eyes, throat puff, dangling legs.
  3. `Monarch` (unlock 350): butterfly with patterned orange/black wings that flap slowly.
  4. `Jelly Puff` (unlock 500): translucent pink jellyfish with trailing tentacles that ripple, tiny
     floating bubbles.
  5. `Axolotl` (unlock 650): pastel pink, 3 feathery gill fronds per side, wide smile, swaying tail.
  6. `Cloud Shiba` (unlock 800): cream/tan shiba, curled tail wag, perked ears, panting tongue.
  7. `Tung-Tung Sahur` (paid): stylised wooden drum-stick figure with goofy eyes, rhythmic tap animation
     and a gold sparkle/note trail. Unlocked by gamepass `TungTungSahur` (add to `Config.GamePasses`, ID 0
     with the existing Studio free-test path) and also grantable via DevProduct `TungTungSahurMascot`
     through the existing single `ProcessReceipt` handler and inventory flow.
     Keep the display name in one Config field so it can be renamed later.
  Migrate profiles: old mascot ids map to `Capybara`; owned list keeps valid ids only.
- Balloons: 3 (or 4) balloons on elastic strings, each bobbing with its own phase; mascot sways, looks
  around, kicks/cheers on big climbs, flinches on pop. Balloon skins become patterns (stripes, dots, star,
  ombre, etc.), not just colors.
- Home screen: add a "Your mascot" card (opens from a small button next to the mascot) with streak
  progress row and live animated mascot preview cards, equipped one gold-bordered, locked ones show price
  or the Robux tag.
- Shop: tabs `Mascots`, `Skins`, `Themes`, `Boosts`; every card renders a live animated preview (actual
  mascot, the patterned balloon bundle, a mini themed prompt card, a boost icon). No plain colored circles.
  Previews pause when the tab is hidden.

## Sub-goal 3: richer 0-8,000 m world
Keep the existing band names and altitude ranges in `World/Bands.luau`. Add density and life:
- Fernhollow/Timber Hall/Leafcrown: thicker textured trunks with bark stripes and hanging moss, more
  multi-shade foliage clusters, more wildflowers and red-spotted mushrooms, overhanging branches,
  falling leaves (pooled), light shafts, random bird flocks (3-7 birds, 2-frame flap) at random heights
  and intervals.
- Quilted Vale: more cottages with chimney smoke puffs, bigger patchwork fields, tiny farmers walking/
  hoeing, spinning windmills (4-blade) besides turbines, river shimmer, drifting clouds.
- Cloudharbor/Frostspire/Stormreach: multi-layer parallax cumulus, clearly visible jagged snow-capped
  peaks in Frostspire (currently hard to see), snowstorm gusts (snow drifts sideways in bursts), Stormreach
  rain + lightning flashes that briefly light cloud edges.
- Keep frame time sane: pool everything, cap particle counts, cull off-screen decor (Visible=false).

## Sub-goal 4: 8,000-20,000 m space + climb feel
- Extend `Bands.luau` continuously above Starwake (keep Starwake 7,500-8,000 as transition):
  `Stratoveil` 8,000-11,500 (sapphire to violet gradient, glowing Earth-curve rim below, satellites,
  aurora ribbons), `Lunar Reach` 11,500-15,000 (large crater Moon passing in parallax, asteroid rocks,
  cosmic dust), `Deep Field` 15,000-20,000 (dense starfields, nebula clouds, comets, a ringed gas giant
  and colorful planets), and a `Cosmic Summit` banner + celebration at 20,000 m. Never an empty void.
- Cap altitude at 20,000 m server-side (Config.MaxAltitude).
- Progressive resistance server-side in `Scoring.luau`: lift multiplier 1.0 below 8,000 m, linearly
  down to 0.5 at 12,000 m and 0.3 at 20,000 m. Add Scoring tests for it.
- Climb tween in `World/init.luau`: duration and easing depend on gain. Gain >= 300 m: Quart Out,
  1.6-2.2 s (fast surge, long settle). Gain < 150 m: Sine Out, 1.6-1.9 s (gentle float). Between: Cubic Out.
  Drops: Quad InOut. Speed-lines intensity scales with gain. Still exact meters, no cuts.

## Gates (every sub-goal)
```
stylua src tests
selene src
rojo build -o build/Noillirk.rbxlx
lune run tests/FuzzyMatcher.spec
lune run tests/Scoring.spec
lune run tests/Prompts.spec
```
Plus: case-insensitive search for `norical|crowdict|krill` in `src tests` returns 0 hits.
