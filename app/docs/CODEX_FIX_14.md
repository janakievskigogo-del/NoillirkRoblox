# Goal 14 review

## Findings

1. **High · Phoenix tail reads as short, crossed tufts** (`src/client/Mascots/Phoenix.luau:81`, `src/client/Mascots/Phoenix.luau:160`, `src/client/Mascots/Phoenix.luau:195`, `src/client/Mascots/Phoenix.luau:279`). The seven hinges start at the rump, but the rendered strips span only 28–52 px from `y = 23`. The crest-to-rump body is about 65 px tall. Two adjacent left-side paths also swap horizontal order as they reach their tips, and consecutive strips can move apart as the wave passes. **Minimal fix.** Keep the seven existing hinges and packed strip counts. Give the ribbons left-to-right vertical lengths of `73, 78, 82, 86, 82, 78, 73` px from the rump and distribute each plume’s existing rows between those endpoints using rounded row boundaries. Replace the crossing centerlines with seven ordered downward curves. Start at `x = 2 * (i - 4)`, hold the fan narrow over the first quarter, then spread toward `x = {-52, -36, -19, 0, 19, 36, 52}` at the tips. Put a shallow S-bend in each curve and curl the outer tips farther outward in the last fifth. Bridge adjacent strip spans before tapering to the tip so the flame cores stay connected during the phased ripple. Use the `#3A0A06` outline, retain the yellow cores and orange/crimson edges, and keep the sixteen-ember pool. Assert the tail’s downward reach and adjacent-strip continuity in IDLE and CLIMB. Refit the 40 px banner icon at `src/client/Banner.luau:1486` for the extended tail.

2. **Medium · Albatross loses both wingtips in the narrow Shop preview** (`src/client/Mascot.luau:210`, `src/client/Shop.luau:849`, `src/client/Shop.luau:903`). `showcaseBounds` still reports the generic 150 px body width. The IDLE wing art spans `x = -99..102`, so at 375 px viewport width the 139 px stage scales the bird to roughly 165 px wide and clips both tips. The generic bottom bound of `y = 52` also misses the current Phoenix tail at `y = 75`. **Minimal fix.** Give Albatross and Phoenix their own `showcaseBounds` rectangles based on their posed art, including the extended Phoenix tail and clearance for the downstroke. Use the same rectangle for IDLE and CLIMB. Cover the 139 px Shop stage in the geometry check.

3. **Medium · The active count passes while the allocated mascot pool exceeds 240** (`src/client/Mascot.luau:80`, `src/client/MascotSpectacle.luau:143`, `tests/MascotFlight.spec.luau:156`). Every mascot allocates 32 balloon-burst Frames, including winged mascots that never use them. Those Frames sit outside the subtree counted by `MascotSpectacle.create`, and the test compares only visible geometry and active reservations. An instrumented run counted 243 allocated GUI objects for Macaw, 269 for Owl, 271 for Phoenix, and 272 for Astral Sovereign. **Minimal fix.** Allocate the balloon-burst pool only while a balloon bundle exists and release or reuse its slots when switching away. Assert `1 + Kit.guiCount(rig) <= Kit.mascotLimit` alongside the active budget in the winged-mascot spec.

4. **Medium · The Prime clouds’ highlight tops render gray** (`src/client/Spectacles/Kit.luau:448`). `CloudScanline` leaves `BackgroundColor3` at the Frame default of approximately `#A3A2A5`. `UIGradient.Color` blends with the parent’s background, so even the `#FFFFFF` stop inherits that gray and the scanlines meet an independently colored shadow fill. **Minimal fix.** Set `BackgroundColor3 = Color3.new(1, 1, 1)` on `CloudScanline`, as `Kit.gradient` does at line 192. Assert that base color in the Prime scene spec. [Roblox UIGradient reference](https://create.roblox.com/docs/reference/engine/classes/UIGradient#Color)

5. **Medium · The Prime crest lifts three broad slabs per bank** (`src/client/Spectacles/Kit.luau:420`, `src/client/Spectacles/Kit.luau:471`, `src/client/SkyTakeover.luau:738`). Each section uses one height sample and stretches a 20-glyph silhouette to the section width. At 1607 px the source glyphs are 3–4 cells wide and one cell high, so they render as 21–28 × 7 px rectangles. Passing a sample peak can also leave a roughly 32 px lift difference at the boundary between neighboring sections. **Minimal fix.** Keep the seeded schedule and 7 px height snap. Lay out the heads on the 7 px grid and sample lift at individual head centers. Reuse pooled scanlines and share the solid lower fill within each bank to keep the scene within 90 GUI objects. Check the crest between head centers at a desktop width as well as at 375 px.

6. **Low · Albatross’s outer hinges stay dipped at the end of each powered beat** (`src/client/Mascots/Albatross.luau:146`). The shoulder returns to zero at phase wrap, while the delayed cosine leaves the outer hinge about 1.94° down at full power. The signed sweep is downward on both sides. **Minimal fix.** Fade the delayed outer term to zero near the horizontal endpoint, for example by multiplying it by `math.min(1, 4 * beat)`. Assert zero rotation at the wrap with climb power still at one.

## Checks

- **Roblox paths and lifecycle.** The connected Edit tree contains `StarterPlayerScripts.Client`, its `Spectacles.Feathers`, `Spectacles.Kit` and `Mascots.Plumage` modules, and the `ReplicatedStorage.Shared` dependencies, including `Ranked` and `SkyTakeoverOwner`. Sampled Studio scripts still reflect the baseline. The new cloud patterns top out at ten runs, or 20 keys in each matching color and transparency sequence. `Feathers` and `Pixel` split packed rows at the same limit. Home disconnects its dot timer on dismissal, hiding and destruction. Banner’s shared Heartbeat disconnects after the last plate is destroyed. Live Roblox input and rendering remain unverified.
- **Home and Multiplayer.** The three 44 px pills share 12 px gaps and the dock edges at 375 px. With sibling Z ordering, the full-screen dismiss button sits above the card and the overlay sits above game HUD layers. Home’s layout uses the queried Roblox insets, and the dismiss target covers the in-game GUI. The open path checks Home and its parent visibility and an existing overlay. Multiplayer retains Rooms, Leaderboard and the read-only Ranked Top 100. Queue callbacks are gone from the active client flow. `RankedUi.tab` is dormant, and server `queue` events occur during queue operations that this client no longer initiates. Ranked Results still accepts the RP payload and offers Menu and Share.
- **Prime timing and circles.** Prime and `Kit.cloudWave` contain no rounded puffs. The Prime scene uses 15 cross stars and 89 GUI objects. Crest starts are seeded 3–6 s apart, each pass lasts 2.7 s, and the crest is outside the samples’ lift radius at both endpoints. Reduce Motion freezes the sea and star opacity.
- **Wing shading and Albatross naming.** `Feathers.paintWing` stamps layered feathers with lit and shadowed edges, seams and palette-specific marks. Left-wing chunks mirror in both position and gradient direction. Bone Dragon keeps its original silhouette and ribs with a subtle root shadow in the teal membrane. Albatross’s catalog, shop and banner paths use the new `ALBATROSS` lookup, with `JET STREAM` and the perk intact. Both cyan-white wakes use `Kit.bodyAnchor` on tip markers parented to the matching outer hinges.

All 13 Lune specs passed. The counts below come from the flight spec’s IDLE and CLIMB sweep with an in-memory allocation counter. Active figures include reservations. Allocated figures include hidden GUI objects and exclude gradient instances. Sky Dragon is included because the brief calls it out alongside the winged and gliding mascots.

| Mascot | IDLE active | Peak CLIMB active | Peak allocated |
| --- | ---: | ---: | ---: |
| Ladybug | 55 | 139 | 177 |
| Flying Squirrel | 123 | 159 | 211 |
| Bumblebee | 100 | 204 | 242 |
| Monarch | 65 | 155 | 193 |
| Macaw | 163 | 203 | 243 |
| Dragonfly | 90 | 206 | 250 |
| Paper Plane | 34 | 64 | 112 |
| Owl | 190 | 225 | 269 |
| Golden Eagle | 167 | 195 | 251 |
| Stork | 202 | 222 | 270 |
| Prism Owl | 150 | 214 | 258 |
| Albatross | 86 | 116 | 148 |
| Phoenix | 219 | 239 | 271 |
| Sky Dragon | 95 | 167 | 223 |
| Bone Dragon | 156 | 209 | 253 |
| Noillirk Prime | 201 | 239 | 271 |
| Astral Sovereign | 192 | 240 | 272 |
