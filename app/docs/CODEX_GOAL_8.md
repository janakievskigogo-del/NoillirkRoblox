# CODEX GOAL 8 — Percentile calibration, CREATE A ROOM polish, sculpted feathered wings, showpiece remodels

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house helpers
(`Screen.*`, `Ui.make`, `Theme`, `Pixel.*`, `Spectacles/Kit`). All art ORIGINAL. Smallest complete diff. Edit ONLY the
files your part owns; never revert changes you did not make. Finish by running `stylua src tests`,
`stylua --check src tests`, `selene src` and every `tests/*.spec.luau` with lune, and report results verbatim.

## Part A — percentile + CREATE A ROOM
Owns: `src/shared/Percentile.luau`, `tests/Percentile.spec.luau`, the percentile lines in `src/server/RoundService.luau`
(`results()` only), `src/client/Screens/Multiplayer.luau` (CREATE A ROOM view only), `src/client/Screens/Results.luau`
(only if the bell-curve marker needs it).

1. Today `Percentile.calculate(altitude, mean, sd)` gives 99% for a 940/1,500 Classic run. Replace the ranking basis with
   **score efficiency** `f = score / (prompts * 100)` (prompts = prompts actually played; Daily = 7; Endless and Ranked use
   prompts played too). Map `f` through piecewise-linear anchors
   `(0,10) (0.35,38) (0.55,60) (0.65,72) (0.75,82) (0.85,92) (0.93,96) (1,99)` → integer percentile clamped 1..99.
   Return the matching `z` (inverse normal CDF of percentile/100, clamped -3..3; Acklam or a bisection over the existing
   CDF is fine) so the existing cyan curve and coral `YOU` marker sit at the right spot. Keep the old altitude function
   only if something else still calls it; otherwise delete it and the now-unused `Config.Percentile` table.
2. Spec: 940/1500 → 60..72; 500/1500 → ≤38 band edge behaviour; 1200/1500 (0.8) → 82..92; 1450/1500 → 96..99;
   0 → 10; z monotonic in f.
3. CREATE A ROOM (`Multiplayer.luau`): 12 px gaps between every PROMPTS PER CLIMB button (both axes), between PUBLIC and
   PRIVATE, and between `OPEN … ROOM` and `◄ BACK TO ROOMS`; every button ≥ 44x44 and still fits at 375 px wide. Add a
   live seconds badge right of the slider: layout `[−] [track] [+] [30s]`, badge ~64x44 dark navy pill, 2 px cyan
   (`#5CE1E6`) stroke, bold cyan monospace `{seconds}s`, `TextWrapped = false` + `UITextSizeConstraint`; it updates on
   every drag move and every −/+ press (hook `setSeconds`).

## Part B1 — sculpted feathered wings (all winged mascots)
Owns: new `src/client/Spectacles/Feathers.luau`, `src/client/Spectacles/Kit.luau`, `src/client/MascotSpectacle.luau`,
and the Spectacles + Mascots files for Phoenix, GoldenEagle, Stork, Macaw, Owl, PrismOwl, Albatross, Bumblebee, Monarch,
Dragonfly. Do NOT touch SkyWhale, BoneDragon, StarAngler, NoillirkPrime, AstralSovereign (Part B2 owns those).

1. `Feathers.luau` public API (Part B2 will call it exactly like this):
   ```lua
   export type Palette = { core: Color3, mid: Color3, tip: Color3, quill: Color3, outline: Color3? }
   export type WingOptions = { span: number, rows: number?, side: number, palette: Palette, glow: number?, tattered: boolean? }
   Feathers.wing(parent: Instance, x: number, y: number, options: WingOptions) -> Wing   -- side = -1 left, 1 right
   Feathers.pose(wing: Wing, shoulder: number, wrist: number, lag: number) -> ()      -- degrees; lag 0..1 trailing
   Feathers.insect(parent, x, y, options: { side: number, length: number, width: number, color: Color3, vein: Color3, pattern: string? }) -> Wing
   ```
   A wing = shoulder pivot → arm segment → wrist pivot (two joints). Three tiers: short rounded **coverts** at the
   shoulder, medium **secondaries** along the arm, long tapered **primaries** fanning from the wrist with notched tips.
   Each feather: rounded tapered body (UICorner), multi-stop `UIGradient` core→mid→tip, a thin lighter **rachis** line
   down its length, 2–3 short barb notches, 1 px dark `UIStroke` outline (Transparency ~0.3). Overlap so it reads as
   one sculpted wing, not a fan of paddles. `pose` rotates shoulder and wrist and gives each primary a small trailing
   lag. Reduce Motion: static spread pose.
2. Replace every flat paddle / fan-blade / stick-arrow wing in the owned spectacles with `Feathers.wing` (birds,
   phoenix) or `Feathers.insect` (Bumblebee fast translucent blur pair, Monarch patterned orange-black rounded wings
   with white dots, Dragonfly 4 slim veined iridescent wings). Upstroke sweep / downstroke spread with feather lag;
   shed feathers / embers / pollen from the pool.
3. Budget in `MascotSpectacle`/`Kit`: pooled particle sprites ≤ 65 active per stage (raise the old 34/60 caps
   accordingly), no `Instance.new` in step functions, wings built once. Keep each spectacle under ~260 total instances.
4. Delete `Kit.featherWing`/`Kit.flapWing` once nothing uses them (B2 recipes still using them will be migrated by B2;
   if any B2-owned file still references them when you finish, keep them and say so).

## Part B2 — Sky Whale, Bone Dragon, Star Angler, True Noillirk (runs AFTER B1; use `Feathers.luau`)
Owns: Spectacles + Mascots files for SkyWhale, BoneDragon, StarAngler, NoillirkPrime, AstralSovereign;
`src/client/Banner.luau`; `src/client/Mascot.luau`; `src/shared/Config.luau` (add optional mascot `stageScale`).

1. Per-mascot `stageScale` in Config (SkyWhale 1.7, StarAngler 1.4, NoillirkPrime 1.3, AstralSovereign 1.3) applied by
   `Mascot.luau` to the body AND its spectacle on stage and in ascents (not in Shop cards / banners / ruler).
2. Sky Whale: ONE unified cosmic-blue body with a single wide crescent fluke (delete the second tail), grooved belly
   ridges, pectoral fin, pixel outline. Spectacle: sinusoidal swim undulation, billowing golden-white cloud wakes,
   expanding cyan-gold aurora pressure rings, starlight blowhole mist fountain, drifting motes.
3. Bone Dragon: horned skull with glowing cyan eye sockets and hinged jaw, cervical vertebrae, curved ribcage, clawed
   forelimbs, notched tail vertebrae, spiked tail tip — zero plain circles. Wings: skeletal finger bones lined with
   tattered spectral-blue soul-flame feathers (`Feathers.wing{ tattered = true }`), layered ghost-blue flames, spirit
   wisps, bone-ash embers.
4. Star Angler: pulsing supernova lantern lure swinging on its esca stalk with a wide cyan-gold light cone; large
   golden-cyan constellations behind it whose lines draw in sequentially, twinkle and slowly rotate; nebula currents
   and starlight burst ripples. Must be unmistakable at a glance.
5. Noillirk Prime: Ascended Royal Cosmic Sovereign — indigo & gold mantle, floating jeweled prismatic crown with light
   beams, starlight eyes, grand multi-layer prismatic seraphim wings (Gold #FACC15 / Magenta #EC4899 / Cyan #38BDF8
   gradients). CLIMB: counter-rotating golden astrolabe rings, multi-ribbon prismatic comet contrails, vertical aurora
   pillars, expanding starlight shockwave halos — full stage, clearly bigger than any OVER THE MOON spectacle.
6. Astral Sovereign: Celestial Star-Cloaked Archon / astral phoenix-serpent — starry nebula cloak with constellation
   brooches, halo crest, sweeping astral-nebula feathered wings full of twinkling stars, violet/cyan plumage. CLIMB:
   dimensional star-rift behind it, prismatic star bursts, twin aurora-cyan & magenta nebula ribbons spiralling up,
   orbiting mini stars/moons, nova flashes.
7. Banners for NoillirkPrime and AstralSovereign: most ornate in the game — full-bleed animated nebula, golden-prismatic
   comet waves, multi-colour twinkling starfield, ornate gold+prismatic crest border (UIStroke + corner star filigree),
   a padded `TRUE NOILLIRK` crown pill that never clips the right edge, glowing prismatic-gold username readable at
   375 px. Use the existing shared animator; honour Reduce Motion.
8. Same budget rules as B1 (≤ 65 active pooled sprites, no per-frame allocation, Reduce Motion static pose).
