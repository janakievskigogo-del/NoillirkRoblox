# Goal 11 adversarial review

## 1. High — The mascot budget omits lower-rarity bodies

**Location** `src/client/MascotSpectacle.luau:141`, `src/client/MascotSpectacle.luau:252`, `src/client/init.client.luau:559`

**Failure** The budget counts the body only for SKY HIGH and above. In a timed Monarch ascent, a Lune probe counted 279 visible `GuiObject`s in the mascot rig and its attached effects while `mascot.activeEffects()` reported 162. That exceeds the 180-object mascot cap before Party adds a winner scene or any remote auras. The shared Party budget receives the same undercount and cannot enforce its limit.

**Fix** Charge active body and attached geometry at every rarity, then give particles and launch bursts only the remaining slots. Reduce fixed geometry where necessary and verify a full Party with a lower-rarity local mascot and a separate takeover winner.

## 2. High — Party skips the arrival sequences for every reward tier

**Location** `src/client/init.client.luau:686`, `src/client/init.client.luau:1084`, `src/client/TierFx.luau:171`

**Failure** When a Party player earns Jet Stream, Sky High or True Noillirk, the arrival handler returns before `TierFx.play`. Jet Stream and Sky High lose their arrival effects. True Noillirk keeps the crown and sting but loses its prismatic arrival sequence. This happens even when Best Answer equips a mascot with no takeover recipe or its takeover has already ended.

**Fix** Route Party through the normal tier arrival handler. If its screen-wide components would overlap a running takeover, defer the sequence until the scene ends or use a compact arrival variant that preserves the tier's animation and climax. Keep the existing per-room, per-round replay guard.

## 3. Medium — Spectators see the winner's scene centered on their own mascot

**Location** `src/client/init.client.luau:541`, `src/client/MascotSpectacle.luau:25`, `src/client/SkyTakeover.luau:1012`

**Failure** The winning ID gates the optional beat and impact data, but every client passes the local `mascotLayer` body position to `sky.play`. If a Void Core player wins, a spectator using Capybara sees the event horizon and plasma beam centered on Capybara. If Tung-Tung wins, the spectator sees props collide at a fallback offset from their own mascot without Tung-Tung's bat at the contact point.

**Fix** Supply a winner-specific presentation anchor to the scene. Use the local rig's body and impact handles when it belongs to the winner. Give spectator playback a dedicated winner anchor with matching contact geometry and server-clock timing.

## 4. Medium — The Best Answer pill hides the Moon Gate arrival

**Location** `src/client/init.client.luau:903`, `src/client/init.client.luau:944`, `src/client/World/init.luau:94`, `src/client/World/init.luau:259`

**Failure** The pill replaces the world band for the entire Party reveal. The Moon Gate label and its 2.5-second arrival burst both live under that band, so a player crossing the summit while the pill is visible misses the celebration. A scene-free winner triggers the same suppression.

**Fix** Give the pill and band separate safe-area rows and reserve their combined height in the reveal layout. Keep the summit sparks with the visible Moon Gate banner.

## 5. Medium — Leaving mid-ascent leaves flight effects running

**Location** `src/client/init.client.luau:426`, `src/client/init.client.luau:722`, `src/client/init.client.luau:763`, `src/client/World/init.luau:226`

**Failure** Press Leave mid-ascent. `goHome` clears the prompt and stops the winner scene, but the world's scheduled climb continues while the client waits for the Home packet. Clearing `ascentAt` makes the mascot fall back to the still-positive world climb intensity. Attached effects such as Bone Dragon's breath can keep drawing after the HUD is gone, and clearing the takeover uncovers the active air-rush layer.

**Fix** Cancel the world's scheduled ascent and explicitly reset the mascot's flight state and particles during local leave. Leave the Home packet to reconcile altitude and balloon state.

## 6. Low — Shop preview teardown retains the old mascot flight

**Location** `src/client/Shop.luau:465`, `src/client/Shop.luau:865`, `src/client/Shop.luau:995`, `src/client/MascotSpectacle.luau:205`, `src/client/MascotSpectacle.luau:359`

**Failure** Close Shop during CLIMB and the preview rig remains under the hidden Shop holder. Switching to an emote destroys the rig's instances directly, but the live `showcase` key still holds the old flight record, which retains the destroyed body and effect references. A Lune probe reproduced the stale record by destroying the preview children and then querying `MascotSpectacle.cycles` for the old mascot.

**Fix** Give the mascot controller a teardown method that calls `spectacle.destroy()` before destroying its GUI. Use it when changing preview types, closing Shop and destroying the Shop holder. The bounded takeover pool can be reused independently.

## Verification

All nine existing Lune specs passed. `selene src` reported zero errors, warnings and parse errors. The budget and preview registry findings also reproduced with read-only Lune probes. Rendering, placement and arrival behavior were reviewed from source without a live Studio playtest.
