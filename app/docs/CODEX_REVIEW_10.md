1. [init.client.luau:451](C:/MONEY/NoillirkRoblox/app/src/client/init.client.luau:451) — **high**. The shared budget misses the mascot’s attached effects. The round reserves 65 slots for local particles, but Bone Dragon’s attached spectacle builds 734 `GuiObject`s, including wings and fire arcs, outside that reservation. Charge effect geometry and particles to the shared budget, and simplify the wing rigs enough to fit it.

2. [init.client.luau:867](C:/MONEY/NoillirkRoblox/app/src/client/init.client.luau:867) — **med**. The owner pill overlaps `BoardDrawer` on a 375×480 viewport. With the minimum insets, the pill spans y=169–194 and the drawer starts at y=148. The collision code moves only `FloatingReveal`. Reserve the pill’s vertical space in the reveal layout and fit the drawer, reveal stack, and countdown together.

3. [init.client.luau:848](C:/MONEY/NoillirkRoblox/app/src/client/init.client.luau:848) — **med**. The round mascot changes size at the start of ascent. `Round` computes a fitted scale, while `Reveal` falls back to `1`. At 375×480 with minimum insets, that jumps from about `0.35` to `1`. Carry the fitted round scale into the ascent and recompute it only when the viewport changes.

4. [init.client.luau:490](C:/MONEY/NoillirkRoblox/app/src/client/init.client.luau:490) — **med**. The takeover starts on the server’s reveal clock, while the local ascent starts when the client receives the reveal. A delayed or replayed reveal can start a fresh climb after its takeover has expired. Use a shared ascent timestamp and seek the camera, mascot effects, and sky to the same elapsed time on receipt.

5. [MascotSpectacle.luau:134](C:/MONEY/NoillirkRoblox/app/src/client/MascotSpectacle.luau:134) — **med**. Reduce Motion still moves the mascot during round ascents. The static pose is blended by the changing climb alpha, so Sky Whale slides vertically and Comet Gecko eases into its tilt. Apply a fixed body transform for the reduced-motion climb state and use alpha only for fading the effects.

6. [RoomPanel.luau:40](C:/MONEY/NoillirkRoblox/app/src/client/RoomPanel.luau:40) — **med**. The aura is positioned once in the banner art. Noillirk Prime’s compact banner later moves, resizes, or hides its badge, leaving the aura detached or visible over an empty spot. Parent the aura to the badge and anchor it to the mascot holder.

7. [MascotSpectacle.luau:252](C:/MONEY/NoillirkRoblox/app/src/client/MascotSpectacle.luau:252) — **med**. Five of the six bird rigs fall below the required 1.4 Hz during sustained flight. Owl runs at about 1.10 Hz because sustain reduces the phase rate to 78% of the recipe frequency. The same power multiplier reduces the flap angles. Run sustained flight at the recipe’s frequency and required stroke range, with easing during transitions.

8. [Spectacles/MoonFisher.luau:9](C:/MONEY/NoillirkRoblox/app/src/client/Spectacles/MoonFisher.luau:9) and [Spectacles/StarAngler.luau:9](C:/MONEY/NoillirkRoblox/app/src/client/Spectacles/StarAngler.luau:9) — **med**. Both spectacles draw a second fishing rig while the body’s rig remains visible. Moon Fisher’s spectacle line starts at a fixed point instead of the moving rod tip, and Star Angler’s sonar follows the extra lure. Expose the body rig’s tip and lure anchors and drive the spectacle effects from those.

9. [Mascots/TungTungSahur.luau:32](C:/MONEY/NoillirkRoblox/app/src/client/Mascots/TungTungSahur.luau:32) — **med**. The character’s mallet runs on its own sine wave while the drum-moon and shockwaves use the spectacle’s strike phase. The visible mallet can miss the sky’s beat. Drive the character’s mallet, drum impact, and sky shockwaves from the same phase.

10. [RoomPanel.luau:128](C:/MONEY/NoillirkRoblox/app/src/client/RoomPanel.luau:128) — **med**. Strict analysis rejects assigning `row`, typed `Row?`, into the `Row` map. Bind `makeRow`’s result to a fresh `Row` local and assign that value to the map.

11. [SkyTakeover.luau:226](C:/MONEY/NoillirkRoblox/app/src/client/SkyTakeover.luau:226) and [SkyTakeover.luau:594](C:/MONEY/NoillirkRoblox/app/src/client/SkyTakeover.luau:594) — **low**. Comet Gecko’s meteors and Astral Sovereign’s comets move down-left with their bright heads on the up-right end, so their tails point forward. Reverse the gradients to put the bright heads at the leading ends.

All eight Luau specs passed. Selene reported zero errors using its cached Roblox definitions. The available sourcemap omits the new takeover modules, which limited strict-analysis coverage. I did not run a live Studio playtest.
