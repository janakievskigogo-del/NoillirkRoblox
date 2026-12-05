# Noillirk review 15 findings

## P1 — The Party panel covers the question during an active round

`src/client/init.client.luau:938`, `src/client/init.client.luau:983`, `src/client/Screens/Round.luau:338`

At 375 × 667 with 12 px side insets, the question card spans x=21–312 and the visible Party panel spans x=81–261 across the same vertical area. Its player rows render over the question because `hudLayer` sits above `phaseLayer`. The desktop layout can also overlap the card and its Boosts button. At 1607 × 753, the question extends to x≈1319 and the panel starts at x=1243. On narrow screens, put the player list behind a Players toggle. On desktop, reserve the panel's width before laying out the question and position the entire card, including its frame and button, within the remaining space.

## P1 — The mobile keyboard pushes the answer dock over the question

`src/client/Screens/Round.luau:210`, `src/client/Screens/Round.luau:221`

The keyboard changes the dock position while the question keeps its full viewport-derived height. When `latest` falls below `safeTop`, the clamp sorts the endpoints and can place the card too low to clear the dock. At 375 × 667 with `safeTop=200` and a keyboard starting at y=350, the dock starts at y=256 while the 108 px card spans y=200–308. The dock covers 52 px of the question, including its lower frame. Refit the card using the keyboard-adjusted space above the dock. Account for the border, Boosts button and hint, and use a compact prompt layout if the normal card cannot fit.

## P2 — Noillirk Prime and Astral Sovereign outgrow the Shop preview bounds

`src/client/Mascot.luau:219`, `src/client/Shop.luau:905`

Both remodels fall back to `BODY_ART`. In sampled climb poses, their shared scaled rectangle starts at x=−97.5 and y=−78, while Noillirk Prime reached x≈−162 and y≈−158 and Astral Sovereign reached x≈−132 and y≈−141. At 375 px wide, the Shop stage is only 139 px wide, so fitting that rectangle cuts off the wings. The same underestimated vertical bounds can clip the wing tops on desktop. Give both models pose-inclusive bounds, center the asymmetric bounds on both axes, and reserve room for the Shop's bob and sway. Use the same fit in IDLE and CLIMB.

## P2 — The Shop clips Albatross's wakes and Star Angler's light cone

`src/client/Shop.luau:905`, `src/client/Spectacles/Albatross.luau:28`, `src/client/Spectacles/StarAngler.luau:157`

The stage fits the bodies and then clips the attached effects. In a 139 px mobile stage, the Albatross wake reaches about 10 px past the left edge. In a 455 px desktop stage it crosses the control row and continues below the stage. Star Angler's cone projects off the right of the mobile stage, cutting off the lit area where the fish are meant to brighten. Include the anchored effects in the shared IDLE/CLIMB fit, or shorten and fade them within the available extent on compact stages.

## P2 — The royal mascot badges are cropped in 40 px room banners

`src/client/Banner.luau:1493`, `src/client/Banner.luau:1510`, `src/client/RoomPanel.luau:36`

The banner uses a fixed 0.35 scale and anchors both remodeled badges at 56% of row height. In a 40 px row, Noillirk Prime's idle artwork reaches roughly 17 px above the top and Astral Sovereign's reaches about 11 px above it. The banner clips those pixels, cutting both models' wings and letting Prime's artwork reach into the username column. Fit and center each idle silhouette within its 44 × 40 px badge column before drawing it.

## P2 — A closed Star Angler preview can darken the next Shop visit

`src/client/Shop.luau:474`, `src/client/Shop.luau:871`, `src/client/SkyTakeover.luau:1069`

Closing the Shop while Star Angler is climbing disconnects `RenderStepped`, then requests an animated fade through `sky.stop()`. The fade never advances while the Shop is closed. Reopening on a mascot without a takeover can show the old abyss and stars until updates finish that fade. Switching directly to an ordinary mascot has the same carryover. Use an immediate scene reset in `clearStage()` for selection changes and close. Keep the animated fade when the player switches the current preview to IDLE.

## P3 — The question frame keeps the previous mascot after a mid-round equip

`src/client/init.client.luau:1054`, `src/client/init.client.luau:1137`, `src/client/PromptFrame.luau:213`

The round's Boosts Shop also allows equipping an owned mascot. The refreshed profile swaps the model immediately, while the current question keeps the frame that was attached at prompt creation. Switching from Noillirk Prime to a starter mascot, for example, leaves the Prime border and its animation on the card until the next prompt. Refresh the frame when the equipped mascot changes. Make the replacement remove the existing `MascotFrame`, restore the default stroke, and replace or clear the animator.
