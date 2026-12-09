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
const Sunset = require("./sunset");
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
const add = (name, img) => (sprites[name] = img);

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
// ---------- Cloud deck, sunset summits and the three-tone cloud sea (atlas7) ----------
// atlas5's older mountain art stays packed (that atlas is uploaded) but is no longer laid out.
const BEFORE_SUNSET = new Set(Object.keys(sprites));
add("cloudDeck", Sunset.cloudDeck(400, 360));
add("summits", Sunset.summits());
add("horizonPeaks", Sunset.horizonPeaks(200, 30));
add("seaGlow", Sunset.seaGlow(400, 40));
add("seaPath", Sunset.seaPath());
add("seaFront", Sunset.seaFront(400, 96));
const SUNSET_SPRITES = new Set(Object.keys(sprites).filter((n) => !BEFORE_SUNSET.has(n)));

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
// The climb out of the vale (~750 - 1,350 m) passes through an opaque cloud deck; while it covers the
// whole screen (c ~858 - 888 on every aspect) the village switches off and the sunset world switches on,
// so nothing ever cross-fades. SWITCH is that moment (~1,060 m).
const SWITCH = 866;
const VALE_SKY = [470, 540, SWITCH, SWITCH + 1];
layer("skyGlow", 0.6, 434, { tile: true, z: 4.4, show: VALE_SKY });
layer("cumulusBand", 0.5, 354, { tile: true, z: 4.5, drift: 0.8, tint: "cloud", show: VALE_SKY });
layer("valeHills", 0.6, 404, { tile: true, z: 4.8, tint: "valley", show: VALE_SKY });
// Quilted Vale: a centred valley (river, bridge, terraces), high windmill ridges at the sides and the
// closest cottage ledges, lit by slow golden beams.
// Dense foliage continues under the vale's bottom edge (hidden behind the treetops, moving with the
// vale) so gaps between the canopy crowns show deeper leaves, never sky or a hard seam.
// The vale and its ridges are opaque from the moment they slide in at the top (hidden behind the canopy),
// so they never ghost over the trunks; a treetop hem rides on the vale's bottom edge (and covers the ridges'
// bottom edge), so rising out of the canopy shows rounded crowns in front of the river, never a cut line.
layer("canopyCore", 0.7, 288, { tile: true, z: 4.9, tint: "crown", show: [300, 380, 780, 850] });
layer("vale", 0.7, 332, { z: 5, tint: "valley", show: [-2, -1, SWITCH, SWITCH + 1] });
layer("sideRidges", 0.6, 297, { z: 5.5, tint: "valley", show: [-2, -1, SWITCH, SWITCH + 1] });
layer("valeFringe", 0.7, 300, { tile: true, z: 5.6, tint: "crown" });
// Two hot-air balloons drift slowly over the fields (bob: gentle vertical float phase).
layer("balloonA", 0.72, 450, { z: 5.7, xs: -0.2, drift: 1.1, bob: 0.4, tint: "valley", show: [-2, -1, SWITCH, SWITCH + 1] });
layer("balloonB", 0.76, 500, { z: 5.7, xs: 0.24, drift: 0.7, bob: 2.3, tint: "valley", show: [-2, -1, SWITCH, SWITCH + 1] });
layer("ledges", 0.85, 425, { z: 6.5, tint: "valley" });
// The same treetop hem straddles the cottage ledges' flat bottom edge (seen through the crown gaps).
layer("valeFringe", 0.85, 383, { tile: true, x: 90, z: 6.55, tint: "crown" });
layer("valeBeams", 0.5, 250, { z: 6.8, sway: 1.7, show: [440, 520, SWITCH, SWITCH + 1] });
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
layer("leavesL", 1.25, 372, { ax: 0, x: -40, z: 21 });
layer("boughL", 1.25, 40, { ax: 0, x: -14, z: 21 });
layer("rootR", 1.25, -82, { ax: 1, x: 14, z: 20 });
layer("shaftR", 1.25, 30, { ax: 1, x: 14, z: 20 });
layer("leavesR", 1.25, 372, { ax: 1, x: 40, z: 21 });
layer("boughR", 1.25, 40, { ax: 1, x: 14, z: 21 });
// Open boughs reaching in from the framing trunks at staggered heights up the climb (sides only).
layer("sideBoughL", 1.25, 165, { ax: 0, x: 40, z: 20.5, show: [-2, -1, 420, 468] });
layer("sideBoughR", 1.25, 222, { ax: 1, x: -40, z: 20.5, show: [-2, -1, 420, 468] });
layer("sideBoughL", 1.25, 286, { ax: 0, x: 40, z: 20.5, show: [-2, -1, 420, 468] });
layer("sideBoughR", 1.25, 338, { ax: 1, x: -40, z: 20.5, show: [-2, -1, 420, 468] });
// The cloud deck: a tall drifting cumulus deck the climb rises through. Its billowy cream underside
// slides down over the vale's sky and foothills from ~780 m, it fills the screen from ~1,000 m, and its
// sunset-lit domes sink away below ~1,100 m to reveal the mountains (f 2.6: it is close).
layer("cloudDeck", 2.6, 2110, { tile: true, drift: 1.5, z: 7.5, tint: "deck" });
// Cloudharbor -> Frostspire (1,050 - 8,000 m): craggy left-anchored snow peaks over a three-tone sunset
// cloud sea whose winding golden path leads to soft horizon peaks on the right. Every plane has its
// own depth speed (horizon 0.04, floor 0.045, summits 0.07, path sea 0.085, front billows 0.12).
const MOUNTAIN_SHOW = [SWITCH - 1, SWITCH, 1680, 1800];
layer("horizonPeaks", 0.04, 45.5, { ax: 1, z: 3.6, tint: "dusk", show: MOUNTAIN_SHOW });
layer("seaGlow", 0.045, 21.3, { tile: true, drift: 0.5, z: 3.7, tint: "dusk", show: MOUNTAIN_SHOW });
layer("summits", 0.07, 20, { ax: 0, z: 3.8, tint: "dusk", show: MOUNTAIN_SHOW });
layer("mtBeams", 0.05, -8, { ax: 1, z: 3.9, sway: 2.2, show: [SWITCH - 1, SWITCH, 1550, 1700] });
layer("seaPath", 0.085, -20.8, { z: 4.1, tint: "dusk", show: MOUNTAIN_SHOW });
layer("seaFront", 0.12, -9.2, { tile: true, drift: 1.2, z: 4.2, tint: "dusk", show: MOUNTAIN_SHOW });
// Drifting cumulus puffs over the valley (drift: art px / s, wrapped across the width).
for (const [sprite, f, o, x, drift] of [
	["puffA", 0.8, 520, -0.32, 2.2],
	["puffB", 0.86, 600, 0.28, 1.6],
	["puffC", 0.9, 690, -0.05, 2.8],
	["puffA", 0.75, 760, 0.36, 1.9],
	["puffB", 0.7, 860, -0.2, 2.4],
	["puffC", 0.66, 960, 0.15, 1.4],
])
	layer(sprite, f, o, { z: 4.65, xs: x, drift, tint: "cloud", show: [420, 520, SWITCH, SWITCH + 1] }); // behind the village
// Space (8,000 m +)
layer("stars", 0.03, 0, { special: "stars", z: 0.5, show: [1380, 1900, 1e9, 1e9] });
layer("starsNear", 0.07, 0, { special: "stars", z: 0.6, show: [1550, 2000, 1e9, 1e9] });
layer("auroraA", 0.1, 0, { z: 0.7, xs: -0.16, y: 0.02, special: "sky", sway: 1, show: [1850, 2200, 1e9, 1e9] });
layer("auroraB", 0.08, 0, { z: 0.7, xs: 0.27, y: 0.14, special: "sky", sway: 2, show: [2000, 2400, 1e9, 1e9] });
layer("moon", 0.05, 0, { z: 1.1, xs: 0.2, special: "sky", y: 0.18, show: [1700, 2000, 1e9, 1e9] });
layer("planet", 0.05, 0, { z: 1.1, xs: 0.31, special: "sky", y: 0.16, show: [1800, 2150, 1e9, 1e9] });
layer("earth", 0, 0, { z: 1, special: "earth", show: [1750, 1800, 1e9, 1e9] });

// Sky gradient keyframes { c, top, bottom } and tint tracks { c, colour }.
const EARTH = { sink: 52, rise: 2300, riseRate: 0.35, drift: 2800, driftRate: 0.008 };
const SKY_RISE = 2400;
// A full-screen sunset gradient laid over the base sky through the mountain zone.
// Soft balance: deep indigo overhead, violet and rose, peach-gold toward the horizon.
const SUNSET = {
	show: [SWITCH - 1, SWITCH, 1560, 1760],
	stops: [[0, "#22285E"], [0.22, "#43408A"], [0.38, "#9A5C8E"], [0.5, "#DC8A78"], [0.6, "#F6B678"], [1, "#FFE0A8"]],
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
	// The deck's daylight underside warms to cream-peach as it closes over the vale; its sunset top is untinted.
	deck: [[0, "#FFF4E8"], [760, "#FFF4E8"], [840, "#FFE6CC"], [885, "#FFFFFF"]],
	// The sunset mountain zone cools to dusk as it nears the stratosphere.
	dusk: [[0, "#FFFFFF"], [1450, "#FFFFFF"], [1760, "#8C86C8"]],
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
		(n) => !BASE_SPRITES.has(n) && !LOBBY_SPRITES.has(n) && !VILLAGE_SPRITES.has(n) && !MOUNTAIN_SPRITES.has(n) && !SUNSET_SPRITES.has(n),
	),
	Object.keys(sprites).filter((n) => SUNSET_SPRITES.has(n)),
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
const atlasImgs = atlases.map((at) => new Img(ATLAS, Math.min(ATLAS, Math.max(...at.shelves.map((s) => s.y + s.h)))));
for (const [name, r] of Object.entries(rects)) atlasImgs[r.atlas].blit(sprites[name], r.x, r.y);
// Aliases: sub-rects of already-packed sprites (no new atlas pixels, so uploaded atlases never change).
// canopyCore = the canopy's solid foliage rows (its hole-filled core, 0.45h - 0.75h).
const ALIASES = { canopyCore: { of: "canopy", y: 81, h: 54 } };
for (const [name, a] of Object.entries(ALIASES)) {
	const src = sprites[a.of];
	const img = new Img(src.w, a.h, true);
	img.blit(src, 0, -a.y);
	sprites[name] = img;
	rects[name] = { ...rects[a.of], y: rects[a.of].y + a.y, h: a.h };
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
function render(c, W, H, centerFrac = 0.45) {
	const img = new Img(W, H);
	const [top, bottom] = track(SKY, c);
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) img.set(x, y, pick([top, mix(top, bottom, 0.33), mix(top, bottom, 0.66), bottom], y / H, x, y));
	const sunset = showAlpha(SUNSET.show, c);
	if (sunset > 0)
		for (let y = 0; y < H; y++) {
			const u = y / H;
			let i = 1;
			while (i < SUNSET.stops.length - 1 && u > SUNSET.stops[i][0]) i++;
			const [a, ca] = SUNSET.stops[i - 1];
			const [b, cb] = SUNSET.stops[i];
			const col = mix(hex(ca), hex(cb), clampT((u - a) / (b - a)));
			for (let x = 0; x < W; x++) img.set(x, y, col, Math.round(sunset * 255));
		}
	const anchor = Math.round(H * centerFrac) + GROUND;
	for (const e of [...L].sort((a, b) => a.z - b.z)) {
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
		else bottomY = anchor + c * e.f - e.o;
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
	// Mascot line marker
	for (let x = Math.floor(W / 2) - 3; x <= W / 2 + 3; x++) img.set(x, anchor - GROUND, hex("#FF3060"));
	return img;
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
const PREV = path.join(OUT, "preview");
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
	for (const c of process.env.ZOOM.split(",").map(Number)) fs.writeFileSync(path.join(PREV, `c${c}.png`), upscale(render(c, +(process.env.PREVW || 384), +(process.env.PREVH || 216)), 3).png());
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
out.push("\ttints = {");
for (const [k, v] of Object.entries(TINTS)) out.push(`\t\t${k} = ${lua(v)},`);
out.push("\t},");
out.push(`\tmeta = ${lua(meta)},`);
out.push("}");
fs.writeFileSync(LUAU, out.join("\n") + "\n");
console.log("atlases:", atlasImgs.map((a) => `${a.w}x${a.h}`).join(", "), "sprites:", Object.keys(sprites).length);
