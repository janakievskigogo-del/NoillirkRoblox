// Painters for the Quilted Vale's horizon and its treetop hem (Leafcrown -> Quilted Vale, ~150-1,000 m):
//   valeHills  - soft, rounded sunlit far hills right behind the vale's own hazy skyline (no ridgelines)
//   skyGlow    - a warm cream horizon glow (smooth alpha, not dithered) behind the clouds
//   cumulusBand- tileable heaps of rounded cumulus with cream highlights and lavender-grey shadows
//   puff       - free-floating cumulus in the same palette (they drift across the valley sky)
//   balloon    - small striped hot-air balloons that drift and bob over the fields
//   valeFringe - a row of rounded multi-tone emerald treetops riding on the vale's bottom edge, so the
//                village never shows a cut-off line while the climber rises out of the canopy
// Everything is deterministic and packs with the forest group (atlas6), so uploaded atlases never change.
"use strict";
const { Img, pal, hex, rng, clamp, pick, noise, hash2, blob } = require("./raster");
const { P } = require("./art");

const S = {
	// Cumulus: lavender-grey shadow -> cool lilac -> pearl -> warm cream highlight.
	cloud: pal("#A6A0C2", "#BBB5D3", "#D0CAE2", "#E3DDEB", "#F2ECEC", "#FBF5EB", "#FFFBF1"),
	// Far hills: hazy sage behind, sunlit spring green in front (both soft and light: distance).
	hillBack: pal("#9CC8A8", "#A8D0B0", "#B4D8B8", "#C1E0C1", "#CDE7CA"),
	hillFront: pal("#78B47A", "#86BE84", "#95C88E", "#A4D198", "#B4DAA4", "#C3E2B0"),
	glow: hex("#FFEBC6"),
	wicker: pal("#5A3A22", "#7A5230", "#9A6C40"),
	rope: hex("#5C4A3C"),
};
const TAU = Math.PI * 2;

// Rolling far hills (tileable): two soft layers with smooth sine-sum crests, a 1 px sunlit rim and a
// gentle top-lit gradient; no noise on the outline, so the skyline never looks jagged.
function valeHills(w, h) {
	const img = new Img(w, h, true);
	const back = (x) => h * 0.16 + Math.sin((x / w) * TAU * 2 + 0.6) * 4.5 + Math.sin((x / w) * TAU * 5 + 2.1) * 2;
	const front = (x) => h * 0.42 + Math.sin((x / w) * TAU * 3 + 1.7) * 5 + Math.sin((x / w) * TAU * 7 + 0.3) * 1.6;
	for (let x = 0; x < w; x++) {
		const tb = Math.round(back(x));
		for (let y = tb; y < h; y++) {
			const d = y - tb;
			const v = d === 0 ? 0.98 : 0.82 - d / 22 + (noise(x, y, 9, w / 9, 61) - 0.5) * 0.12;
			img.set(x, y, pick(S.hillBack, v, x, y));
		}
		const tf = Math.round(front(x));
		for (let y = tf; y < h; y++) {
			const d = y - tf;
			let v = d === 0 ? 0.98 : d === 1 ? 0.86 : 0.74 - d / 30 + (noise(x, y, 7, w / 7, 62) - 0.5) * 0.14;
			// Faint field strips on the front hills (soft, so they read as distance).
			if (d > 3 && (Math.floor((y + Math.sin(x / 13) * 2) / 4) + Math.floor(x / 37)) % 5 === 0) v += 0.08;
			img.set(x, y, pick(S.hillFront, v, x, y));
		}
	}
	// A few tiny distant trees on the front crest.
	const r = rng(6301);
	for (let i = 0; i < 14; i++) {
		const x = Math.floor(r() * w);
		const y = Math.round(front(x)) + 1 + Math.floor(r() * 3);
		blob(img, x, y - 1, 1.6 + r() * 1.2, P.field, { seed: 6310 + i, lobes: 5, bump: 0.15, range: 0.7, base: 0.05, grain: 0.05 });
	}
	return img;
}

// Warm cream glow (tileable, smooth per-row alpha): transparent at the top, strongest at the bottom.
function skyGlow(w, h, peak) {
	const img = new Img(w, h, true);
	for (let y = 0; y < h; y++) {
		const t = y / (h - 1);
		const a = Math.round(peak * t * t * (3 - 2 * t) * 255);
		if (a > 0) for (let x = 0; x < w; x++) img.set(x, y, S.glow, a);
	}
	return img;
}

// One cumulus heap: a broad flat-based body built from overlapping round domes (tall in the middle).
function heap(img, cx, base, width, height, seed, light = 0) {
	const r = rng(seed);
	const n = Math.max(3, Math.round(width / 9));
	const domes = [];
	for (let i = 0; i < n; i++) {
		const t = (i + 0.5) / n;
		const swell = Math.sin(t * Math.PI);
		const rad = (height * 0.38) * (0.55 + swell * 0.6) * (0.85 + r() * 0.3);
		domes.push({ x: cx - width / 2 + t * width + (r() - 0.5) * 4, y: base - rad * 0.8 - swell * height * 0.18, r: rad });
	}
	// Back domes first, the crown last, so highlights sit on top.
	domes.sort((a, b) => b.y - a.y);
	for (const d of domes)
		blob(img, d.x, d.y, d.r, S.cloud, { seed: seed + Math.floor(d.x * 7), bump: 0.05, lobes: 6, grain: 0.05, lx: -0.35, ly: -1, base: 0.15 + light, range: 0.9 });
	// Flat lavender-grey underside.
	for (let x = Math.floor(cx - width / 2 - 2); x <= cx + width / 2 + 2; x++)
		for (let y = Math.floor(base - 5); y < base; y++)
			if (img.alpha(x, y) && img.alpha(x, y - 1)) img.set(x, y, pick(S.cloud, 0.12 + (base - y) * 0.05 + light, x, y));
}

// Tileable band of cumulus heaps (bottom solid: it is always tucked behind the far hills).
function cumulusBand(w, h) {
	const img = new Img(w, h, true);
	const specs = [
		// [centre x, base y, width, height, seed, light]
		[30, h - 10, 70, 40, 6401, 0],
		[118, h - 14, 92, 52, 6402, 0.04],
		[206, h - 9, 60, 30, 6403, -0.02],
		[282, h - 13, 104, 56, 6404, 0.05],
		[366, h - 10, 66, 36, 6405, 0],
		// Lower, shadowed heaps in front (they join the band into one bank behind the hills).
		[76, h - 2, 80, 26, 6411, -0.04],
		[170, h - 1, 90, 24, 6412, -0.05],
		[250, h - 2, 70, 22, 6413, -0.04],
		[338, h - 1, 96, 26, 6414, -0.05],
	];
	for (const [cx, base, width, height, seed, light] of specs) heap(img, cx, base, width, height, seed, light);
	for (let x = 0; x < w; x++) for (let y = h - 7; y < h; y++) if (!img.alpha(x, y)) img.set(x, y, pick(S.cloud, 0.3, x, y));
	return img;
}

// A free cumulus puff (centred heap with a little companion).
function puff(w, h, seed) {
	const img = new Img(w, h);
	heap(img, w * 0.55, h - 3, w * 0.7, h * 0.95, seed, 0.03);
	heap(img, w * 0.22, h - 3, w * 0.34, h * 0.55, seed + 1, -0.02);
	return img;
}

// Striped hot-air balloon (envelope, shaded right side, ropes, wicker basket), ~13 x 21.
function balloon(a, b, seed) {
	const w = 13;
	const h = 21;
	const img = new Img(w, h);
	const ca = pal(...a);
	const cb = pal(...b);
	const cx = 6.5;
	const cy = 6.5;
	img.shade(0, 0, w - 1, 14, (x, y) => {
		const dx = (x + 0.5 - cx) / 6.3;
		const dy = (y + 0.5 - cy) / 6.6;
		// Teardrop: round top, tapering toward the mouth.
		const taper = dy > 0 ? 1 - dy * 0.42 : 1;
		if (dx * dx + dy * dy > 1 || Math.abs(dx) > taper) return null;
		const stripe = Math.floor((Math.asin(clamp(dx / Math.max(0.2, taper), -1, 1)) / Math.PI + 0.5) * 6) % 2;
		const v = 0.62 - dx * 0.38 - dy * 0.16 + (hash2(x, y, seed) - 0.5) * 0.06;
		return pick(stripe ? cb : ca, v, x, y);
	});
	// Mouth band, ropes and basket.
	for (let x = 4; x <= 8; x++) img.set(x, 13, pick(cb, 0.2, x, 13));
	img.set(4, 15, S.rope);
	img.set(8, 15, S.rope);
	img.set(4, 16, S.rope);
	img.set(8, 16, S.rope);
	for (let y = 17; y <= 19; y++) for (let x = 4; x <= 8; x++) img.set(x, y, S.wicker[y === 17 ? 2 : x === 8 ? 0 : 1]);
	img.set(5, 20, S.wicker[0]);
	img.set(7, 20, S.wicker[0]);
	return img;
}

// Treetop hem riding on the vale's bottom edge (tileable). Rows 0-~12: rounded crowns in sunlit valley
// greens; then a solid, deepening body that merges into the canopy's jade core below.
function valeFringe(w, h) {
	const img = new Img(w, h, true);
	const r = rng(6501);
	// Deep body (pure leaf texture, no hard edges).
	for (let x = 0; x < w; x++)
		for (let y = 14; y < h; y++) {
			const t = (y - 14) / (h - 14);
			img.set(x, y, pick(P.jade, 0.62 - t * 0.5 + (noise(x, y, 4, w / 4, 6502) - 0.5) * 0.3, x, y));
		}
	// Lower crowns (deep), mid crowns (emerald), top crowns (sunlit), each row overlapping the one behind.
	const rows = [
		{ y: h * 0.72, n: 26, rmin: 7, rmax: 12, p: P.jade, range: 0.8, base: 0 },
		{ y: h * 0.44, n: 24, rmin: 8, rmax: 13, p: P.leafDeep, range: 0.85, base: 0.02 },
		{ y: 15, n: 20, rmin: 7, rmax: 12, p: P.leafDeep, range: 1, base: 0.1 },
	];
	for (const row of rows)
		for (let i = 0; i < row.n; i++) {
			const rad = row.rmin + r() * (row.rmax - row.rmin);
			const x = ((i + 0.2 + r() * 0.6) / row.n) * w;
			blob(img, x, row.y + (r() - 0.5) * 5, rad, row.p, { seed: 6510 + Math.floor(x * 13) + i, lobes: 8, bump: 0.2, range: row.range, base: row.base, squash: 0.82 });
		}
	// A few blossoms and lime sprigs on the sunlit tops.
	for (let i = 0; i < 18; i++) {
		const x = Math.floor(r() * w);
		const y = 4 + Math.floor(r() * 12);
		if (img.alpha(x, y) && img.alpha(x, y - 2)) img.set(x, y, hex(i % 3 ? "#A9E07A" : "#FFE9A0"));
	}
	return img;
}

module.exports = { S, valeHills, skyGlow, cumulusBand, puff, balloon, valeFringe };
