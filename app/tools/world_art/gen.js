// Builds Noillirk's layered pixel-art world:
//   node tools/world_art/gen.js            -> assets/world/atlas*.png, previews, SceneArt.luau
// The LAYOUT below is the single source of truth: the preview renderer here and the runtime
// (src/client/World/Scenery.luau, via the generated SceneArt.luau) both interpret it the same way.
//
// Coordinates are art pixels. c = camera height in art pixels (track pixels / TRACK_PER_ART).
// A layer bottom sits at screen y = anchor + c * f - o, where anchor = mascot line + GROUND.
"use strict";
const fs = require("fs");
const zlib = require("zlib");
const path = require("path");
const A = require("./art");
const Lobby = require("./lobby");
const Village = require("./village");
const Mountains = require("./mountains");
const Forest = require("./forest");
const ValeSky = require("./valesky");
const Massif = require("./massif");
const Valley = require("./valley");
const SkyClouds = require("./skyclouds");
const SkyLife = require("./skylife");
const { Img, hex, pick } = require("./raster");

const APP = path.join(__dirname, "..", "..");
const OUT = path.join(APP, "assets", "world");
const LUAU = path.join(APP, "src", "client", "World", "SceneArt.luau");
fs.mkdirSync(OUT, { recursive: true });

const TRACK_PER_ART = 4;
const GROUND = 22;

// ---------- sprites ----------
const sprites = {};
const meta = {};
const add = (name, img) => {
	if (sprites[name]) throw new Error(`sprite ${name} is added twice`);
	sprites[name] = img;
};

// Retired 0 m paintings keep their slots so atlas1/atlas2 (uploaded) stay byte-identical; the
// "_v1" sprites are packed but never emitted. The Fernhollow lobby art lives in atlas3 below.
add("pond_v1", A.pondScene());
add("farBase", A.bushBase(160, 40, A.P.farLeaf, 11));
add("farTrunks_v1", A.forestTrunks(160, 150, A.P.farTrunk, 7, 5, 11, 21, false));
add("farTop", A.crowns(160, 70, A.P.farLeaf, 31, { rmin: 9, rmax: 16, top: 0.3, spread: 0.4 }));
add("midBase", A.bushBase(200, 40, A.P.midLeaf, 41));
add("midTrunks_v1", A.forestTrunks(200, 250, A.P.midTrunk, 5, 10, 18, 51, true));
add("midTop", A.crowns(200, 90, A.P.midLeaf, 61, { rmin: 12, rmax: 22, top: 0.25, spread: 0.45 }));
add("rootL_v1", A.redwoodRoot(90, 100));
add("shaftL_v1", A.redwoodShaft(60, 370));
add("leavesL", A.redwoodLeaves(150, 120));
add("rootR_v1", sprites.rootL_v1.mirror());
add("shaftR_v1", sprites.shaftL_v1.mirror());
add("leavesR", sprites.leavesL.mirror());
add("canopy", A.canopy(320, 180));
add("hillsFar", A.hillsFar(320, 80));
{
	const t = A.terraces();
	add("terraces_v1", t.img);
}
{
	const r = A.ridge();
	add("ridge_v1", r.img);
}
add("blades_v1", A.windmillBlades(40));
add("train_v1", A.train());
add("cloudA", A.cumulus(128, 56, 1));
add("cloudB", A.cumulus(96, 44, 2));
add("cloudC", A.cumulus(72, 34, 3));
add("mountains", A.mountains(480, 180));
add("bankBack", A.cloudBank(320, 80, 7, -0.12));
add("bankFront", A.cloudBank(320, 90, 9, 0.05));
add("stars", A.starTile(192, 101, 150, 9));
add("starsNear", A.starTile(160, 202, 40, 7));
add("auroraA", A.aurora(360, 110, 1.3));
add("auroraB", A.aurora(300, 90, 4.1));
add("planet", A.planet());
add("moon", A.moon());
add("earth", A.earth(640, 130));
meta.pondGround = A.POND.GL;
// ---------- Fernhollow lobby (atlas3) ----------
const BASE_SPRITES = new Set(Object.keys(sprites));
add("pond", Lobby.glade());
add("shaftL", Lobby.barkShaft(96, 370));
add("rootL", Lobby.rootLeft(150, 112, 370));
add("boughL", Lobby.bough(150, 104));
add("shaftR", sprites.shaftL.mirror());
add("rootR", Lobby.rootRight(150, 112, 370));
add("boughR", sprites.boughL.mirror());
add("mist", Lobby.mist(400, 160));
// Soft golden-cream beams (12-16 % peak opacity) that shimmer slowly out of step.
add("sunbeamA", Lobby.sunbeams(400, 210, [[141, 14, 0.15], [321, 20, 0.14], [250, 6, 0.12]]));
add("sunbeamB", Lobby.sunbeams(400, 210, [[196, 10, 0.14], [376, 13, 0.16], [92, 8, 0.12]]));
meta.pondRipple = Lobby.POND_RIPPLE;
// ---------- Quilted Vale village (atlas4) ----------
const LOBBY_SPRITES = new Set(Object.keys(sprites).filter((n) => !BASE_SPRITES.has(n)));
{
	const v = Village.vale();
	add("vale", v.img);
	const r = Village.sideRidges();
	add("sideRidges", r.img);
	const l = Village.ledges();
	add("ledges", l.img);
	add("valeBeams", Village.valeBeams(400, 170));
	add("blades", A.windmillBlades(18));
	add("train", Village.smallTrain());
	// Animated children: windmill sails at hubs, chimney smoke, and the train on the rail row.
	meta.hubs = { sideRidges: r.hubs };
	meta.smoke = { ledges: l.chimneys };
	meta.rail = { vale: v.rail };
}
// ---------- Cloudharbor -> Frostspire mountains and sunset cloud sea (atlas5) ----------
const VILLAGE_SPRITES = new Set(Object.keys(sprites).filter((n) => !BASE_SPRITES.has(n) && !LOBBY_SPRITES.has(n)));
add("peaks", Mountains.peaks());
add("farPeaks", Mountains.farPeaks(240, 40));
add("seaFar", Mountains.seaFar());
add("seaMid", Mountains.seaMid());
add("seaNear", Mountains.seaNear());
add("mtBeams", Mountains.mtBeams(400, 170));
// ---------- Timber Hall / Leafcrown towering forest (atlas6) ----------
const MOUNTAIN_SPRITES = new Set(Object.keys(sprites).filter((n) => !BASE_SPRITES.has(n) && !LOBBY_SPRITES.has(n) && !VILLAGE_SPRITES.has(n)));
add("deepWoods", Forest.deepWoods(400, 340));
add("farTrunks", Forest.farTrees());
add("midTrunks", Forest.midTrees());
add("sideBoughL", Forest.sideBough());
add("sideBoughR", sprites.sideBoughL.mirror());
// Faint golden beams slanting through the trunks all the way up the climb.
{
	const hem = Forest.canopyHem(sprites.canopy, A.P);
	add("canopyHemTop", hem.top);
	add("canopyHemBottom", hem.bottom);
}
add("climbBeams", Lobby.sunbeams(400, 230, [[70, 12, 0.1], [170, 20, 0.13], [262, 14, 0.11], [372, 22, 0.13]]));
// ---------- Quilted Vale horizon, valley sky life and the vale's treetop hem (also atlas6) ----------
add("valeFringe", ValeSky.valeFringe(400, 64));
add("valeHills", ValeSky.valeHills(400, 44));
add("cumulusBand", ValeSky.cumulusBand(400, 64));
add("skyGlow", ValeSky.skyGlow(64, 60, 0.7));
add("puffA", ValeSky.puff(110, 44, 6601));
add("puffB", ValeSky.puff(84, 36, 6602));
add("puffC", ValeSky.puff(64, 28, 6603));
add("balloonA", ValeSky.balloon(["#9E2F2A", "#C8463A", "#E66A4E", "#F59A72"], ["#C9A86A", "#E2C88C", "#F3E2B4", "#FFF5DA"], 6701));
add("balloonB", ValeSky.balloon(["#246A78", "#2F8C96", "#48ADB0", "#7ACCC6"], ["#C98A2A", "#E6AE44", "#F5CF6E", "#FFE9A6"], 6702));
// ---------- Mountain massif, stepped cliffs, alpine pines and the three-tone cloud sea (atlas7) ----------
// atlas5's older mountain art stays packed (that atlas is uploaded) but is no longer laid out. atlas7 (never
// uploaded) is repainted from tools/world_art/massif.js; sunset.js stays as it is, because the valley's
// clouds in atlas8 (uploaded) are drawn with its cumulus painter.
const BEFORE_SUNSET = new Set(Object.keys(sprites));
add("farRange", Massif.farRange());
add("cloudFloor", Massif.seaFar());
add("massif", Massif.massif());
add("cloudSea", Massif.seaMid());
add("cliffsBack", Massif.cliffsBack());
add("cliffsFront", Massif.cliffsFront());
const SUNSET_SPRITES = new Set(Object.keys(sprites).filter((n) => !BEFORE_SUNSET.has(n)));
// ---------- Sunlit Windmill & Waterfall Valley (atlas8) ----------
// Replaces the Quilted Vale village picture (atlas4 stays packed, unchanged, but is no longer laid out).
// One ground plane plus two pixel-frame loops pinned to it: the windmills' sails and the falling water.
const BEFORE_VALLEY = new Set(Object.keys(sprites));
{
	const v = Valley.valley();
	add("valley", v.img);
	add("valleySails", Valley.sails());
	add("valleyFalls", Valley.falls());
	add("valleyBeams", Valley.valleyBeams(400, 200, 0));
	add("valleyBeamsB", Valley.valleyBeams(400, 200, 1));
	meta.water = { valley: Valley.waterMeta(v.img) };
	meta.treeline = { valley: Valley.TREELINE }; // art rows from the valley's bottom edge up to its treetops
	// The valley's living sky (drawn by Scenery): striped balloons, a red biplane, diamond kites, bird flocks.
	add("balloonCoral", SkyLife.balloon([["#8E2A2A", "#D2463A", "#F2785A", "#FFB08A"], ["#B8601C", "#E8902C", "#FFC04E", "#FFE08A"], ["#1E6A7A", "#2E9AA8", "#56C8C8", "#9AE8DC"], ["#2E4A9A", "#4A72C8", "#78A4E8", "#B4D2FF"]], 19, 26, 1));
	add("balloonViolet", SkyLife.balloon([["#3E2470", "#6040A0", "#8A68C8", "#B8A0E8"], ["#9A6A14", "#D09A24", "#F2C450", "#FFE69A"]], 15, 21, 2));
	add("balloonPastel", SkyLife.balloon([["#B06A8A", "#E296B4", "#FBC2D6", "#FFE6EE"], ["#5E9A80", "#88C8A8", "#B4E8CC", "#E2FFF0"], ["#7A70B0", "#A49AD8", "#C8C2F0", "#EEEAFF"], ["#B8A060", "#E2CC88", "#F8E8B4", "#FFF8E2"]], 12, 17, 3));
	add("biplane", SkyLife.biplane());
	add("kiteCoral", SkyLife.kite(["#9A2A3A", "#D24A5A", "#F2788A", "#FFB2BA"], ["#A8302A", "#E0563A", "#FF8A5A", "#FFC29A"]));
	add("kiteCyan", SkyLife.kite(["#1A6A7A", "#2A9AB0", "#56CAD8", "#A0EEF2"], ["#B05A14", "#E08A2A", "#FFB450", "#FFDA90"]));
	add("kiteGold", SkyLife.kite(["#9A7414", "#D2A424", "#F6D050", "#FFF09A"], ["#A8501A", "#D87A2A", "#F6A848", "#FFD08A"]));
	add("skyBird", SkyLife.bird());
	// More of the upper valley sky (~450 - 960 m): two near (larger) and two far (smaller) striped balloons,
	// and a smaller far bird for the distant flocks.
	add("balloonEmerald", SkyLife.balloon([["#0E5A3A", "#1E8A52", "#3CB86A", "#86E098"], ["#9A6A10", "#D29A1E", "#F6C640", "#FFE88A"], ["#0E5A3A", "#1E8A52", "#3CB86A", "#86E098"], ["#9A6A10", "#D29A1E", "#F6C640", "#FFE88A"]], 18, 24, 4));
	add("balloonCrimson", SkyLife.balloon([["#7A1222", "#B82234", "#E84A56", "#FF8C90"], ["#A8A4B0", "#D6D2DC", "#F2F0F6", "#FFFFFF"], ["#7A1222", "#B82234", "#E84A56", "#FF8C90"], ["#A8A4B0", "#D6D2DC", "#F2F0F6", "#FFFFFF"]], 17, 23, 5));
	add("balloonAmber", SkyLife.balloon([["#3E2470", "#5E3C9C", "#8664C4", "#B49AE4"], ["#A0620E", "#D88E1E", "#F6B648", "#FFDC8E"], ["#A89878", "#D6C8A8", "#F2E8D0", "#FFFBEE"]], 11, 15, 6));
	add("balloonSunrise", SkyLife.balloon([["#8E2A2A", "#D2463A", "#F2785A", "#FFB08A"], ["#A2780E", "#D8A824", "#F6D050", "#FFF09A"], ["#1E6A7A", "#2E9AA8", "#56C8C8", "#9AE8DC"]], 10, 14, 7));
	add("skyBirdFar", SkyLife.birdFar());
	// The climb out of the valley (~650 - 1,050 m): a few wisps, then scattered cumulus. (cloudRibbon stays
	// packed so the uploaded atlas8 keeps its pixels, but it is no longer laid out.)
	add("wispA", SkyClouds.wisp(7701));
	add("wispB", SkyClouds.wisp(7702));
	add("wispC", SkyClouds.wisp(7703));
	add("cumulusA", SkyClouds.cumulus(84, 28, 7711));
	add("cumulusB", SkyClouds.cumulus(70, 24, 7712));
	add("cumulusC", SkyClouds.cumulus(96, 32, 7713));
	add("cloudRibbon", SkyClouds.ribbon());
	const S = Valley.SAIL_R * 2 + 3;
	meta.loops = {
		valley: [
			...v.hubs.map((h, i) => ({ name: "WindmillSails", sprite: "valleySails", frames: Valley.SAIL_FRAMES, fps: 6, phase: i * 5, x: h.x, y: h.y, ax: 0.5, ay: 0.5, size: S })),
			{ name: "Waterfall", sprite: "valleyFalls", frames: Valley.FALL_FRAMES, fps: 9, phase: 0, x: v.fall.x, y: v.fall.y, ax: 0, ay: 0 },
		],
	};
}
const VALLEY_SPRITES = new Set(Object.keys(sprites).filter((n) => !BEFORE_VALLEY.has(n)));

// ---------- layout ----------
// f: parallax; o: art px of the sprite bottom above the anchor when c = 0; ax: horizontal anchor
// (0 left, 0.5 centre, 1 right) with x offset; tile: repeat across the width; show: [in0, in1,
// out0, out1] camera range for fading; tint: colour track; z: draw order.
const L = [];
const layer = (sprite, f, o, opts = {}) => L.push({ sprite, f, o, ax: 0.5, x: 0, z: 1, ...opts });
// Forest (0 – 450 m): three receding rows of towering trees, 400 px wide and centred (k keeps every
// view <= 400 art px wide). Their trunks rise far above the screen, so the lobby shows their feet and
// the climb passes their branches; an opaque misty backdrop replaces the bare sky. All three fade out
// behind the opaque vale and leave through the canopy's lower gaps by c 530, before the vale's skyline (and
// the sky above it) comes into view at ~350 m.
layer("deepWoods", 0.28, -60, { z: 1.8, show: [-2, -1, 460, 530] });
layer("farTrunks", 0.45, 0, { z: 2, show: [-2, -1, 460, 530] });
layer("midTrunks", 0.7, 0, { z: 3, show: [-2, -1, 460, 530] });
layer("climbBeams", 0.03, -75, { z: 3.6, sway: 1.4, show: [40, 110, 380, 450] });
// Pastel mint/sage mist lightens the clearing behind the title and pet (between the far and mid rows,
// so the near trees stay rich while the deeper ones dissolve); it lifts as the climb begins.
layer("mist", 0.7, -6, { z: 2.5, show: [-2, -1, 60, 120] });
// Quilted Vale horizon (behind the vale's hazy skyline): a warm cream glow, a bank of rounded cumulus with
// cream highlights and lavender-grey shadows, and soft rolling far hills. Their bottoms always stay tucked
// behind the next layer, so no edge, spike or dithered cut-out ever shows against the sky.
// The climb out of the valley builds up gradually: two or three small wisps high in the sky, then
// scattered cumulus at two depths. Then, from 750 m (c 743) to 1,150 m (c 886), the mountain world's
// three-tone cloud sea rolls in: its "deck" planes (the cloud sea and the stepped cliffs, flagged with deck =
// their first painted row) rise from just below the screen's bottom edge over the valley while the valley
// sinks beneath them, and the far range, the massif and the sunset sky fade in behind the valley's own
// skyline (their world "mb" draws behind the valley, the deck's world "m" in front of it). The far planes
// fade in as ONE group: they are drawn opaque under a veil painted exactly like the sky behind them (so no
// far plane ever shows through another while half faded). The veil lifts from the top of the screen down
// over veil = [from, to]: a clear line sweeps down with a haze band (haze, of the screen height) under it, so
// the summits emerge first and the lower slopes stay hazy until the rising deck has covered the valley's
// skyline bank. The sunset sky fades in over glow. No seam, no ribbon: the valley is wholly under the cloud
// deck from ~1,000 m (the spec checks every aspect), so its planes end there unseen at VILLAGE_OUT.
const DECK = { from: 743, to: 886, veil: [743, 886], haze: 0.35, glow: [743, 850] };
const VILLAGE_OUT = 870;
const VALE_SKY = [470, 540, DECK.from, 780];
// (Lowered for the valley's taller skyline: their flat bottoms stay behind its opaque cloud bank to c 840.)
layer("skyGlow", 0.6, 418, { tile: true, z: 4.4, show: VALE_SKY });
// The big horizon band thins away over ~810 - 880 m, so the climb above the valley opens into clear sky
// with scattered clouds (never a wall of cloud) before the ribbon arrives.
layer("cumulusBand", 0.5, 334, { tile: true, z: 4.5, drift: 0.8, tint: "cloud", show: [470, 540, 770, 805] });
// Dense foliage continues under the valley's bottom edge (hidden behind the treetops, moving with the
// vale) so gaps between the canopy crowns show deeper leaves, never sky or a hard seam.
// The vale and its ridges are opaque from the moment they slide in at the top (hidden behind the canopy),
// so they never ghost over the trunks; a treetop hem rides on the vale's bottom edge (and covers the ridges'
// bottom edge), so rising out of the canopy shows rounded crowns in front of the river, never a cut line.
layer("canopyCore", 0.7, 288, { tile: true, z: 4.9, tint: "crown", show: [300, 380, 780, 850] });
// The Sunlit Windmill & Waterfall Valley: ONE ground plane (mountains, terraces, both windmills, the
// waterfall cliff, river and foreground trees share one parallax), its bottom edge exactly where the old
// vale's was, so Leafcrown's hems and canopy rows stitch over it unchanged.
layer("valley", 0.7, 332, { z: 5, tint: "valley", show: [-2, -1, VILLAGE_OUT, VILLAGE_OUT + 1] });
layer("valeFringe", 0.7, 300, { tile: true, z: 5.6, tint: "crown" });
// (The hot-air balloons, biplane, kites and bird flocks are Scenery's living valley sky, not planes.)
// The same treetop hem at Leafcrown's upper-canopy parallax (seen through the crown gaps over the valley's foot).
layer("valeFringe", 0.85, 383, { tile: true, x: 90, z: 6.55, tint: "crown" });
// Diagonal golden sunbeams from the upper left, locked to the valley (same parallax and bottom edge) so
// they always fall across the windmills, the waterfall cliff and the river; two sets shimmer out of step.
layer("valleyBeams", 0.7, 332, { z: 6.8, sway: 1.7, show: [440, 520, VILLAGE_OUT, VILLAGE_OUT + 1] });
layer("valleyBeamsB", 0.7, 332, { z: 6.81, sway: 4.1, show: [440, 520, VILLAGE_OUT, VILLAGE_OUT + 1] });
// Leafcrown's tall upper treetops: a second canopy row at the ledges' parallax, so its scalloped crowns
// stay just above the cottage ledges' lower edge and the vale's bottom (no seam) until both leave the
// screen at ~480 m; the main canopy below climbs at the forest's speed.
layer("canopy", 0.85, 291, { tile: true, x: 160, z: 6.9, tint: "crown" });
layer("canopy", 1, 330, { tile: true, z: 7, tint: "crown" });
// Hems over each canopy row's ruled core edges for as long as the rows are on screen.
for (const [f, o, x, z] of [[0.85, 291, 160, 6.91], [1, 330, 0, 7.01]]) {
	const H = Forest.HEM;
	layer("canopyHemTop", f, o + (180 - H.top.y0 - H.top.h), { tile: true, x, z, tint: "crown" });
	layer("canopyHemBottom", f, o + (180 - H.bottom.y0 - H.bottom.h), { tile: true, x, z, tint: "crown" });
}
layer("pond", 1, -(A.POND.h - A.POND.GL), { z: 8 });
// Diagonal sunbeams over the glade, shimmering slowly out of step (sway modulates alpha).
layer("sunbeamA", 0.85, -40, { z: 8.5, sway: 1, show: [-2, -1, 50, 90] });
layer("sunbeamB", 0.85, -40, { z: 8.5, sway: 2.6, show: [-2, -1, 50, 90] });
// Foreground redwoods frame both edges.
layer("rootL", 1.25, -82, { ax: 0, x: -14, z: 20 });
layer("shaftL", 1.25, 30, { ax: 0, x: -14, z: 20 });
layer("trunkTopL", 1.25, 400, { ax: 0, x: -14, z: 20 });
layer("leavesL", 1.25, 372, { ax: 0, x: -40, z: 21 });
layer("boughL", 1.25, 40, { ax: 0, x: -14, z: 21 });
layer("rootR", 1.25, -82, { ax: 1, x: 14, z: 20 });
layer("shaftR", 1.25, 30, { ax: 1, x: 14, z: 20 });
layer("trunkTopR", 1.25, 400, { ax: 1, x: 14, z: 20 });
layer("leavesR", 1.25, 372, { ax: 1, x: 40, z: 21 });
layer("boughR", 1.25, 40, { ax: 1, x: 14, z: 21 });
// Open boughs reaching in from the framing trunks at staggered heights up the climb (sides only).
layer("sideBoughL", 1.25, 165, { ax: 0, x: 40, z: 20.5, show: [-2, -1, 420, 468] });
layer("sideBoughR", 1.25, 222, { ax: 1, x: -40, z: 20.5, show: [-2, -1, 420, 468] });
layer("sideBoughL", 1.25, 286, { ax: 0, x: 40, z: 20.5, show: [-2, -1, 420, 468] });
layer("sideBoughR", 1.25, 338, { ax: 1, x: -40, z: 20.5, show: [-2, -1, 420, 468] });
// Cloud build-up over the valley (desktop centre heights noted; o = 108 + c * f - bottom):
// Stage A (~610 - 780 m): three small far wisps drift in high (behind the valley's skyline, f 0.55).
for (const [sprite, o, xs, drift] of [["wispA", 480, -0.27, 0.6], ["wispB", 497, 0.29, 0.4], ["wispC", 519, 0.03, 0.5]])
	layer(sprite, 0.55, o, { z: 4.62, xs, drift, tint: "cloud", show: [560, 600, 852, VILLAGE_OUT] });
// Stage B (~745 - 950 m): medium cumulus at two depths: far ones behind the valley's skyline (f 0.6), near
// ones in front of it (f 1.35) sweeping down over the fields, entering one by one with open sky between.
for (const [sprite, f, o, xs, drift, z] of [
	["cumulusA", 0.6, 552, -0.05, 1.0, 4.64],
	["cumulusB", 0.6, 564, 0.34, 0.8, 4.64],
	["cumulusC", 1.35, 1128, -0.33, 1.8, 6.86],
	["cumulusA", 1.35, 1165, 0.22, 1.5, 6.86],
	["cumulusB", 1.35, 1205, -0.1, 2.0, 6.86],
])
	layer(sprite, f, o, { z, xs, drift, tint: "cloud", show: [600, 640, 852, VILLAGE_OUT] });
// Cloudharbor -> Frostspire (1,050 - 8,000 m): a left-anchored snow massif over a three-tone sunset cloud
// sea that opens on the right into a cloud valley toward hazy horizon peaks, with two stepped cliff tiers
// (pines on their snow shelves, mist at their feet) rising out of the sea in front of it. Every plane has
// its own depth speed, far to near: horizon 0.02, far floor 0.025, massif 0.045, middle sea 0.06, far
// cliffs 0.3, near cliffs and foreground billows 0.45. The far planes barely move, so the massif sinks
// slowly toward the floor as the climb rises to 8,000 m; the cliffs drop away below the screen between
// ~1,100 m and ~2,600 m. The art is composed for the camera at ~1,200 m (c 895) and every plane's bottom
// edge stays below the screen (or behind a nearer plane) on every aspect: gen.js checks it below.
// The far planes clear from under the veil over 750 - 980 m behind the valley; the deck planes rise into place.
const MOUNTAIN_SHOW = [DECK.from - 1, DECK.from, 1680, 1800];
const firstRow = (img) => {
	for (let y = 0; y < img.h; y++) for (let x = 0; x < img.w; x++) if (img.alpha(x, y) > 0) return y;
	return img.h;
};
layer("farRange", 0.02, 21.4, { ax: 1, z: 3.6, tint: "dusk", show: MOUNTAIN_SHOW, world: "mb" });
layer("cloudFloor", 0.025, -20.1, { tile: true, drift: 0.4, z: 3.7, tint: "dusk", show: MOUNTAIN_SHOW, world: "mb" });
layer("massif", 0.045, -12.2, { ax: 0, z: 3.8, tint: "dusk", show: MOUNTAIN_SHOW, world: "mb" });
layer("cloudSea", 0.06, -45, { ax: 0, z: 3.9, tint: "dusk", show: MOUNTAIN_SHOW, deck: firstRow(sprites.cloudSea) });
// The cliffs slide down out of view by ~2,800 m; their last pine tips fade into the haze on the way so
// nothing lingers along the bottom edge. (z 4.0 is left free for Scenery's airliner lane: the white
// airliners cruise in front of the cloud sea and behind both cliff tiers.)
const CLIFF_SHOW = [DECK.from - 1, DECK.from, 1060, 1110];
layer("cliffsBack", 0.3, 153, { ax: 0, z: 4.1, tint: "dusk", show: CLIFF_SHOW, deck: firstRow(sprites.cliffsBack) });
layer("cliffsFront", 0.45, 276, { ax: 0, z: 4.2, tint: "dusk", show: CLIFF_SHOW, deck: firstRow(sprites.cliffsFront) });
// Space (8,000 m +)
layer("stars", 0.03, 0, { special: "stars", z: 0.5, show: [1380, 1900, 1e9, 1e9] });
layer("starsNear", 0.07, 0, { special: "stars", z: 0.6, show: [1550, 2000, 1e9, 1e9] });
layer("auroraA", 0.1, 0, { z: 0.7, xs: -0.16, y: 0.02, special: "sky", sway: 1, show: [1850, 2200, 1e9, 1e9] });
layer("auroraB", 0.08, 0, { z: 0.7, xs: 0.27, y: 0.14, special: "sky", sway: 2, show: [2000, 2400, 1e9, 1e9] });
layer("moon", 0.05, 0, { z: 1.1, xs: 0.2, special: "sky", y: 0.18, show: [1700, 2000, 1e9, 1e9] });
layer("planet", 0.05, 0, { z: 1.1, xs: 0.31, special: "sky", y: 0.16, show: [1800, 2150, 1e9, 1e9] });
layer("earth", 0, 0, { z: 1, special: "earth", show: [1750, 1800, 1e9, 1e9] });

{
	const MOUNTAIN = new Set(["cloudSea", "cliffsBack", "cliffsFront"]);
	const SHARED = new Set(["stars", "starsNear", "auroraA", "auroraB", "moon", "planet", "earth"]);
	for (const e of L) if (!SHARED.has(e.sprite) && !e.world) e.world = MOUNTAIN.has(e.sprite) ? "m" : "v";
}
// Sky gradient keyframes { c, top, bottom } and tint tracks { c, colour }.
const EARTH = { sink: 52, rise: 2300, riseRate: 0.35, drift: 2800, driftRate: 0.008 };
const SKY_RISE = 2400;
// A full-screen sunset gradient laid over the base sky through the mountain zone: deep twilight indigo-violet
// overhead, dusty rose-mauve, a luminous peach-gold horizon glow. It holds to ~4,500 m (c 1298), cools
// through upper Frostspire and reaches crisp twilight indigo-blue at ~7,700 m, matching the base sky it then
// fades into before Stormreach (8,000 m, c 1780). keys: { c, stops }, every set with the same positions.
const SUNSET = {
	show: [DECK.glow[0], DECK.glow[1], 1730, 1775],
	keys: [[1298, Massif.skySet("warm")], [1560, Massif.skySet("dusk")], [1750, Massif.skySet("twilight")]],
};
const SKY = [
	[0, "#2F7C74", "#9ED7BE"],
	[260, "#3F93A6", "#BEE9DA"],
	[420, "#5BA8DE", "#CBEDEE"],
	[640, "#78B2E4", "#FBE6C4"],
	[860, "#6A6FBF", "#F7BE8E"],
	[1150, "#4E5AA8", "#E9A985"],
	[1450, "#2E3A84", "#9B87B8"],
	[1720, "#1A1F5C", "#4C5BA4"],
	[2000, "#100D35", "#2C2C78"],
	[2600, "#0B0A2A", "#22205E"],
	[7300, "#07061A", "#1B1848"],
];
const TINTS = {
	// Mint forest haze on the valley while it is still low in the canopy, warming to full sunlit colour by
	// ~250 m (c 500), then the evening warmth toward the mountains.
	valley: [[0, "#E3F2E9"], [400, "#E3F2E9"], [500, "#FFFFFF"], [560, "#FFFFFF"], [760, "#FFE6C8"], [900, "#F4C9A6"]],
	// Leafcrown's treetops warm from cool forest green to sunlit valley green over the same band.
	crown: [[0, "#FFFFFF"], [400, "#FFFFFF"], [500, "#FFF6DE"]],
	peaks: [[0, "#FFE0C4"], [900, "#FFE0C4"], [1150, "#F2E4F4"], [1450, "#B9C2EE"], [1750, "#6E7BC4"]],
	bank: [[0, "#FFE2C2"], [900, "#FFD9B8"], [1150, "#F8E8F0"], [1450, "#B7BDE8"], [1750, "#5E6AB0"]],
	cloud: [[0, "#FFFFFF"], [600, "#FFFFFF"], [850, "#FFDCC0"], [1150, "#F6E1EC"], [1500, "#AEB6E4"]],
	// The sunset mountain zone cools with its sky: full sunset colour to ~4,500 m, lavender dusk through
	// upper Frostspire, deep twilight indigo by ~7,800 m.
	dusk: [[0, "#FFFFFF"], [1298, "#FFFFFF"], [1560, "#E0D2EA"], [1760, "#8C86C8"]],
};

// ---------- atlas packing ----------
const ATLAS = 1024;
const PAD = 2;
const atlases = [];
const rects = {};
// Base sprites pack exactly as before (atlas1-2); the lobby group starts its own atlas (atlas3).
const groups = [
	Object.keys(sprites).filter((n) => BASE_SPRITES.has(n)),
	Object.keys(sprites).filter((n) => LOBBY_SPRITES.has(n)),
	Object.keys(sprites).filter((n) => VILLAGE_SPRITES.has(n)),
	Object.keys(sprites).filter((n) => MOUNTAIN_SPRITES.has(n)),
	Object.keys(sprites).filter(
		(n) => !BASE_SPRITES.has(n) && !LOBBY_SPRITES.has(n) && !VILLAGE_SPRITES.has(n) && !MOUNTAIN_SPRITES.has(n) && !SUNSET_SPRITES.has(n) && !VALLEY_SPRITES.has(n),
	),
	Object.keys(sprites).filter((n) => SUNSET_SPRITES.has(n)),
	Object.keys(sprites).filter((n) => VALLEY_SPRITES.has(n)),
];
for (const group of groups) {
const first = atlases.length;
const order = group.sort((a, b) => sprites[b].h - sprites[a].h || sprites[b].w - sprites[a].w);
for (const name of order) {
	const s = sprites[name];
	let placed = false;
	for (let ai = first; ai < atlases.length && !placed; ai++) {
		const at = atlases[ai];
		for (const shelf of at.shelves) {
			if (s.h <= shelf.h && shelf.x + s.w + PAD <= ATLAS) {
				rects[name] = { atlas: ai, x: shelf.x, y: shelf.y, w: s.w, h: s.h };
				shelf.x += s.w + PAD;
				placed = true;
				break;
			}
		}
		if (!placed && at.y + s.h + PAD <= ATLAS) {
			at.shelves.push({ y: at.y, h: s.h, x: s.w + PAD });
			rects[name] = { atlas: ai, x: 0, y: at.y, w: s.w, h: s.h };
			at.y += s.h + PAD;
			placed = true;
		}
	}
	if (!placed) {
		atlases.push({ shelves: [{ y: 0, h: s.h, x: s.w + PAD }], y: s.h + PAD });
		rects[name] = { atlas: atlases.length - 1, x: 0, y: 0, w: s.w, h: s.h };
	}
}
}
// The repainted mountain art must stay one atlas (atlas7), so the uploaded valley atlas keeps its index 8.
for (const name of SUNSET_SPRITES) if (rects[name].atlas !== 6) throw new Error(`${name} spilled out of atlas7`);
for (const name of VALLEY_SPRITES) if (rects[name].atlas !== 7) throw new Error(`${name} moved out of atlas8`);
const atlasImgs = atlases.map((at) => new Img(ATLAS, Math.min(ATLAS, Math.max(...at.shelves.map((s) => s.y + s.h)))));
for (const [name, r] of Object.entries(rects)) atlasImgs[r.atlas].blit(sprites[name], r.x, r.y);
// Aliases: sub-rects of already-packed sprites (no new atlas pixels, so uploaded atlases never change).
// canopyCore = the canopy's solid foliage rows (its hole-filled core, 0.45h - 0.75h).
// trunkTop = a stretch of the framing trunks' own bark (without the twigs beside it) that carries them on up into the
// leaves; its last row meets the shaft's first.
const ALIASES = {
	canopyCore: { of: "canopy", y: 81, h: 54 },
	trunkTopL: { of: "shaftL", x: 0, w: 66, y: 304, h: 57 },
	trunkTopR: { of: "shaftR", x: 30, w: 66, y: 304, h: 57 },
};
for (const [name, a] of Object.entries(ALIASES)) {
	const src = sprites[a.of];
	const x = a.x ?? 0;
	const w = a.w ?? src.w;
	const img = new Img(w, a.h, a.w === undefined);
	img.blit(src, -x, -a.y);
	sprites[name] = img;
	rects[name] = { ...rects[a.of], x: rects[a.of].x + x, y: rects[a.of].y + a.y, w, h: a.h };
}
atlasImgs.forEach((img, i) => fs.writeFileSync(path.join(OUT, `atlas${i + 1}.png`), img.png()));

// ---------- preview ----------
const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
const clampT = (t) => (t < 0 ? 0 : t > 1 ? 1 : t);
function track(keys, c) {
	if (c <= keys[0][0]) return keys[0].slice(1).map(hex);
	for (let i = 1; i < keys.length; i++)
		if (c <= keys[i][0]) {
			const t = (c - keys[i - 1][0]) / (keys[i][0] - keys[i - 1][0]);
			const s = t * t * (3 - 2 * t);
			return keys[i].slice(1).map((h, j) => mix(hex(keys[i - 1][j + 1]), hex(h), s));
		}
	return keys[keys.length - 1].slice(1).map(hex);
}
function showAlpha(show, c) {
	if (!show) return 1;
	const [a, b, d, e] = show;
	if (c <= a || c >= e) return 0;
	if (c < b) return (c - a) / (b - a);
	if (c > d) return (e - c) / (e - d);
	return 1;
}
// The sunset gradient at camera height c: { position, rgb } stops blended between SUNSET.keys (Scenery
// does the same, quantized to 1/32 of each step).
function sunsetStops(c) {
	const keys = SUNSET.keys;
	let a = keys[0];
	let b = keys[0];
	let s = 0;
	if (c >= keys[keys.length - 1][0]) a = b = keys[keys.length - 1];
	else if (c > keys[0][0])
		for (let i = 1; i < keys.length; i++)
			if (c <= keys[i][0]) {
				a = keys[i - 1];
				b = keys[i];
				const t = clampT((c - a[0]) / (b[0] - a[0]));
				s = Math.round(t * t * (3 - 2 * t) * 32) / 32;
				break;
			}
	return a[1].map(([p, h], j) => [p, mix(hex(h), hex(b[1][j][1]), s)]);
}
// Scenery's stacking: planes without a world sit straight in Planes at ZIndex round(z * 10); the worlds are
// frames in Planes at ZIndex 12 (mountain back), 15 (valley) and 30 (mountain deck), each ordered by z inside.
const WORLD_Z = { mb: 12, v: 15, m: 30 };
const drawOrder = (e) => (e.world ? WORLD_Z[e.world] * 1000 + e.z : Math.round(e.z * 10) * 1000 + e.z);
// The cloud deck's roll-in (Scenery mirrors this): progress runs smoothly from 0 at DECK.from to 1 at
// DECK.to, and a deck plane sits (1 - progress) * lift art px lower than its parallax place, where lift puts
// its first painted row exactly on the screen's bottom edge at DECK.from.
const deckProgress = (c) => {
	const t = clampT((c - DECK.from) / (DECK.to - DECK.from));
	return t * t * (3 - 2 * t);
};
// The veil's clear line (fraction of the screen height from the top): above it the far planes are clear,
// below it the veil thickens to opaque over DECK.haze.
const veilLine = (c) => -DECK.haze + (1 + DECK.haze) * clampT((c - DECK.veil[0]) / (DECK.veil[1] - DECK.veil[0]));
function deckRise(e, s, c, rows, anchor) {
	if (e.deck === undefined) return 0;
	const lift = Math.max(0, rows - (anchor + DECK.from * e.f - e.o - s.h + e.deck));
	return (1 - deckProgress(c)) * lift;
}
function render(c, W, H, centerFrac = 0.45, only) {
	const img = new Img(W, H);
	const [top, bottom] = track(SKY, c);
	if (!only) for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) img.set(x, y, pick([top, mix(top, bottom, 0.33), mix(top, bottom, 0.66), bottom], y / H, x, y));
	const anchor = Math.round(H * centerFrac) + GROUND;
	const sunset = only ? 0 : showAlpha(SUNSET.show, c);
	if (sunset > 0) {
		const stops = sunsetStops(c);
		for (let y = 0; y < H; y++) {
			const u = y / H;
			let i = 1;
			while (i < stops.length - 1 && u > stops[i][0]) i++;
			const [a, ca] = stops[i - 1];
			const [b, cb] = stops[i];
			const col = mix(ca, cb, clampT((u - a) / (b - a)));
			for (let x = 0; x < W; x++) img.set(x, y, col, Math.round(sunset * 255));
		}
	}
	const line = veilLine(c);
	const skyShot = line < 1 ? { d: Uint8ClampedArray.from(img.d) } : null;
	let veiled = false;
	const drawVeil = () => {
		veiled = true;
		if (!skyShot) return;
		for (let i = 0; i < img.d.length; i += 4) {
			if (only && skyShot.d[i + 3] === 0) continue;
			const veil = clampT((Math.floor(i / 4 / W) / H - line) / DECK.haze);
			for (let j = 0; j < 3; j++) img.d[i + j] = Math.round(img.d[i + j] + (skyShot.d[i + j] - img.d[i + j]) * veil);
			img.d[i + 3] = Math.round(img.d[i + 3] + (skyShot.d[i + 3] - img.d[i + 3]) * veil);
		}
	};
	for (const e of [...L].sort((a, b) => drawOrder(a) - drawOrder(b))) {
		if (!veiled && drawOrder(e) >= 13000) drawVeil();
		if (only && !only(e)) continue;
		const s = sprites[e.sprite];
		const alpha = showAlpha(e.show, c);
		if (alpha <= 0) continue;
		const tint = e.tint ? track(TINTS[e.tint].map((k) => [k[0], k[1]]), c)[0] : null;
		if (e.special === "stars") {
			const oy = Math.round(c * e.f) % s.h;
			for (let y = oy - s.h; y < H; y += s.h) for (let x = 0; x < W; x += s.w) img.blit(s, x, y, { alpha });
			continue;
		}
		let bottomY;
		if (e.special === "earth") bottomY = H + EARTH.sink + Math.max(0, EARTH.rise - c) * EARTH.riseRate + Math.max(0, c - EARTH.drift) * EARTH.driftRate;
		else if (e.special === "sky") bottomY = H * e.y + s.h + Math.max(0, SKY_RISE - c) * e.f;
		else bottomY = anchor + c * e.f - e.o + deckRise(e, s, c, H, anchor);
		bottomY = Math.round(bottomY);
		if (bottomY < 0 || bottomY - s.h > H) continue;
		const opts = { alpha, tint };
		if (e.tile) {
			let x0 = (((e.x % s.w) + s.w) % s.w) - s.w;
			for (let x = x0; x < W; x += s.w) img.blit(s, x, bottomY - s.h, opts);
		} else {
			const left = e.xs !== undefined ? Math.round(W * (0.5 + e.xs) - s.w / 2) : Math.round(e.ax * W - e.ax * s.w + e.x);
			img.blit(s, left, bottomY - s.h, opts);
		}
	}
	if (!veiled) drawVeil();
	// Mascot line marker
	if (!only) for (let x = Math.floor(W / 2) - 3; x <= W / 2 + 3; x++) img.set(x, anchor - GROUND, hex("#FF3060"));
	return img;
}
// Build guard: across the whole mountain zone, on every supported aspect (art rows x columns as Scenery
// sizes them), the mountain world's planes alone cover the lower part of the screen completely: no sky,
// sprite edge or gap ever shows under the cloud sea or below a cliff. (NOGUARD=1 skips it while painting.)
if (!process.env.NOGUARD) {
	const views = [[365, 190], [320, 180], [256, 192], [270, 180], [366, 154], [97, 211], [93, 166], [281, 130]];
	const mountain = (e) => e.world === "m" || e.world === "mb";
	for (const [W, H] of views)
		for (let c = 880; c <= 1680; c += 8) {
			const shot = render(c, W, H, 0.45, mountain);
			const from = Math.ceil(H * 0.62);
			for (let y = from; y < H; y++)
				for (let x = 0; x < W; x++)
					if (shot.alpha(x, y) < 255) throw new Error(`mountain world leaves a gap at c ${c} (${W}x${H}): ${x},${y}`);
		}
	// The roll-in: wherever a far plane (world mb, behind the valley) has its bottom edge on screen and not
	// fully under the veil, what draws in front of it (nearer far planes, the valley and the rising deck)
	// covers that edge completely, so it never shows as a line.
	for (const [W, H] of views)
		for (let c = DECK.from; c <= DECK.to + 8; c += 2) {
			const anchor = Math.round(H * 0.45) + GROUND;
			for (const e of L) {
				if (e.world !== "mb" || showAlpha(e.show, c) <= 0) continue;
				const s = sprites[e.sprite];
				const edge = Math.round(anchor + c * e.f - e.o) - 1;
				if (edge < 0 || edge >= H) continue;
				// (Under 90% veil or more an edge is invisible against the haze.)
				if ((edge / H - veilLine(c)) / DECK.haze >= 0.9) continue;
				const shot = render(c, W, H, 0.45, (f) => f.world === "v" || f.world === "m" || (f.world === "mb" && f.z > e.z));
				const x0 = e.tile ? 0 : Math.max(0, Math.round(e.ax * W - e.ax * s.w + e.x));
				const x1 = e.tile ? W - 1 : Math.min(W - 1, x0 + s.w - 1);
				for (let x = x0; x <= x1; x++)
					if (shot.alpha(x, edge) < 255) throw new Error(`${e.sprite}'s bottom edge shows during the roll-in at c ${c} (${W}x${H}): ${x},${edge}`);
			}
		}
	// From 1,000 m (c 855.5) the valley's ground is wholly under the deck: wherever the valley plane or its
	// beams draw, the deck world in front of them is opaque, on every aspect.
	const ground = new Set(["valley", "valleyBeams", "valleyBeamsB"]);
	for (const [W, H] of views)
		for (let c = 855.5; c <= VILLAGE_OUT + 1; c += 1.5) {
			const under = render(c, W, H, 0.45, (f) => ground.has(f.sprite));
			const deck = render(c, W, H, 0.45, (f) => f.world === "m");
			for (let y = 0; y < H; y++)
				for (let x = 0; x < W; x++)
					if (under.alpha(x, y) > 0 && deck.alpha(x, y) < 255) throw new Error(`the valley peeks out from under the deck at c ${c} (${W}x${H}): ${x},${y}`);
		}
}
function upscale(img, k) {
	const o = new Img(img.w * k, img.h * k);
	for (let y = 0; y < o.h; y++)
		for (let x = 0; x < o.w; x++) {
			const s = (Math.floor(y / k) * img.w + Math.floor(x / k)) * 4;
			const t = (y * o.w + x) * 4;
			for (let i = 0; i < 4; i++) o.d[t + i] = img.d[s + i];
		}
	return o;
}
const PREV = process.env.PREVDIR || path.join(OUT, "preview");
fs.mkdirSync(PREV, { recursive: true });
const shots = (process.env.SHOTS || "0,120,260,347,420,499,600,700,855,1100,1400,1780,2100,2823,4500").split(",").map(Number);
// Contact sheet: 3 columns of 320x180 frames.
const cols = 3;
const fw = 320;
const fh = 180;
const sheet = new Img(cols * fw + (cols - 1) * 2, Math.ceil(shots.length / cols) * (fh + 2));
shots.forEach((c, i) => {
	const fr = render(c, fw, fh);
	sheet.blit(fr, (i % cols) * (fw + 2), Math.floor(i / cols) * (fh + 2));
});
fs.writeFileSync(path.join(PREV, "sheet.png"), upscale(sheet, 1).png());
if (process.env.ZOOM) {
	// PREVONLY=v,mb draws only those worlds (layer debugging).
	const pick = process.env.PREVONLY ? (e) => process.env.PREVONLY.split(",").includes(e.world || "-") : undefined;
	for (const c of process.env.ZOOM.split(",").map(Number)) fs.writeFileSync(path.join(PREV, `c${c}.png`), upscale(render(c, +(process.env.PREVW || 384), +(process.env.PREVH || 216), 0.45, pick), 3).png());
}

// ---------- Luau data ----------
const ids = (() => {
	try {
		return JSON.parse(fs.readFileSync(path.join(OUT, "assets.json"), "utf8"));
	} catch {
		return {};
	}
})();
const lua = (v, ind = "") => {
	if (Array.isArray(v)) return "{ " + v.map((x) => lua(x, ind)).join(", ") + " }";
	if (v && typeof v === "object") {
		const inner = Object.entries(v)
			.filter(([, x]) => x !== undefined)
			.map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `["${k}"]`} = ${lua(x, ind + "\t")}`);
		return "{ " + inner.join(", ") + " }";
	}
	if (typeof v === "string") return JSON.stringify(v);
	if (typeof v === "number") return Number.isInteger(v) ? String(v) : String(Math.round(v * 1000) / 1000);
	return String(v);
};
// Atlases without an uploaded ID ship their pixels in a generated ModuleScript (zstd + base64), so
// Studio playtests render them through an EditableImage before anyone uploads the PNG. Once the PNG is
// uploaded and its ID is in assets.json, the atlas drops out of AtlasPixels automatically.
{
	const NL = "\n";
	const embed = [];
	atlasImgs.forEach((img, i) => {
		if (ids["atlas" + (i + 1)]) return;
		const px = Buffer.from(img.d);
		for (let k = 0; k < px.length; k += 4) if (px[k + 3] === 0) px[k] = px[k + 1] = px[k + 2] = 0;
		const Z = zlib.constants;
		const z = zlib.zstdCompressSync(px, { params: { [Z.ZSTD_c_compressionLevel]: 19, [Z.ZSTD_c_contentSizeFlag]: 1 }, pledgedSrcSize: px.length });
		const b64 = z.toString("base64");
		const parts = [];
		for (let k = 0; k < b64.length; k += 4000) parts.push('\t\t\t"' + b64.slice(k, k + 4000) + '",');
		embed.push(["\t[" + (i + 1) + "] = {", "\t\tw = " + img.w + ",", "\t\th = " + img.h + ",", "\t\tbytes = " + px.length + ",", "\t\tzstd = table.concat({", ...parts, "\t\t}),", "\t},"].join(NL));
	});
	const head = [
		"--!strict",
		"-- GENERATED by tools/world_art/gen.js — do not edit by hand.",
		"-- RGBA pixels (zstd, base64) of every atlas that has no uploaded asset ID yet; Scenery turns them into",
		"-- EditableImages. Published places need Game Settings > Security > Allow Mesh / Image APIs for that.",
	];
	fs.writeFileSync(path.join(APP, "src", "client", "World", "AtlasPixels.luau"), [...head, "", "return {", ...embed, "}", ""].join(NL));
}
const out = [];
out.push("--!strict");
out.push("-- GENERATED by tools/world_art/gen.js — do not edit by hand. Atlases live in assets/world/.");
out.push("-- Sprite rects (atlas pixels), the parallax layout, sky keyframes and tint tracks for Scenery.");
out.push("");
out.push("return {");
out.push(`\tTRACK_PER_ART = ${TRACK_PER_ART},`);
out.push(`\tGROUND = ${GROUND},`);
out.push(`\tatlases = ${lua(atlasImgs.map((_, i) => ids[`atlas${i + 1}`] || ""))},`);
// Studio-only bridge for an atlas without an uploaded ID: its PNG copied into Studio's content folder
// (content/textures/noillirk/), named by content hash so Studio never serves a stale cached copy.
const localAtlas = (img, i) => {
	if (ids[`atlas${i + 1}`]) return "";
	const hash = require("crypto").createHash("sha256").update(img.png()).digest("hex").slice(0, 10);
	return `rbxasset://textures/noillirk/atlas${i + 1}-${hash}.png`;
};
out.push(`\tlocalAtlases = ${lua(atlasImgs.map(localAtlas))},`);
out.push("\tsprites = {");
for (const name of Object.keys(sprites).filter((n) => !n.endsWith("_v1"))) out.push(`\t\t${name} = ${lua({ ...rects[name], atlas: rects[name].atlas + 1 })},`);
out.push("\t},");
out.push("\tlayout = {");
for (const e of L) out.push(`\t\t${lua(e)},`);
out.push("\t},");
out.push(`\tsky = ${lua(SKY)},`);
out.push(`\tearth = ${lua(EARTH)},`);
out.push(`\tSKY_RISE = ${SKY_RISE},`);
out.push(`\tsunset = ${lua(SUNSET)},`);
out.push(`\tdeck = ${lua(DECK)},`);
out.push("\ttints = {");
for (const [k, v] of Object.entries(TINTS)) out.push(`\t\t${k} = ${lua(v)},`);
out.push("\t},");
out.push(`\tmeta = ${lua(meta)},`);
out.push("}");
fs.writeFileSync(LUAU, out.join("\n") + "\n");
console.log("atlases:", atlasImgs.map((a) => `${a.w}x${a.h}`).join(", "), "sprites:", Object.keys(sprites).length);
