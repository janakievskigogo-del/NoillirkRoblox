// Painters for the Cloudharbor -> Frostspire mountain zone (1,000 m - 8,000 m): left-anchored craggy
// snow peaks lit by a sunset on the right horizon, small far horizon peaks, a three-tone billowing
// cloud sea (white-grey tops, golden-peach rims, purple undersides) with a winding golden path, and
// diagonal sunbeams. Packed into their own atlas (atlas5) so atlases 1-4 never change.
"use strict";
const { Img, pal, hex, rng, clamp, pick, noise, hash2, BAYER } = require("./raster");

const M = {
	// Rock: deep indigo shadow -> slate -> warm sunset-lit rock.
	rock: pal("#14112A", "#1C1838", "#27224A", "#352E5C", "#463A68", "#6A4868", "#9E5E58", "#D07A48", "#F2A05A"),
	// Snow: violet shadow snow -> white -> warm sunset glow.
	snow: pal("#5E5B9C", "#7B78B8", "#A09CD2", "#CBC6E8", "#EEEAF6", "#FFF8EE", "#FFE6C2"),
	// Clouds: purple underside -> mauve -> rose -> golden-peach rim -> white-grey highlight.
	cloud: pal("#2B1E4E", "#3C2964", "#523879", "#6C4A8C", "#8C5E98", "#B57796", "#DB9488", "#F2B37A", "#FFD39A", "#FFEACB", "#F7F3F0"),
	far: pal("#8A6E9E", "#A67E9E", "#C4909C", "#DDA59A", "#F0BE9C"),
};
const smooth = (t) => {
	t = clamp(t, 0, 1);
	return t * t * (3 - 2 * t);
};

// ---------- main peaks (left-anchored) ----------
// A relief height field H(x, y) (elevation toward the viewer) with spurs radiating down from each
// summit, shaded by a sun low on the right horizon. Snow: thick ragged summit caps that break into
// streaks along the spur crests.
const PEAKS = { w: 300, h: 160 };
const PEAK_LIST = [
	// x, summit y, half-width at the sprite bottom (left, right), snow cap depth
	{ x: 30, y: 30, l: 60, r: 64, cap: 30 },
	{ x: 72, y: 62, l: 40, r: 40, cap: 18 },
	{ x: 120, y: 4, l: 118, r: 126, cap: 44 },
	{ x: 160, y: 46, l: 40, r: 44, cap: 20 },
	{ x: 204, y: 40, l: 66, r: 84, cap: 30 },
	{ x: 262, y: 78, l: 56, r: 64, cap: 18 },
];
function profile(p, x) {
	const half = x < p.x ? p.l : p.r;
	return p.y + (Math.abs(x - p.x) / half) * (PEAKS.h - p.y) * 1.05;
}
function peakTop(x) {
	let top = Infinity;
	let owner = PEAK_LIST[0];
	for (const p of PEAK_LIST) {
		const t = profile(p, x);
		if (t < top) (top = t), (owner = p);
	}
	// Craggy skyline: shoulders and notches, kept sharp right at the summits.
	const away = clamp(Math.abs(x - owner.x) / 10, 0, 1);
	return top + ((noise(x, 0, 8, 0, 61) - 0.5) * 9 + (noise(x, 0, 2.5, 0, 62) - 0.5) * 3) * away;
}
function ridged(x, y, cell, seed) {
	const n = noise(x, y, cell, 0, seed);
	return 1 - Math.abs(n * 2 - 1);
}
function ownerAt(x, y) {
	let best = Infinity;
	let owner = PEAK_LIST[0];
	for (const p of PEAK_LIST) {
		// The nearest summit "above" this point owns it (smallest profile depth).
		const d = y - profile(p, x);
		const score = -d + (y < p.y ? 1e3 : 0);
		if (score < best) (best = score), (owner = p);
	}
	return owner;
}
function heightAt(x, y) {
	const p = ownerAt(x, y);
	const half = x < p.x ? p.l : p.r;
	const base = -Math.abs(x - p.x) / half * 60;
	// Spurs radiate from the summit: ridged noise in the angle around it.
	const ang = Math.atan2(x - p.x, y - p.y + 6);
	const depth = clamp((y - p.y) / 70, 0, 1);
	const spur = ridged(ang * 8, y * 0.03, 1, 63) * 12 + ridged(ang * 19, y * 0.07, 1, 64) * 5 + ridged(x, y, 7, 65) * 2.5;
	return { h: base + spur * (0.35 + depth), p, spur: spur / 19.5 };
}
function peaks() {
	const { w, h } = PEAKS;
	const img = new Img(w, h);
	const top = [];
	for (let x = 0; x < w; x++) top[x] = peakTop(x);
	for (let x = 0; x < w; x++)
		for (let y = Math.max(0, Math.floor(top[x])); y < h; y++) {
			const c = heightAt(x, y);
			const dx = heightAt(x + 1, y).h - heightAt(x - 1, y).h;
			const dy = heightAt(x, y + 1).h - heightAt(x, y - 1).h;
			// Sun low on the right horizon: faces whose height falls toward +x face it.
			const light = clamp(0.5 + (-dx * 0.75 - dy * 0.25) * 0.5, 0, 1);
			const sun = light > 0.52;
			const below = y - c.p.y;
			const edgeDepth = y - top[x];
			// Summit cap with a ragged lower edge, breaking into streaks along spur crests.
			const capEdge = c.p.cap * (0.75 + noise(x, 0, 5, 0, 66) * 0.5);
			const inCap = below < capEdge;
			const capFade = below < capEdge * 1.6 && c.spur > 0.55 + (below - capEdge) / capEdge * 0.5;
			const streak = c.spur > 0.72 + clamp(below / 140, 0, 1) * 0.2 && noise(x, y, 4, 0, 67) > 0.3 && below < 125;
			const ledge = !sun && noise(x * 2, y, 3, 0, 68) > 0.8 && below < 100; // snow ledges on shaded faces
			const snowy = (inCap && noise(x, y, 2.5, 0, 69) > 0.12) || capFade || streak || ledge;
			const haze = smooth((y - (h - 46)) / 46);
			let col;
			if (snowy) col = pick(M.snow, sun ? 0.58 + light * 0.42 : 0.12 + light * 0.7, x, y);
			else {
				let v = 0.08 + light * 0.86 + (hash2(x, y, 70) - 0.5) * 0.08;
				if (edgeDepth < 2 && sun) v += 0.1;
				col = pick(M.rock, v, x, y);
			}
			if (haze > 0) col = col.map((ch, k) => ch + ([96, 66, 132][k] - ch) * haze * 0.75);
			img.set(x, y, col);
		}
	// Thin warm rim along sunlit skyline edges.
	for (let x = 1; x < w; x++) {
		const t = Math.ceil(top[x]);
		if (t >= 0 && t < h && top[x] >= top[x - 1]) img.set(x, t, M.snow[6]);
	}
	return img;
}

// ---------- far horizon peaks (right) ----------
function farPeaks(w, h) {
	const img = new Img(w, h);
	const list = [];
	const r = rng(707);
	for (let i = 0; i < 9; i++) list.push({ x: 20 + i * (w - 30) / 8 + (r() - 0.5) * 12, y: 6 + r() * 20, s: 1.2 + r() * 1.4 });
	for (let x = 0; x < w; x++) {
		let top = h;
		let owner = list[0];
		for (const p of list) {
			const t = p.y + Math.abs(x - p.x) * p.s * 0.45;
			if (t < top) (top = t), (owner = p);
		}
		top += (noise(x, 0, 3, 0, 71) - 0.5) * 2;
		for (let y = Math.max(0, Math.floor(top)); y < h; y++) {
			const lit = x > owner.x;
			const fade = (y - top) / (h - top + 1);
			let v = (lit ? 0.72 : 0.38) + fade * 0.25 + (x / w) * 0.15;
			if (y - owner.y < 4 && y - top < 3) v += 0.2; // pale snow tips
			img.set(x, y, pick(M.far, v, x, y));
		}
	}
	return img;
}

// ---------- billowing cloud sea ----------
// One puff, lit from the upper right: deep purple underside, rose-to-peach rim, white-grey top.
function puff(img, cx, cy, r, seed, base, squash = 0.82) {
	const lx = 0.6;
	const ly = -0.8;
	const ry = r * squash;
	img.shade(cx - r - 1, cy - ry - 1, cx + r + 1, cy + ry + 1, (x, y) => {
		const dx = (x + 0.5 - cx) / r;
		const dy = (y + 0.5 - cy) / ry;
		const ang = Math.atan2(dy, dx);
		const edge = 0.92 + 0.08 * hash2(Math.floor((ang + 4) * 5), seed, 9);
		const d2 = dx * dx + dy * dy;
		if (d2 > edge * edge) return null;
		const facing = dx * lx + dy * ly; // -1 away from the sun .. 1 toward it
		let v = 0.46 + facing * 0.36 + base;
		if (dy > 0.05) v -= dy * 0.42; // shadowed underside
		if (d2 > 0.6 && facing > 0.1) v += 0.14; // golden rim
		if (facing > 0.55 && d2 < 0.5) v += 0.1; // white-grey highlight
		v += (hash2(x, y, seed) - 0.5) * 0.04;
		return pick(M.cloud, v, x, y);
	});
}
// A cauliflower cumulus heap: a broad base puff with smaller puffs stacked along its crown.
function heap(img, cx, cy, size, seed, base) {
	const r = rng(seed);
	puff(img, cx, cy, size, seed, base - 0.08, 0.62);
	const n = 3 + Math.floor(r() * 3);
	for (let i = 0; i < n; i++) {
		const t = (i + 0.5) / n;
		const px = cx + (t - 0.5) * size * 1.5 + (r() - 0.5) * size * 0.2;
		const rise = Math.sin(t * Math.PI) * size * 0.55;
		const pr = size * (0.38 + Math.sin(t * Math.PI) * 0.3) * (0.85 + r() * 0.3);
		puff(img, px, cy - rise * 0.6 - size * 0.12, pr, seed + i * 7, base + 0.02 + t * 0.04);
	}
}
function cloudSea(w, h, seed, o = {}) {
	const img = new Img(w, h, !!o.wrap);
	const r = rng(seed);
	if (o.floor) o.floor(img);
	for (const row of o.rows) {
		const n = Math.max(2, Math.round(w / (row.r * 1.7)));
		for (let i = 0; i < n; i++) {
			const x = ((i + 0.2 + r() * 0.6) / n) * w;
			const y = row.y + (r() - 0.5) * row.jitter;
			const path = o.path ? o.path(x, y) : 0;
			if (path > 0.3) continue; // keep the path open
			const size = row.r * (0.6 + r() * 0.8) * (1 - path * 0.5);
			const sunSide = o.sunRamp ? (x / w) * o.sunRamp : 0;
			heap(img, x, y, size, seed + i * 31 + row.y * 7, row.base + sunSide + path * 0.2);
		}
	}
	if (o.fillFrom !== undefined)
		for (let x = 0; x < w; x++)
			for (let y = o.fillFrom; y < h; y++) if (!img.alpha(x, y)) img.set(x, y, pick(M.cloud, 0.1 + (hash2(x, y, seed) - 0.5) * 0.06, x, y));
	return img;
}
// The winding path: from the lower centre-right it narrows up toward the far horizon on the right.
function pathCentre(y, h) {
	const t = clamp(1 - y / h, 0, 1); // 0 at the sprite bottom, 1 at the top
	return 236 + t * 170 + Math.sin(t * 4.2 + 0.4) * 34;
}
function pathHalf(y, h) {
	return 62 - clamp(1 - y / h, 0, 1) * 50;
}
function midPath(x, y) {
	return smooth(1 - Math.abs(x - pathCentre(y, 100)) / pathHalf(y, 100));
}
// Golden, flatter cloud floor along the path (sun-lit streaks with small low puffs).
function pathFloor(img) {
	for (let y = 4; y < img.h; y++) {
		const c = pathCentre(y, img.h);
		const half = pathHalf(y, img.h) * 1.1;
		for (let x = Math.floor(c - half); x <= c + half; x++) {
			const u = Math.abs(x + 0.5 - c) / half;
			if (u > 1) continue;
			const t = 1 - y / img.h;
			let v = 0.95 - u * 0.3 - (1 - t) * 0.08;
			if (noise(x * 0.4, y * 2, 4, 0, 851) > 0.62) v += 0.08;
			if (noise(x * 0.5, y * 2.4, 3, 0, 852) < 0.3) v -= 0.14;
			img.set(x, y, pick(M.cloud, v, x, y));
		}
		if (y % 5 === 0) puff(img, c + Math.sin(y) * half * 0.5, y, 2 + (y / img.h) * 5, 860 + y, 0.28, 0.6);
	}
}
function seaFar() {
	return cloudSea(400, 70, 811, {
		wrap: true,
		rows: [
			{ y: 16, r: 6, base: 0.3, jitter: 3 },
			{ y: 28, r: 8, base: 0.24, jitter: 3 },
			{ y: 42, r: 10, base: 0.16, jitter: 4 },
			{ y: 56, r: 12, base: 0.08, jitter: 4 },
		],
		fillFrom: 60,
	});
}
function seaMid() {
	return cloudSea(480, 100, 823, {
		sunRamp: 0.14,
		path: midPath,
		floor: pathFloor,
		rows: [
			{ y: 18, r: 10, base: 0.1, jitter: 4 },
			{ y: 34, r: 13, base: 0.04, jitter: 5 },
			{ y: 52, r: 16, base: -0.02, jitter: 6 },
			{ y: 72, r: 19, base: -0.06, jitter: 6 },
			{ y: 94, r: 22, base: -0.1, jitter: 4 },
		],
		fillFrom: 92,
	});
}
function seaNear() {
	return cloudSea(400, 84, 837, {
		wrap: true,
		rows: [
			{ y: 34, r: 22, base: 0.0, jitter: 8 },
			{ y: 60, r: 26, base: -0.08, jitter: 8 },
			{ y: 86, r: 28, base: -0.14, jitter: 4 },
		],
		fillFrom: 76,
	});
}

// ---------- sunbeams from the upper right ----------
function mtBeams(w, h) {
	const img = new Img(w, h);
	const gold = hex("#FFE2A6");
	const beams = [[300, 22, 0.16], [352, 12, 0.13], [398, 28, 0.17], [450, 14, 0.12], [500, 24, 0.15]];
	for (let y = 0; y < h; y++)
		for (let x = 0; x < w; x++) {
			let a = 0;
			for (const [x0, bw, peak] of beams) {
				const d = Math.abs(x + 0.5 - (x0 - y * 0.62)) / (bw / 2);
				if (d < 1) a = Math.max(a, peak * (1 - d * d));
			}
			const fade = clamp(y / 20, 0, 1) * Math.pow(clamp((h - y) / (h * 0.75), 0, 1), 0.8);
			const q = Math.floor(clamp(a * fade, 0, 1) * 10 + BAYER[y % 4][x % 4]) / 10;
			if (q > 0) img.set(x, y, gold, Math.round(q * 255));
		}
	return img;
}

// Sunset sky stops (screen fraction from the top) drawn over the base sky through this zone.
const SUNSET = {
	stops: [
		[0, "#1F2360"],
		[0.2, "#4A3C8C"],
		[0.36, "#B85E86"],
		[0.46, "#EE8A66"],
		[0.55, "#FFC06A"],
		[1, "#FFE2A4"],
	],
};

module.exports = { M, PEAKS, peaks, farPeaks, seaFar, seaMid, seaNear, mtBeams, SUNSET };
