# Noillirk Goal 16 review findings

## P1 — Astral Sovereign’s IDLE silhouette still fails A4

`src/client/Mascots/AstralSovereign.luau:52`, `src/client/Mascots/AstralSovereign.luau:115`, `src/client/Mascots/AstralSovereign.luau:294`, `src/client/Mascots/AstralSovereign.luau:389`

In `ref16_9_boss_preview.png`, a broad horizontal purple trunk and a magenta belly stripe lead into a separate pink breast. One gold talon reads clearly, the hind paws barely clear the body, and the dark folded wing appears to sit apart from the shoulder. Both talon meshes exist. The short legs emerge from under the torso too late to read as four supporting limbs. The IDLE spec checks the wing angle and the presence of animated joints, so it passes with this silhouette.

- Narrow and arch the waist immediately behind the ribs. Replace the long 10.5-cell waist ellipse with a shorter transition that curves into a taller, rounded lion haunch. Carry the deep eagle breast down and back into that taper. Merge the neck and breast with stepped cream-pink feather tips and shaded underside feathers. Break up the magenta underbelly band and keep the small star highlights.
- Put the near eagle upper leg on the front shoulder and leave its scaled shank fully visible below the breast. Stagger the far leg rearward into the space under the waist and leave a clear gap between the two sets of toes. Give both feet gold talons, with a darker gold ramp on the far side. Seat the hind thighs in the haunch, draw the backward hock and forward descent into each paw, and offset the farther paw so both outlines read. Aim for exposed legs around 40% of the standing height from crown to paws, excluding the halo and wings.
- Seat the folded wing root over the upper breast and shoulder, and fan the feather tips rearward over the back and haunch. Taper the tail from the rump into an upward curve and keep its contrasting comet tuft. Reuse the existing limb pivots for CLIMB and remeasure both royal bounds for the revised silhouette before checking the desktop and 375 px Shop stage and the 44 × 40 badge.

## P2 — Prime wave crests can pop in and out through the cloud sea

`src/client/SkyTakeover.luau:705`, `src/client/SkyTakeover.luau:724`, `src/client/Spectacles/Kit.luau:477`, `src/client/Spectacles/Kit.luau:497`

The wave’s top comes to rest at `0.81 * h` at both ends of the cycle. The sea still has transparent gaps there and first covers the full width at `0.832 * h`. A 375 × 650 stage probe using the scene spec’s seeded RNG found exposed crest pixels around `(89, 537)` at age 2.999 s, just before the slot hides. At some respawns the same gaps expose the crest on the first visible frame. Keep the raised position and timing, and send the crest below the first fully opaque sea row at zero rise. With the current sea stencil, adding `0.03 * h` to the submerged travel clears that row. Assert full occlusion at both ends of the cycle while preserving the pooled slots and the 0.5–3 s respawn delay.

## Verification

- All 19 Lune specs passed. `selene src` reported zero errors, warnings, and parse errors. The changed paths built and ran in the offline harness, and packed scanlines stayed within 20 gradient keys.
- Prime’s rigid wings stayed attached in the sampled CLIMB poses, and the travelling wave moved and rotated the head through the final spine slice and fluke. The existing tail geometry fit the tested showcase bounds, desktop and 375 px Shop stages, and 44 × 40 badges in their applicable poses.
- Prime kept the dark `#090D26` backdrop, 15 stars, the scalloped sea, and three reused wave slots with two static waves in Reduce Motion. Astral used a transparent base, two translucent nebula layers, and 10 twinkling stars.
- Peak sampled mascot counts were 240 for Prime and 237 for Astral with spectacle. Scene counts were 86 and 77 respectively, within the 90-object cap. The shared spectacle pool bounds particle GUI usage by both the remaining mascot budget and 65.
- Shop close and mascot selection both reset the scene and release the stage geometry. The offline teardown checks confirmed scene and rig release.
