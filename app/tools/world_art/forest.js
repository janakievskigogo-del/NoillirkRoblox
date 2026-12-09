// Painters for the towering forest the player climbs through above the lobby (Timber Hall and
// Leafcrown, ~1-450 m): three receding rows of tall trees (a misty backdrop, sage-teal far trees and
// thick dark mossy mid trees) whose trunks rise far past the top of the screen, so the climb passes
// branches, leaf clusters and vines instead of a flat wall. They also stand behind the lobby glade.
// These sprites pack into their own atlas (atlas6), so the uploaded atlases never change.
"use strict";
const { Img, pal, hex, rng, clamp, pick, noise, hash2, blob } = require("./raster");
const Lobby = require("./lobby");
const { bez, tube, vine, leafMass, ditherAlpha } = Lobby.helpers;

const F = {
	// Misty backdrop ramp (deep teal-mint at the top -> pale ground mist).
	haze: pal("#7DB6A8", "#89BFB0", "#95C8B8", "#A1D0C0", "#AED8C8", "#BBE0D0", "#C8E8D8", "#D6F0E2"),
	deepBark: pal("#6DA698", "#78B0A2", "#84BAAB", "#90C3B4", "#9DCBBD"),
	deepLeaf: pal("#73AE9C", "#7FB8A5", "#8BC1AE", "#98CAB7", "#A6D3C1"),
	farBark: pal("#2C6359", "#367166", "#417F72", "#4D8D7E", "#5B9B8A", "#6DAA98"),
	farLeaf: pal("#2A6650", "#33735A", "#3E8163", "#4A8F6D", "#589D78", "#6AAB84", "#7FB991", "#97C7A0"),
	// Near-midground: thick dark bark with a teal cast, rich emerald foliage.
	midBark: pal("#0E1C18", "#152721", "#1D342C", "#264237", "#315143", "#3E6151", "#4E735F", "#62886F"),
	midLeaf: pal("#0A2419", "#103322", "#17452C", "#1F5935", "#2A6F3F", "#38874A", "#4FA156", "#73BD66"),
	moss: Lobby.L.mossE,
};
const MIST = hex("#A9D9C6");
const mix = (a, b, t) => a.map((v, k) => v + (b[k] - v) * t);

// A towering tree rising from the sprite bottom to its top: flared roots, a gently curving trunk with
// vertical bark grooves (and moss for the mid row), gnarled branches ending in layered leaf clusters,
// hanging vines, and a crown at the very top. s.fade blends it toward the mist (depth).
// spec: x, w, seed, tone, fade, lean, bend, phase, branches [{ h, dir, len, leaf, rise }], crown
function tallTree(dst, s, P, o = {}) {
	const H = dst.h;
	const img = new Img(dst.w, H);
	const tone = s.tone ?? 0;
	const cxAt = (y) => s.x + (s.lean ?? 0) * (H - y) + (s.bend ?? 2) * Math.sin((H - y) / (s.period ?? 52) + (s.phase ?? 0));
	const widthAt = (y) => {
		const hgt = H - y;
		return s.w * (1 - 0.32 * (hgt / H)) + Math.exp(-hgt / (s.flareLen ?? 7)) * s.w * 0.85;
	};
	const leaf = (t, x, y, r, base, sd) => {
		if (P.leaf.length >= 8) leafMass(t, x, y, r, sd, { p: P.leaf, base: base + tone * 0.5, squash: 0.74, sprigs: o.sprigs ?? 1.2 });
		else blob(t, x, y, r, P.leaf, { seed: sd, lobes: 9, bump: 0.32, squash: 0.75, range: 0.9, base: base + tone * 0.5 });
	};
	// Trunk.
	for (let y = H - 1; y >= 0; y--) {
		const c = cxAt(y);
		const width = widthAt(y);
		const x0 = c - width / 2;
		const wander = (noise(0, y, 30, 0, s.seed + 3) - 0.5) * 3;
		for (let x = Math.floor(x0); x <= c + width / 2; x++) {
			const u = (x + 0.5 - x0) / width;
			if (u < 0 || u > 1) continue;
			let v = 0.74 - Math.pow(Math.abs(u - 0.36) * 1.6, 1.5) + tone;
			if (u > 0.86) v -= 0.12;
			if (s.w >= 6) {
				const f = noise((x - c) * (s.w > 14 ? 0.9 : 1.6) + wander + 200, y / 9, 2.4, 0, s.seed);
				if (f < 0.3) v -= 0.3;
				else if (f < 0.38) v -= 0.12;
				else if (f > 0.74) v += 0.1;
			}
			if (s.w >= 14 && y % 13 === 0 && hash2(Math.floor((x - c + wander + 200) / 3), Math.floor(y / 13), s.seed + 5) > 0.82) v -= 0.25;
			if (o.moss && u < 0.55 && noise(x - c + 200, y / 8, 4, 0, s.seed + 7) > 0.66) {
				const top = !(noise(x - c + 200, (y - 1) / 8, 4, 0, s.seed + 7) > 0.66);
				img.set(x, y, top ? o.moss[5] : pick(o.moss, v * 0.7 + 0.15, x, y));
				continue;
			}
			img.set(x, y, pick(P.bark, v, x, y));
		}
	}
	const bc = cxAt(H - 1);
	for (const dir of [-1, 1])
		tube(img, [[bc + dir * s.w * 0.3, H - 8], [bc + dir * s.w * 0.75, H - 5], [bc + dir * s.w * 1.05, H - 2], [bc + dir * s.w * 1.4, H]], Math.max(1, s.w * 0.22), 0.7, P.bark, { tone: tone - 0.04, ridges: s.w >= 14 ? 1.4 : 0, grain: s.seed + dir });
	// Gnarled branches with forks and leaf clusters.
	const hang = [];
	for (const b of s.branches ?? []) {
		const y = H - b.h;
		const c = cxAt(y);
		const bw = widthAt(y);
		const sx = c + b.dir * bw * 0.3;
		const len = b.len;
		const rise = b.rise ?? 0.45;
		const kink = (hash2(b.h, 1, s.seed) - 0.5) * len * 0.22;
		const pts = [[sx, y], [sx + b.dir * len * 0.3, y - len * 0.06 + kink], [sx + b.dir * len * 0.68, y - len * rise * 0.5], [sx + b.dir * len, y - len * rise]];
		tube(img, pts, Math.max(1.2, bw * 0.17), 0.8, P.bark, { tone: tone - 0.02, ridges: bw >= 14 ? 1.2 : 0, grain: s.seed + b.h, moss: o.moss ? s.seed + b.h : 0, mossP: o.moss, mossAmt: 0.55 });
		const m = bez(pts, 0.55);
		const ft = [m[0] + b.dir * len * 0.14, m[1] - len * 0.44];
		tube(img, [m, [m[0] + b.dir * len * 0.06, m[1] - len * 0.18], [m[0] + b.dir * len * 0.14, m[1] - len * 0.3], ft], Math.max(0.8, bw * 0.09), 0.6, P.bark, { tone: tone - 0.04 });
		const tip = pts[3];
		const lf = b.leaf;
		for (const [lx, ly, rr, base, k] of [
			[tip[0] - b.dir * lf * 0.9, tip[1] + lf * 0.2, lf * 0.8, -0.14, 1],
			[ft[0] - b.dir * lf * 0.5, ft[1] + lf * 0.35, lf * 0.6, -0.1, 2],
			[tip[0], tip[1] - lf * 0.2, lf, 0, 3],
			[ft[0], ft[1] - lf * 0.2, lf * 0.75, 0.02, 4],
			[tip[0] + b.dir * lf * 0.55, tip[1] - lf * 0.75, lf * 0.62, 0.08, 5],
		])
			leaf(img, lx, ly, rr, base, s.seed * 7 + b.h * 3 + k);
		hang.push([tip[0] - b.dir * lf * 0.6, tip[1] + lf * 0.5], [m[0], m[1] + 2]);
	}
	// Crown: overlapping clusters at the top, merging into the neighbours' crowns.
	if (s.crown) {
		const r = rng(s.seed + 90);
		const c = cxAt(0);
		for (let i = 0; i < s.crown.n; i++) {
			const x = c + (r() - 0.5) * s.crown.spread;
			const y = r() * s.crown.depth;
			leaf(img, x, y, s.crown.r * (0.7 + r() * 0.5), -0.12 + (y / s.crown.depth) * -0.1 + r() * 0.1, s.seed * 13 + i);
		}
	}
	if (o.outline) img.outline(o.outline);
	if (o.vines)
		hang.forEach(([x, y], i) => {
			if (hash2(i, 3, s.seed) < 0.35) return;
			vine(img, x, y, 8 + Math.floor(hash2(i, 4, s.seed) * 22), s.seed + i, { leafP: Lobby.L.canopy, sway: 0.25 });
		});
	const fade = s.fade ?? 0;
	const mistCol = o.mist ?? MIST;
	for (let y = 0; y < H; y++)
		for (let x = 0; x < img.w; x++) {
			const c = img.get(x, y);
			if (!c || c[3] === 0) continue;
			dst.set(x, y, mix(c, mistCol, fade), c[3]);
		}
}
function row(w, h, P, specs, o) {
	const img = new Img(w, h);
	for (const s of [...specs].sort((a, b) => (b.fade ?? 0) - (a.fade ?? 0))) tallTree(img, s, P, o);
	return img;
}
// Forest floor along a row's feet: lobed undergrowth mounds and ferns, mistier toward the centre, so
// the trunks stand on ground (never float) when the climb lifts the camera above the glade.
function floor(img, P, seed, depth, centreFade, mistCol) {
	const t = new Img(img.w, img.h);
	const r = rng(seed);
	const h = img.h;
	for (let i = 0; i < 46; i++) {
		const x = (i / 46) * img.w + (r() - 0.5) * 10;
		blob(t, x, h - 3 - r() * depth * 0.35, depth * (0.4 + r() * 0.35), P, { seed: seed + i, lobes: 10, bump: 0.34, range: 0.8, base: -0.12 + r() * 0.1, flatBottom: 0.5, squash: 0.8 });
	}
	for (let i = 0; i < 16; i++) Lobby.helpers.fern(t, 6 + r() * (img.w - 12), h, depth * (0.6 + r() * 0.4), seed + 100 + i, P.length >= 6 ? P.slice(-6) : P, { tone: -0.06, fronds: 5 });
	for (let y = 0; y < h; y++)
		for (let x = 0; x < img.w; x++) {
			const c = t.get(x, y);
			if (!c || c[3] === 0) continue;
			const fade = centreFade * Math.exp(-(((x - img.w / 2) / 90) ** 2));
			img.set(x, y, mix(c, mistCol, fade), c[3]);
		}
	// A solid ground band under the mounds whose bottom rows dissolve (dithered) into the mist, so no
	// ruled edge shows whichever layer sits below.
	for (let y = h - Math.round(depth * 0.45); y < h; y++)
		for (let x = 0; x < img.w; x++) if (!img.alpha(x, y)) img.set(x, y, mix(pick(P, 0.08, x, y), mistCol, centreFade * Math.exp(-(((x - img.w / 2) / 90) ** 2))));
	const fadeRows = Math.round(depth * 0.55);
	for (let y = h - fadeRows; y < h; y++)
		for (let x = 0; x < img.w; x++) {
			const i = (y * img.w + x) * 4;
			const keep = ditherAlpha(1 - (y - (h - fadeRows) + 1) / (fadeRows + 1), x, y, 6);
			img.d[i + 3] = Math.round(img.d[i + 3] * keep);
		}
}

// Deep woods (f 0.28, 400 x 340, centred, opaque): a dithered mint haze, brighter toward the clearing
// and the ground, soft drifting mist bands, and many pale slender trunks fading up into misty crowns.
function deepWoods(w, h) {
	const img = new Img(w, h);
	for (let y = 0; y < h; y++)
		for (let x = 0; x < w; x++) {
			const t = y / h;
			const glow = Math.exp(-(((x + 0.5 - w / 2) / 120) ** 2));
			const band = 0.16 * Math.exp(-(((y - 120 + (noise(x, 0, 40, 0, 61) - 0.5) * 16) / 16) ** 2)) + 0.2 * Math.exp(-(((y - 236 + (noise(x, 0, 50, 0, 62) - 0.5) * 20) / 20) ** 2));
			const v = 0.06 + t * 0.62 + glow * 0.18 + band + (noise(x, y, 18, 0, 63) - 0.5) * 0.06;
			img.set(x, y, pick(F.haze, v, x, y));
		}
	const r = rng(6100);
	const specs = [];
	for (let i = 0; i < 26; i++) {
		const x = 6 + i * 15.4 + (r() - 0.5) * 8;
		const branches = [];
		for (let k = 0; k < 3; k++) branches.push({ h: 60 + r() * 220, dir: r() < 0.5 ? -1 : 1, len: 8 + r() * 8, leaf: 4 + r() * 3 });
		specs.push({ x, w: 3 + r() * 4, seed: 6200 + i, fade: 0.16 + r() * 0.2 + Math.exp(-(((x - w / 2) / 90) ** 2)) * 0.2, lean: (r() - 0.5) * 0.02, branches, crown: { n: 16, spread: 34, depth: 130, r: 11 } });
	}
	const trees = row(w, h, { bark: F.deepBark, leaf: F.deepLeaf }, specs, { mist: hex("#B4DDCC") });
	img.blit(trees, 0, 0);
	// Light ground mist over the tree feet (the bottom is hidden behind the lobby meadow anyway).
	for (let y = h - 60; y < h; y++)
		for (let x = 0; x < w; x++) {
			const a = ditherAlpha(((y - (h - 60)) / 60) * 0.55, x, y, 6);
			if (a > 0) img.set(x, y, hex("#CFEDE0"), Math.round(a * 255));
		}
	return img;
}

// Far row (f 0.45, 400 x 360, centred): sage-teal trees, the middle ones paler in the mist.
function farTrees() {
	const r = rng(7100);
	const specs = [];
	const xs = [10, 38, 64, 92, 120, 148, 176, 204, 230, 258, 286, 314, 342, 370, 394];
	xs.forEach((x, i) => {
		const centre = Math.exp(-(((x - 200) / 85) ** 2));
		const branches = [];
		for (let k = 0; k < 5; k++) branches.push({ h: 40 + k * 58 + r() * 30, dir: (i + k) % 2 ? 1 : -1, len: 12 + r() * 9, leaf: 5.5 + r() * 2.5 });
		specs.push({ x: x + (r() - 0.5) * 6, w: 7 + r() * 5 - centre * 2, seed: 7200 + i, tone: 0.04, fade: 0.12 + centre * 0.34 + r() * 0.06, lean: (r() - 0.5) * 0.015, phase: r() * 6, branches, crown: { n: 20, spread: 44, depth: 128, r: 12 } });
	});
	const img = row(400, 360, { bark: F.farBark, leaf: F.farLeaf }, specs, {});
	floor(img, F.farLeaf, 7400, 16, 0.45, MIST);
	return img;
}

// Mid row (f 0.7, 400 x 480, centred): thick dark mossy trunks with gnarled branches, layered emerald
// leaf clusters and vines; rich at the sides, slimmer and mistier toward the centre behind the pet.
function midTrees() {
	const B = (h, dir, len, leaf, rise) => ({ h, dir, len, leaf, rise });
	const specs = [
		{ x: 34, w: 28, seed: 8201, branches: [B(84, 1, 36, 11), B(176, 1, 42, 12), B(262, 1, 34, 11, 0.55), B(350, 1, 40, 12), B(426, 1, 30, 10)] },
		{ x: 92, w: 21, seed: 8202, fade: 0.04, lean: -0.004, branches: [B(64, -1, 26, 9), B(122, 1, 30, 10), B(212, -1, 28, 10), B(296, 1, 34, 11), B(392, -1, 28, 10)] },
		{ x: 144, w: 14, seed: 8203, tone: 0.04, fade: 0.14, lean: 0.006, branches: [B(50, -1, 18, 7), B(96, 1, 20, 7), B(188, -1, 22, 8), B(278, 1, 20, 8), B(372, -1, 22, 8)] },
		{ x: 188, w: 9, seed: 8204, tone: 0.06, fade: 0.36, branches: [B(150, -1, 16, 6), B(320, 1, 16, 6)] },
		{ x: 228, w: 10, seed: 8205, tone: 0.06, fade: 0.34, lean: 0.004, branches: [B(110, 1, 16, 6), B(256, -1, 18, 7)] },
		{ x: 252, w: 15, seed: 8206, tone: 0.04, fade: 0.14, lean: -0.006, branches: [B(48, 1, 18, 7), B(74, -1, 20, 8), B(160, 1, 22, 8), B(250, -1, 22, 8), B(340, 1, 22, 8)] },
		{ x: 312, w: 21, seed: 8207, fade: 0.04, lean: 0.004, branches: [B(58, 1, 26, 9), B(140, -1, 32, 10), B(226, 1, 28, 10), B(318, -1, 34, 11), B(404, 1, 26, 9)] },
		{ x: 368, w: 28, seed: 8208, branches: [B(96, -1, 38, 12), B(190, -1, 40, 12, 0.55), B(280, -1, 36, 11), B(366, -1, 42, 12), B(440, -1, 30, 10)] },
	];
	for (const s of specs) s.crown = { n: 24, spread: 64, depth: 150, r: 15 };
	const img = row(400, 480, { bark: F.midBark, leaf: F.midLeaf }, specs, { outline: hex("#08140F"), moss: F.moss, vines: true, sprigs: 1.4, mist: hex("#9FD3BE") });
	floor(img, F.midLeaf, 8400, 22, 0.3, hex("#9FD3BE"));
	return img;
}

// Short open boughs that grow inward from the framing trunks at intervals up the climb.
function sideBough() {
	return Lobby.bough(112, 74, { seed: 9301, y0: 58, tipX: 96, tipY: 40, rad: 7, n: 26, vines: 6, vineLen: 8, limbR: 5 });
}

// The Leafcrown canopy sprite (atlas1, uploaded) has a solid core band with ruled top and bottom
// edges. Hems drawn from its own pixels hide them while climbing: lobed crowns over every column whose
// top is the flat band, and hanging leaf clumps (plus vines) along the whole flat underside. Tileable.
const HEM = { top: { y0: 48, h: 48 }, bottom: { y0: 124, h: 48 } };
function canopyHem(canopy, P) {
	const w = canopy.w;
	const top = new Img(w, HEM.top.h, true);
	const bottom = new Img(w, HEM.bottom.h, true);
	const r = rng(9500);
	const coreTop = Math.floor(canopy.h * 0.4);
	const coreBot = Math.ceil(canopy.h * 0.8) - 1;
	for (let x = 0; x < w; x += 3) {
		let first = 0;
		while (first < canopy.h && !canopy.alpha(x, first)) first++;
		if (first < coreTop - 1) continue;
		const rad = 8 + r() * 5;
		blob(top, x + (r() - 0.5) * 4, coreTop + 4 - HEM.top.y0 - r() * 3, rad, P.leafDeep, { seed: 9600 + x, lobes: 8, bump: 0.2, range: 1, base: 0.08 });
	}
	for (let x = 0; x < w; x++) {
		const jag = 3 + Math.floor(noise(x, 0, 6, w / 6, 9501) * 7);
		// Same shade and dither as the canopy's own core fill above its edge, so the hem adds no seam.
		for (let y = coreBot + 1; y <= coreBot + jag; y++) if (!canopy.alpha(x, y)) bottom.set(x, y - HEM.bottom.y0, pick(P.jade, 0.2, x, y));
	}
	for (let i = 0; i < 34; i++) {
		const x = (i / 34) * w + (r() - 0.5) * 6;
		blob(bottom, x, coreBot + 4 + r() * 6 - HEM.bottom.y0, 6 + r() * 6, P.jade, { seed: 9700 + i, lobes: 8, bump: 0.26, range: 0.8, base: -0.04 + r() * 0.08 });
	}
	for (let k = 0; k < 14; k++) vine(bottom, Math.floor(r() * w), coreBot + 10 - HEM.bottom.y0, 8 + Math.floor(r() * 22), 9800 + k);
	return { top, bottom };
}

module.exports = { deepWoods, farTrees, midTrees, sideBough, canopyHem, HEM, F };
