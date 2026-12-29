# Production decisions and tutorial evidence

## Pick the route by the failure you cannot afford

| Need | Method | Acceptance test |
| --- | --- | --- |
| Game fidelity | Capture a real, uncluttered frame. Check the current build, skin, pose and payoff. Hide unrelated HUD elements. For an authorized 3D solo playtest, use Left Shift + P for freecam. | A returning player recognizes the exact interaction. A screen-space game still shows its real artwork. |
| Pixel graphics | Arrange approved sprites in a low-resolution 16:9 layout. Align to whole pixels and use nearest-neighbor integer enlargement. A 320 × 180 draft scales 6× to the master. Add editable lettering separately. | At 160 pixels wide, eyes, limb gaps and the cue for the action survive. Check actual exports because the platform can resample. |
| Difficult pose | Use an authorized rig in a copied scene. Anchor hands to props, turn the face toward the consequence, check contact shadows. Start with a broad key and low fill. Add edge light only where shapes merge. | The action reads in silhouette. Hands grip, feet bear weight, and gaze lands on the intended target. |
| Rapid visual exploration | Send a self-made layout and approved asset references to the selected image tool. Assign one role to each reference. Specify camera, object count, contact, negative space, lighting, exclusions and identity locks. Restore type manually. | Compare each revision to the clean master. Reject invented controls, logos, rewards, anatomy, props and unplayable features. Avoid repeated full regeneration for a one-region fix. |

For an unfamiliar title, show the verb. For a descriptive title, reveal the twist. A solo action needs a target. Two reactions need a shared cause. A progression split needs the same camera and a visible change in capability. A first-person view should communicate the real player role. Use the smallest amount of copy that removes a specific misunderstanding.

## What the five tutorials contribute

These notes use timecoded text and automated scene reports reviewed in December 2026. Neither source is a frame-by-frame inspection or a verified analytics export. Follow the links to check the original evidence.

- [Tizzy RBLX, 5:41](https://youtu.be/az7em1IoBhA?t=341) and [13:15](https://youtu.be/az7em1IoBhA?t=795) • Preview small and enlarge the lost cue. Restart from a clean layout when edits drift. A reach surge can depress a rate, with no universal direction or weekly refresh rule. [Transcript](https://sozai.app/transcript/make-high-quality-roblox-thumbnails-ai/)
- [nqdev, 0:33](https://youtu.be/TbUPmX9HoVA?t=33) and [2:25](https://youtu.be/TbUPmX9HoVA?t=145) • Keep an approved style sheet. Separate campaign means from selected creative results. No sample threshold reveals a true CTR exactly.
- [Tap, 7:08](https://youtu.be/dgMlDAYesQw?t=428) and [10:08](https://youtu.be/dgMlDAYesQw?t=608) • Show the bakery product instead of implying a farm. Test subject, viewpoint and material separately. Avoid inferring competitors’ performance or using celebrity bait and violent impact.
- [Kingkade 3D, 3:25](https://youtu.be/71bH88kO--E?t=205) • The scene report identifies a changed prop and an unresolved hand pose. A hand supporting a box needs a new grasp for a hanging bag. Check wrist, contact and load direction on the revised image. A proposed repair earns no credit until the result is visible. The speaker discloses an affiliate relationship.
- [CallMeDogey, 2:54](https://youtu.be/Z6nOe7hIPe4?t=174) and [4:14](https://youtu.be/Z6nOe7hIPe4?t=254) • Correct an ambiguous pose and reuse real assets. The sponsored demonstration supplies no guaranteed transfer of performance. Twice the ad CTR implies twice the clicks only at equal exposure. Plays also depend on conversion.

## Review record

### Run three checks before calling a winner

1. **Scope.** A campaign rate combines multiple images. In [nqdev’s comparison](https://youtu.be/TbUPmX9HoVA?t=33), vidIQ reads 972 clicks in 17,580 impressions for the later campaign, about 5.53%. One image at 7.3% can belong to that set. Do not add an individual image to its parent campaign or take an unweighted mean of rates.
2. **Consistency.** For a shared period and filter, a total cannot be below one of its component counts. The [Tizzy dashboard scene](https://youtu.be/az7em1IoBhA?t=110) produced an automated reading with this problem. Keep the historical claim unresolved, check filters and seek the original frame. A mismatch alone says nothing about intent.
3. **Conversion.** For matched rows with nonzero denominators, plays per impression equals clicks per impression times plays per click. Plays per unit of spend also depends on impressions per unit of spend. In [CallMeDogey’s ad example](https://youtu.be/Z6nOe7hIPe4?t=12), two extracted rows differ by about 2× on CTR, 5.07× on plays per impression and 2.10× on plays per credit. Specify the question before choosing the ratio. Never treat these as universal multipliers.

### Capture evidence

For each external claim record source, linked time, actual observation, creator assertion, metric, count, comparison, uncertainty and transferable decision. Describe support as documented, self-reported, conditional, contradicted or unknown. A conflict in captions may be transcription error. Seek original frames when a number matters. A full timeline of captions is still text evidence.

Check [thumbnail setup and moderation](https://create.roblox.com/docs/production/publishing/thumbnails), [icons](https://create.roblox.com/docs/production/publishing/experience-icons), [discovery](https://create.roblox.com/docs/discovery) and [Ads Manager](https://create.roblox.com/docs/production/promotion/ads-manager) when implementation details matter. At review, Home uses 16:9 images, ideally 1920 × 1080 and under 3 MB for personalization. Keep key details above bottom metadata. Icons have a separate square composition at least 512 × 512. Home personalization uses 2–5 active choices and adapts allocation. Keep a strong baseline and materially different concepts. Avoid splitting traffic further when counts are sparse.

Log one row per surface, time period and image. For ads calculate clicks / impressions and spend / plays. For Home calculate qualified plays / Home impressions. Use unavailable for zero denominators. Inspect session quality and retention. [Roblox's clarification](https://devforum.roblox.com/t/home-thumbnail-ab-test-impressions-doubled-in-one-hour-on-oct-28-halving-qptr/4972812) distinguishes thumbnail qPTR from recommendation ranking. Recheck current labels. Never infer a ranking penalty from qPTR alone.
