// Painters for the Cloudharbor -> Frostspire mountain zone (~1,000 m - 8,000 m), packed into atlas7:
//   farRange    - soft, hazy peach-mauve and lavender peaks on the far right horizon
//   seaFar      - the far, luminous cloud floor under the horizon (tiles and drifts)
//   massif      - the left-anchored multi-peaked snow massif: sharp pyramidal ridges, thick summit snow,
//                 snow-filled gullies and a winding switchback trail, lit by the low sun on the right
//   seaMid      - the middle cloud sea: billows piled around the massif's feet, opening on the right into a
//                 sweeping cloud valley toward the horizon
//   cliffsBack  - the far stepped cliff tier (centre): stratified rock, snow shelves, alpine pines, mist,
//                 rising out of its own cloud skirt
//   cliffsFront - the near two-step cliff tier (left) with pines and mist, and the big foreground billows
// One light for everything: the sun low on the right horizon, a little above. Right-facing slopes catch
// warm golden-peach rim light, left-facing walls fall into cool slate-indigo shadow. Clouds are built
// from round billows shaded in three tones (ivory-cream tops, golden-peach midtones, dusty lavender
// undersides), with a crisp crease wherever a front billow overlaps the one behind it.
"use strict";
const { Img, pal, hex, rng, clamp, noise, hash2 } = require("./raster");

const mixc = (a, b, t) => a.map((v, k) => Math.round(v + (b[k] - v) * t));
const smooth = (t) => {
	t = clamp(t, 0, 1);
	return t * t * (3 - 2 * t);
};
const norm = (v) => {
	const l = Math.hypot(...v);
	return v.map((x) => x / l);
};
// x right, y down, z toward the viewer.
const LIGHT = norm([0.66, -0.46, 0.6]);
// The same sun grazing the rock faces (lower, more from the side), so facets turned toward it blaze and
// the ones turned away fall into shadow.
const ROCK_LIGHT = norm([0.8, -0.42, 0.4]);

const P = {
	// Three-tone sunset cumulus: lavender-purple shadow -> dusty rose -> golden peach -> ivory cream.
	cloud: pal("#4E4262", "#5C4D6E", "#6D5A7B", "#7E6887", "#9A7589", "#B98586", "#D69974", "#EBB88A", "#F5CFA0", "#FDE8C8", "#FFF7E6"),
	// One rock ramp from the cool shadow side through the rose terminator to the warm sunlit side.
	rock: pal("#1B1E33", "#242840", "#2B304A", "#363C59", "#444C6E", "#534E6E", "#644F66", "#76565F", "#88605B", "#9A6B5A", "#AC7A5F", "#BE8B68", "#CC9A72"),
	// The low sun's rim on crests that face it.
	rim: pal("#E9C46A", "#F4A261", "#FAD2A5"),
	// Snow: shaded blue-lavender -> white summit caps -> peach sunset rim.
	snow: pal("#4F5784", "#5F6794", "#737BA6", "#8890B8", "#9EA5C9", "#B4BAD7", "#C9CEE3", "#D9DEEA", "#E2E8F0", "#EFF2F7", "#F8FAFC", "#FFF6EC", "#FDE6CC", "#FAD2A5"),
	// Stratified cliff rock (charcoal-brown, slate) with the sun's warm edge on the right.
	strata: pal("#1E1A24", "#2F2A33", "#3B3440", "#4A404B", "#5A4D58", "#6B5B63", "#7F6B70", "#987D7C", "#B48F86", "#D3A893"),
	shelf: pal("#8F9AB5", "#AEB8CD", "#CBD5E1", "#E2E8F0", "#F1F5F9", "#FFF6EC"),
	pine: pal("#10261A", "#1B3B2B", "#28543C", "#3B6E4C", "#4E875C"),
	trunk: hex("#3A2A2A"),
	// Far horizon ranges: hazy peach-mauve (front) and lavender (back).
	far: pal("#9A6D80", "#A67582", "#B98088", "#C88A7E", "#D89C82", "#E5AF8E", "#F0C6A6"),
	farBack: pal("#A88AA6", "#B697B0", "#C3A2B4", "#CFAEB6", "#DCBBB6"),
};
const HAZE = hex("#B88FA2"); // aerial perspective on the peaks further back
const MIST = hex("#CDA9BB"); // the massif's feet dissolving into the cloud sea
const HORIZON = hex("#F4C792"); // the luminous horizon behind the far floor

// Crisp palette pick: flat bands with a one-pixel checker dither only where two bands meet.
function band(p, v, x, y, d = 0.14) {
	v = clamp(v, 0, 0.9999) * (p.length - 1);
	const i = Math.floor(v);
	const f = v - i;
	let j = i;
	if (f > 0.5 + d) j = i + 1;
	else if (f > 0.5 - d) j = (x + y) & 1 ? i + 1 : i;
	return p[Math.min(p.length - 1, j)];
}
function fbm(x, y, cell, seed, octaves = 3) {
	let sum = 0;
	let amp = 1;
	let total = 0;
	for (let i = 0; i < octaves; i++) {
		sum += noise(x, y, cell, 0, seed + i * 17) * amp;
		total += amp;
		amp *= 0.5;
		cell /= 2;
	}
	return sum / total;
}
// Tileable value noise (period w in pixels; cell must divide w).
const wnoise = (x, y, cell, w, seed) => noise(x, y, cell, w / cell, seed);

// ---------- three-tone billows ----------
// A cumulus mass, lit as one volume: its top catches the low sun (ivory cream), its body turns golden
// peach, its lower part sinks into dusty lavender shadow, and the side toward the sun stays brighter.
// Its skyline is a crest of round bulges (cauliflower), the body under them comes down solid to a flat
// base (hidden by the row in front), and a few front bulges lower down show their sunlit upper-right
// edges against the darker body behind, so the mass reads as billows stacked in depth. Bulges are
// painted back to front; the last bulge covering a pixel owns it. A one-pixel ivory silver lining runs
// along the sunlit skyline, and a darker crease marks a front bulge's shaded edge over the one behind.
// bulges: [{ x, y, r }] in paint order; cols: [{ x0, x1, y }] body columns (solid from y down to base).
function lobes(img, bulges, cols, o) {
	const sq = o.sq ?? 0.9;
	const base = o.base;
	let x0 = Infinity, x1 = -Infinity, top = Infinity;
	for (const b of bulges) {
		x0 = Math.min(x0, b.x - b.r - 1), x1 = Math.max(x1, b.x + b.r + 1), top = Math.min(top, b.y - b.r * sq);
	}
	const owner = (x, y) => {
		let hit = -1;
		for (let i = 0; i < bulges.length; i++) {
			const b = bulges[i];
			const dx = x + 0.5 - b.x;
			const dy = (y + 0.5 - b.y) / sq;
			if (dx * dx + dy * dy <= b.r * b.r * b.k * b.k) hit = i;
		}
		return hit;
	};
	// Body columns taper in toward the base, so a mass's lower corners are rounded off, never boxy.
	const body = (x, y) => {
		for (const c of cols) {
			if (y < c.y) continue;
			const t = (y - c.y) / Math.max(1, base - c.y);
			const hw = c.hw * (1 - 0.32 * t * t);
			if (Math.abs(x + 0.5 - c.x) <= hw) return true;
		}
		return false;
	};
	const inMass = (x, y) => y <= base && (owner(x, y) >= 0 || body(x, y));
	for (const b of bulges) b.k = 1 - 0.07 * hash2(Math.round(b.x * 3), Math.round(b.y * 3), o.seed ?? 3);
	const span = Math.max(1, base - top);
	const writes = [];
	for (let y = Math.floor(top); y <= base; y++)
		for (let x = Math.floor(x0); x <= Math.ceil(x1); x++) {
			const i = owner(x, y);
			if (i < 0 && !body(x, y)) continue;
			const fall = clamp((y - top) / span, 0, 1);
			const side = clamp((x - (x0 + x1) / 2) / (x1 - x0), -0.5, 0.5);
			let v = 0.26 + 0.62 * (1 - fall) ** 1.3 + side * 0.16 + (o.tone ?? 0);
			if (i >= 0) {
				const b = bulges[i];
				const dx = (x + 0.5 - b.x) / (b.r * b.k);
				const dy = (y + 0.5 - b.y) / (b.r * b.k * sq);
				const nz = Math.sqrt(Math.max(0, 1 - dx * dx - dy * dy));
				const lit = dx * LIGHT[0] + dy * LIGHT[1] + nz * LIGHT[2];
				v += (lit - 0.42) * 0.32;
				// A front bulge's shaded edge over a bulge behind it: a thin darker crease.
				const r2 = dx * dx + dy * dy;
				if (r2 > 0.8 && lit < 0.35 && owner(x - 1, y + 1) !== i && inMass(x - 1, y + 1)) v -= 0.12;
				// Silver lining where the sunlit skyline meets open sky.
				if (lit > 0.4 && (!inMass(x, y - 1) || !inMass(x + 1, y - 1)) && img.alpha(x, y - 1) < 200) v += 0.13;
			} else v -= 0.08;
			writes.push([x, y, v]);
		}
	for (const [x, y, v] of writes) {
		let c = band(o.pal ?? P.cloud, v, x, y);
		if (o.haze) c = mixc(c, o.haze[0], o.haze[1]);
		img.set(x, y, c);
	}
}
// A cumulus mass of width w and height h on a flat base: a crest of round bulges (bigger toward the
// mass's peak), the body under them, and two or three front bulges lower down.
function cumulus(img, cx, base, w, h, seed, o = {}) {
	const r = rng(seed);
	const peak = clamp(0.5 + (o.lean ?? 0) + (r() - 0.5) * 0.4, 0.22, 0.78);
	const crest = [];
	const cols = [];
	let t = 0.04 + r() * 0.04;
	while (t < 0.96) {
		const hump = Math.exp(-(((t - peak) / 0.34) ** 2));
		const rad = h * (0.16 + 0.2 * hump) * (0.8 + r() * 0.4);
		const lift = h * (0.5 + 0.5 * hump) * (0.92 + r() * 0.16);
		const x = cx - w / 2 + t * w;
		crest.push({ x, y: base - lift + rad * (o.sq ?? 0.9), r: rad });
		cols.push({ x, hw: rad * 0.95, y: Math.round(base - lift + rad * (o.sq ?? 0.9)) });
		t += (rad * 1.25) / w;
	}
	// Paint the crest from the edges in toward the peak, so the taller middle bulges overlap their
	// neighbours; then the front bulges, upper ones first.
	crest.sort((a, b) => Math.abs(b.x - (cx - w / 2 + peak * w)) - Math.abs(a.x - (cx - w / 2 + peak * w)));
	// Front billows lower down (left out on far, flat banks).
	const front = [];
	for (const [lift, size, step] of o.front === false ? [] : [[0.34, 0.33, 0.66]]) {
		let ft = 0.1 + r() * 0.12;
		while (ft < 0.9) {
			const rad = h * size * (0.85 + r() * 0.3);
			front.push({ x: cx - w / 2 + ft * w, y: base - h * lift + (r() - 0.5) * h * 0.08, r: rad });
			ft += (h * step * (0.85 + r() * 0.4)) / w;
		}
	}
	// Cauliflower: every big bulge carries a few small bumps along its upper rim, painted right after it.
	const sq = o.sq ?? 0.9;
	const ordered = [];
	for (const b of crest.concat(front)) {
		ordered.push(b);
		if (b.r < 4) continue;
		const k = Math.round(b.r / 2.6);
		for (let j = 0; j < k; j++) {
			const a = -Math.PI * (0.1 + (0.8 * (j + 0.5 + (r() - 0.5) * 0.6)) / k);
			const br = b.r * (0.2 + r() * 0.12);
			ordered.push({ x: b.x + Math.cos(a) * b.r * 0.84, y: b.y + Math.sin(a) * b.r * sq * 0.84, r: br });
		}
	}
	lobes(img, ordered, cols, { ...o, base: Math.round(base), seed });
}
// Close any gap left under a cloud skyline with deep cloud body (never sky).
function fillUnder(img, from, v, x0 = 0, x1 = img.w - 1, haze) {
	for (let x = x0; x <= x1; x++) {
		let top = 0;
		while (top < img.h && img.alpha(x, top) < 200) top++;
		for (let y = Math.max(top, from); y < img.h; y++)
			if (img.alpha(x, y) < 200) {
				let c = band(P.cloud, v + (fbm(x, y, 8, 9100) - 0.5) * 0.14, x, y);
				if (haze) c = mixc(c, haze[0], haze[1]);
				img.set(x, y, c);
			}
	}
}
// Rows of cumulus masses from far (small, flattened, hazy) to near (big, full contrast). rows: [{ y, size,
// haze, tone, gap, x0, x1, skip(x, y) }]; each mass's width is 2 - 3.4 times its height.
function sea(img, rows, seed, o = {}) {
	const r = rng(seed);
	for (const row of rows) {
		let x = (row.x0 ?? -row.size) + r() * row.size * 0.8;
		const x1 = row.x1 ?? img.w + row.size;
		while (x < x1) {
			const h = row.size * (0.82 + r() * 0.36);
			const [wa, wb] = row.wide ?? [1.9, 3.1];
			const w = h * (wa + r() * (wb - wa));
			const base = row.y + (r() - 0.5) * row.size * 0.35;
			if (!row.skip || !row.skip(x, base)) {
				const haze = row.haze ? [o.hazeCol ?? HORIZON, row.haze] : undefined;
				cumulus(img, x, base, w, h, seed * 131 + Math.floor(x * 3 + base * 7), { sq: row.sq, tone: row.tone, haze, depth: row.depth, front: row.front });
			}
			x += w * ((row.gap ?? 0.55) + r() * 0.25);
		}
	}
}

// ---------- far horizon ranges (right) ----------
// Two soft ranges, the back one paler lavender; pointed summits with a lit right flank, a faint snow
// cap on the tallest, and no outlines (they sit deep in the haze).
const FAR_HAZE = hex("#C88A7E");
const FAR_BACK = hex("#D89C82");
function farRange(w = 240, h = 44) {
	const img = new Img(w, h);
	const owner = new Int8Array(w * h).fill(-1);
	const normals = new Float32Array(w * h * 3);
	const mist = [18, 22, 0.55, HORIZON];
	const peaks = [
		{ x: 24, y: 24, sl: 1.5, sr: 1.7, lean: 0.1, dist: 1.05, cap: 0.18, seed: 91, haze: FAR_BACK, mist, bottom: h },
		{ x: 206, y: 20, sl: 1.4, sr: 1.6, lean: 0.12, dist: 1.05, cap: 0.2, seed: 92, haze: FAR_BACK, mist, bottom: h },
		{ x: 96, y: 18, sl: 1.3, sr: 1.55, lean: 0.1, dist: 0.9, cap: 0.22, seed: 93, haze: FAR_HAZE, mist, bottom: h },
		{ x: 236, y: 15, sl: 1.2, sr: 1.4, lean: 0.08, dist: 0.88, cap: 0.24, seed: 94, haze: FAR_HAZE, mist, bottom: h },
		{ x: 150, y: 6, sl: 1.05, sr: 1.3, lean: 0.08, dist: 0.8, cap: 0.3, seed: 95, haze: FAR_HAZE, mist, bottom: h },
	];
	peaks.forEach((pk, i) => paintPeak(img, pk, i, owner, normals));
	fillNotches(img, 22, (x, y) => mixc(mixc(band(P.rock, 0.5, x, y), FAR_HAZE, 0.9), HORIZON, smooth((y - 18) / 22) * 0.55));
	return img;
}

// ---------- far cloud floor (tiles) ----------
// A long luminous floor right under the horizon: a gently undulating row of tiny bright billows, then
// rows of flattened billows growing toward the bottom (all hazed toward the horizon glow).
function seaFar(w = 400, h = 60) {
	const img = new Img(w, h, true);
	// The flat, glowing floor under everything.
	for (let x = 0; x < w; x++) {
		const top = Math.round(5 + wnoise(x, 0, 20, w, 7601) * 3);
		for (let y = top; y < h; y++) {
			const t = (y - top) / (h - top);
			const streak = wnoise(x * 0.25, y * 2, 4, w * 0.25, 7602);
			const v = 0.86 - t * 0.48 + (streak > 0.62 ? 0.05 : streak < 0.32 ? -0.06 : 0);
			img.set(x, y, mixc(band(P.cloud, v, x, y), HORIZON, 0.4 - t * 0.25));
		}
	}
	sea(
		img,
		[
			{ front: false, y: 9, size: 4, haze: 0.5, tone: 0.16, sq: 0.55, gap: 0.75, wide: [5, 9] },
			{ front: false, y: 15, size: 5, haze: 0.44, tone: 0.12, sq: 0.58, gap: 0.7, wide: [5, 8] },
			{ front: false, y: 23, size: 6, haze: 0.38, tone: 0.08, sq: 0.62, gap: 0.65, wide: [4, 7] },
			{ front: false, y: 32, size: 8, haze: 0.32, tone: 0.05, sq: 0.66, gap: 0.65, wide: [4, 6.5] },
			{ front: false, y: 42, size: 9, haze: 0.28, tone: 0.02, sq: 0.7, gap: 0.6, wide: [3.5, 6] },
			{ y: 53, size: 11, haze: 0.24, tone: 0, sq: 0.72, gap: 0.6, wide: [3.2, 5.5] },
			{ y: 65, size: 12, haze: 0.2, tone: -0.02, sq: 0.74, gap: 0.6, wide: [3, 5] },
		],
		7610,
	);
	return img;
}

// ---------- the massif ----------
// Peaks drawn back to front. x / y: summit; sl / sr: slope run per row on each side; lean: arête drift;
// dist: aerial haze 0..1; cap: summit snow depth (share of the height to the sprite bottom).
const MASSIF = { w: 300, h: 150 };
const PEAKS = [
	{ x: 226, y: 60, sl: 0.95, sr: 1.3, lean: 0.14, dist: 0.5, cap: 0.26, seed: 81 },
	{ x: 154, y: 34, sl: 0.78, sr: 1.36, lean: 0.12, dist: 0.24, cap: 0.3, seed: 82 },
	{ x: 4, y: 28, sl: 0.9, sr: 0.96, lean: -0.04, dist: 0.16, cap: 0.3, seed: 83 },
	{ x: 96, y: 11, sl: 1.12, sr: 0.66, lean: 0.07, dist: 0, cap: 0.32, seed: 84 },
];
function crag(p, y, side) {
	const v = y - p.y;
	const amp = clamp(v / 8, 0, 1) * (2.6 + v * 0.04);
	const ridged = 1 - Math.abs(2 * noise(y, side * 31, 6, 0, p.seed + 1) - 1);
	return (ridged - 0.5) * amp * 2.2 + (noise(y, side * 17, 2, 0, p.seed + 2) - 0.5) * amp * 0.8;
}
function peakEdges(p, y) {
	const v = y - p.y;
	const shoulder = (side) => (noise(y, side * 5, 14, 0, p.seed + 11) - 0.5) * 18 * clamp(v / 16, 0, 1);
	return { left: p.x - p.sl * v - crag(p, y, -1) - shoulder(-1), right: p.x + p.sr * v + crag(p, y, 1) + shoulder(1) };
}
// Relief toward the viewer from a ridge network: a front arête running down from the summit, with spurs
// branching off it outward and down on both sides (and small sub-spurs off each spur). The surface falls
// away from every ridge at the same steepness, so each facet between two ridges is a flat plane that takes
// one clean tone, and neighbouring cones meet in V-shaped gullies. The whole face also leans back toward
// the summit, so the upper sides of the spurs face up and hold snow.
function ridgeNet(p) {
	const r = rng(p.seed * 13 + 5);
	const H = (p.bottom ?? MASSIF.h) - p.y + 12;
	const segs = [];
	const front = [];
	for (let v = 0; v <= H; v += 4) front.push([p.x + p.lean * v + (noise(v, 0, 18, 0, p.seed) - 0.5) * 16 * clamp(v / 24, 0, 1), p.y + v, v * 0.22]);
	for (let i = 0; i + 1 < front.length; i++) segs.push([...front[i], ...front[i + 1]]);
	const at = (v) => front[clamp(Math.round(v / 4), 0, front.length - 1)];
	let side = r() < 0.5 ? -1 : 1;
	for (let v = 3 + r() * 3; v < H - 4; v += 2.6 + r() * 5) {
		const [sx, sy, sz] = at(v);
		const reach = (side < 0 ? p.sl : p.sr) * v * (0.3 + r() * 0.6) + 3;
		const drop = reach * (0.45 + r() * 0.75);
		// A spur bends once: out from the arête, then down the slope.
		const k = 0.4 + r() * 0.25;
		const kx = sx + side * reach * k;
		const ky = sy + drop * k * (0.5 + r() * 0.4);
		const ex = sx + side * reach;
		const ey = sy + drop;
		const ez = sz - reach * (0.08 + r() * 0.12);
		segs.push([sx, sy, sz, kx, ky, sz + (ez - sz) * k]);
		segs.push([kx, ky, sz + (ez - sz) * k, ex, ey, ez]);
		// Sub-spurs from partway along, bending further down.
		for (let q = 0; q < (reach > 22 ? 2 : reach > 9 ? 1 : 0); q++) {
			const t = 0.35 + r() * 0.3;
			const mx = sx + (ex - sx) * t;
			const my = sy + (ey - sy) * t;
			const mz = sz + (ez - sz) * t;
			const len = reach * (0.3 + r() * 0.25);
			segs.push([mx, my, mz, mx + side * len * 0.45, my + len, mz - len * 0.1]);
		}
		if (r() < 0.72) side = -side;
	}
	return segs;
}
const NETS = new Map();
function relief(p, x, y) {
	if (!NETS.has(p)) NETS.set(p, ridgeNet(p));
	let best = -Infinity;
	let second = -Infinity;
	for (const [ax, ay, az, bx, by, bz] of NETS.get(p)) {
		const dx = bx - ax;
		const dy = by - ay;
		const t = clamp(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy || 1), 0, 1);
		const d = Math.hypot(x - ax - dx * t, y - ay - dy * t);
		const z = az + (bz - az) * t - d * 1.35;
		if (z > best) (second = best), (best = z);
		else if (z > second) second = z;
	}
	const z = best + (y - p.y) * 0.12 + noise(x, y, 3, 0, p.seed + 6) * 0.6;
	return { z, gully: best - second };
}
function paintPeak(img, p, index, owner, normals) {
	const { w, h } = img;
	const [mistFrom, mistSpan, mistAmount, mistCol] = p.mist ?? [104, 50, 0.55, MIST];
	for (let y = Math.max(0, Math.floor(p.y)); y < h; y++) {
		const v = y - p.y;
		const { left, right } = peakEdges(p, y);
		const xl = Math.ceil(left);
		const xr = Math.floor(right);
		for (let x = Math.max(0, xl); x <= Math.min(w - 1, xr); x++) {
			const here = relief(p, x, y);
			const zx = (relief(p, x + 1, y).z - relief(p, x - 1, y).z) / 2;
			const zy = (relief(p, x, y + 1).z - relief(p, x, y - 1).z) / 2;
			const n = norm([-zx, -zy, 1]);
			const lit = n[0] * ROCK_LIGHT[0] + n[1] * ROCK_LIGHT[1] + n[2] * ROCK_LIGHT[2];
			// Snow: a thick ragged summit cap; below it on up-facing facets and down the gullies, thinning
			// with height so the lower slopes show their rock ribs.
			const e = clamp(v / (h - p.y), 0, 1);
			const cap = p.cap * (0.7 + 0.6 * noise(x, 0, 9, 0, p.seed + 7)) + (noise(x, y, 3, 0, p.seed + 10) - 0.5) * 0.05;
			const up = -n[1] + (noise(x, y, 4, 0, p.seed + 8) - 0.5) * 0.18;
			const snow =
				!process.env.NOSNOW &&
				(e < cap || (up > 0.34 + e * 0.5 && e < 0.72) || (here.gully < 1 && e < 0.55 + p.cap * 0.2));
			// A little stratified texture in the rock, so big facets are never one flat fill.
			const grain = snow ? 0 : (noise(x * 0.45, y * 1.7, 2, 0, p.seed + 12) - 0.5) * 0.13;
			const tone = (lit + 0.7) / 1.7 + grain;
			let col = snow ? band(P.snow, tone + 0.03, x, y, 0.08) : band(P.rock, tone, x, y, 0.08);
			const behind = owner[y * w + x] >= 0;
			if (x === xr && lit > 0.1 && e < 0.6) col = snow ? P.snow[12] : P.rim[1];
			else if (x === xl && behind) col = P.rock[0];
			else if (x === xr && behind) col = snow ? P.snow[11] : P.rock[11];
			if (p.dist > 0) col = mixc(col, p.haze ?? HAZE, p.dist * 0.55);
			col = mixc(col, mistCol, smooth((y - mistFrom) / mistSpan) * mistAmount);
			img.set(x, y, col);
			owner[y * w + x] = index;
			normals.set(n, (y * w + x) * 3);
		}
	}
}
// Winding snow trails: switchbacks zig-zagging down the main peak's right face from the high saddle
// toward the cliffs, and a narrow traverse on the left peak. Each is two pixels wide, lit like the snow
// under the slope's own light, with a one-pixel shadow under its lower edge.
const TRAILS = [
	[[128, 60], [119, 66], [110, 72], [121, 77], [135, 81], [124, 87], [111, 92], [124, 97], [140, 101], [156, 104], [172, 108]],
	[[150, 70], [160, 78], [171, 84], [184, 90]],
	[[28, 58], [38, 66], [33, 74], [45, 82], [58, 88]],
];
function trails(img, owner, normals) {
	const { w } = MASSIF;
	const on = new Set();
	for (const line of TRAILS)
		for (let i = 0; i + 1 < line.length; i++) {
			const [ax, ay] = line[i];
			const [bx, by] = line[i + 1];
			const n = Math.ceil(Math.hypot(bx - ax, by - ay) * 3);
			for (let k = 0; k <= n; k++) {
				const t = k / n;
				// A little meander so the trail follows the ground, not a ruler.
				const x = ax + (bx - ax) * t + Math.sin(t * Math.PI) * (i % 2 ? 1 : -1);
				const y = ay + (by - ay) * t;
				for (let dx = -1; dx < 2; dx++) on.add(Math.round(x) + dx + Math.round(y) * w);
			}
		}
	for (const key of on) {
		const x = key % w;
		const y = Math.floor(key / w);
		if (owner[key] < 0) continue;
		const n = normals.subarray(key * 3, key * 3 + 3);
		const lit = n[0] * ROCK_LIGHT[0] + n[1] * ROCK_LIGHT[1] + n[2] * ROCK_LIGHT[2];
		const above = !on.has(key - w);
		let c = above ? P.snow[11] : band(P.snow, Math.max(0.62, (lit + 0.7) / 1.7 + 0.12), x, y);
		c = mixc(c, MIST, smooth((y - 104) / 50) * 0.55);
		img.set(x, y, c);
		const below = key + w;
		if (!on.has(below) && owner[below] >= 0) img.set(x, y + 1, mixc(P.rock[3], MIST, smooth((y - 103) / 50) * 0.55));
	}
}
// Low notches between two peaks show a hazy farther ridge rather than sky (the cloud sea covers them only
// at some heights). A notch is a gap in a row with the range on both sides of it.
function fillNotches(img, from, colour) {
	for (let y = from; y < img.h; y++) {
		let first = -1;
		let last = -1;
		for (let x = 0; x < img.w; x++) if (img.alpha(x, y) === 255) (first = first < 0 ? x : first), (last = x);
		for (let x = first + 1; x < last; x++) if (img.alpha(x, y) < 255) img.set(x, y, colour(x, y));
	}
}
function massif() {
	const { w, h } = MASSIF;
	const img = new Img(w, h);
	const owner = new Int8Array(w * h).fill(-1);
	const normals = new Float32Array(w * h * 3);
	PEAKS.forEach((p, i) => paintPeak(img, p, i, owner, normals));
	trails(img, owner, normals);
	fillNotches(img, 46, (x, y) => mixc(mixc(band(P.rock, 0.5 - (y - 46) * 0.004, x, y), HAZE, 0.5), MIST, smooth((y - 104) / 50) * 0.55));
	return img;
}

// ---------- alpine pines ----------
// A pixel fir: a one-pixel tip, then tiers that widen and step back in, a dark shaded left side, a lit
// right side, snow dusting the top of each tier, and a short trunk.
function pine(img, x, base, height, seed, haze) {
	const trunk = height >= 10 ? 2 : 1;
	const crown = height - trunk;
	const tiers = height >= 13 ? 4 : height >= 9 ? 3 : 2;
	const half = Math.max(2, Math.round(height * 0.36));
	const put = (px, py, c) => img.set(px, py, haze ? mixc(c, haze[0], haze[1]) : c);
	for (let j = 0; j < crown; j++) {
		const y = base - height + j;
		const t = j / Math.max(1, crown - 1);
		const tier = Math.min(tiers - 1, Math.floor(t * tiers));
		const inTier = t * tiers - tier;
		const wide = Math.round(half * (0.3 + 0.7 * ((tier + 1) / tiers)) * (0.45 + 0.55 * inTier));
		const span = j === 0 ? 0 : Math.max(1, wide);
		for (let dx = -span; dx <= span; dx++) {
			const u = (dx + span) / (2 * span + 1e-6);
			let c = u < 0.22 ? P.pine[0] : u < 0.55 ? P.pine[1] : u < 0.86 ? P.pine[2] : P.pine[3];
			if (j === 0) c = P.pine[2];
			// Snow on each tier's upper boughs, heavier on the sunlit side.
			if (inTier < 0.34 && j > 0 && hash2(x + dx, y, seed) > (u > 0.5 ? 0.42 : 0.7)) c = u > 0.5 ? P.shelf[5] : P.shelf[2];
			// Bough tips droop a little: the outermost pixels of a tier's last row sit one row lower.
			put(x + dx, y, c);
		}
		if (inTier > 0.8 && span >= 2) {
			put(x - span - 1, y + 1, P.pine[0]);
			put(x + span + 1, y + 1, P.pine[3]);
		}
	}
	for (let j = 0; j < trunk; j++) put(x, base - trunk + j, P.trunk);
}
// A cluster of pines across [x0, x1] standing on ground(x); taller in the middle, smaller to the sides.
function grove(img, x0, x1, ground, hmin, hmax, seed, o = {}) {
	const r = rng(seed);
	const trees = [];
	let x = x0 + r() * 2;
	while (x <= x1) {
		const t = (x - x0) / Math.max(1, x1 - x0);
		const tall = hmin + (hmax - hmin) * (0.45 + 0.55 * Math.sin(t * Math.PI)) * (0.75 + r() * 0.35);
		trees.push({ x: Math.round(x), h: Math.round(tall), back: r() < 0.45 });
		x += (o.spacing ?? 3) + r() * (o.spread ?? 3);
	}
	// Back row first (a row up, a little hazier), so the front trees overlap them.
	for (const pass of [true, false])
		for (const tree of trees) {
			if (tree.back !== pass) continue;
			const base = Math.round(ground(tree.x)) + (pass ? -1 : 1);
			const h = pass ? Math.max(5, tree.h - 2) : tree.h;
			pine(img, tree.x, base, h, seed + tree.x, pass ? [P.shelf[0], 0.12] : o.haze);
			// A soft blue shadow on the snow at the foot of each front tree.
			if (!pass) for (let dx = -1; dx <= 2; dx++) if (img.alpha(tree.x + dx, base + 1)) img.set(tree.x + dx, base + 1, P.shelf[1]);
		}
}

// ---------- stepped cliffs ----------
// A sheer block: a snow shelf on top (bright sunlit crust, a shaded lip, a few drips), then a vertical face
// of stratified rock split into columns. Each column is lit on its right side (the sun) and cracked dark on
// its left; strata bands alternate charcoal-brown and slate with thin dark seams, a few seams carry snow, and
// the face darkens and hazes as it drops toward the mist. b: { x0, x1, y0, y1 (shelf heights at x0 / x1),
// face (height), seed, haze, sideR / sideL (lit / shaded side walls) }.
function shelfY(b, x) {
	const t = clamp((x - b.x0) / Math.max(1, b.x1 - b.x0), 0, 1);
	return b.y0 + (b.y1 - b.y0) * t + (noise(x, 0, 6, 0, b.seed) - 0.5) * 2.2;
}
function cliffBlock(img, b) {
	const r = rng(b.seed);
	const cols = [];
	for (let x = b.x0; x <= b.x1; ) {
		const w = 5 + Math.floor(r() * 10);
		// facing: -1 turned away from the sun .. +1 turned toward it; drop: how far it hangs below the face.
		cols.push({ x0: x, w, facing: r() * 2 - 0.8, drop: Math.floor(r() * 8), phase: Math.floor(r() * 5), period: 5 + Math.floor(r() * 3) });
		x += w;
	}
	// Cracks between columns wander a pixel or two as they run down the face.
	const crackAt = (i, y) => cols[i].x0 + Math.round((noise(y, i * 3, 6, 0, b.seed + 4) - 0.5) * 3.4);
	const columnOf = (x, y) => {
		let i = 0;
		while (i + 1 < cols.length && x >= crackAt(i + 1, y)) i++;
		return i;
	};
	const put = (x, y, c) => img.set(x, y, b.haze ? mixc(c, b.haze[0], b.haze[1]) : c);
	for (let x = b.x0 - 2; x <= b.x1 + 1; x++) {
		const top = Math.round(shelfY(b, clamp(x, b.x0, b.x1)));
		const snowT = 4 + Math.round(noise(x, 1, 5, 0, b.seed + 1) * 2);
		const faceTop = top + snowT;
		if (x < b.x0 || x > b.x1) continue;
		const bottomBase = faceTop + b.face + Math.round((noise(x, 2, 3, 0, b.seed + 2) - 0.5) * 4);
		for (let y = faceTop; y < bottomBase + 8; y++) {
			const i = columnOf(x, y);
			const col = cols[i];
			if (y >= bottomBase + col.drop) continue;
			const left = crackAt(i, y);
			const right = i + 1 < cols.length ? crackAt(i + 1, y) - 1 : b.x1;
			const cw = Math.max(1, right - left + 1);
			const u = (x - left + 0.5) / cw;
			let v = 4.6 + col.facing * 1.8;
			if (u > 0.7) v += col.facing > -0.4 ? 2.2 + (u > 0.86 ? 0.8 : 0) : 0.6; // sunlit right edge
			else if (u < 0.22) v -= 1.2; // shaded side of the crack
			if (x === left) v = 0.6; // the crack itself
			const s = y - faceTop + col.phase;
			const strip = Math.floor(s / col.period);
			const fr = s - strip * col.period;
			v += strip % 2 ? -0.35 : 0.35;
			const seam = fr === 0 && noise(x, strip, 3, 0, b.seed + 5) > 0.35;
			if (seam) v -= 1.5;
			v -= smooth((y - faceTop - b.face * 0.4) / (b.face * 0.75)) * 2; // deeper toward the mist
			let c = P.strata[clamp(Math.round(v + (hash2(x, y, b.seed) - 0.5) * 0.5), 0, 9)];
			// Some seams hold a line of snow; snow spills a little way down from the lip in places.
			if (seam && y > faceTop + 3 && u > 0.3 && noise(x, strip, 4, 0, b.seed + 3) > 0.68) c = u > 0.6 ? P.shelf[4] : P.shelf[2];
			const spill = noise(x, 0, 2, 0, b.seed + 6) > 0.72 ? Math.round(2 + hash2(x, 9, b.seed) * 5) : 0;
			if (y < faceTop + spill) c = y < faceTop + spill - 1 ? P.shelf[3] : P.shelf[1];
			put(x, y, c);
		}
		// The shelf: a sunlit crust, a bright body, a rounded shaded lip and a dark shadow line under it.
		for (let j = 0; j < snowT; j++) {
			const c = j === 0 ? P.shelf[5] : j === snowT - 1 ? P.shelf[1] : j === snowT - 2 ? P.shelf[2] : j === 1 ? P.shelf[4] : P.shelf[3];
			put(x, top + j, c);
		}
		if (img.alpha(x, faceTop) && !(noise(x, 0, 2, 0, b.seed + 6) > 0.72)) put(x, faceTop, P.strata[1]);
	}
	// Side walls: the right end turns its face to the sun, the left end falls into shadow.
	for (const [side, lit] of [[b.sideR, true], [b.sideL, false]]) {
		if (!side) continue;
		for (let k = 0; k < side; k++) {
			const x = lit ? b.x1 + 1 + k : b.x0 - 1 - k;
			const top = Math.round(shelfY(b, lit ? b.x1 : b.x0)) + 1 + k;
			for (let y = top; y < top + b.face + 4; y++) {
				const s = y - top + k;
				let v = lit ? 7.2 - k * 0.5 : 2.2;
				if (s % (b.period ?? 6) === 0) v -= 1.6;
				v -= smooth((y - top - b.face * 0.45) / (b.face * 0.7)) * 2;
				put(x, y, P.strata[clamp(Math.round(v), 0, 9)]);
			}
			for (let j = 0; j < 3; j++) put(x, top - 1 + j, j === 2 ? P.shelf[1] : j ? P.shelf[3] : P.shelf[5]);
		}
	}
}
// Semi-translucent mist: soft horizontal wisps (three alpha steps: core, body, frayed edge), warm ivory on
// top and lavender underneath, drawn over the cliff bases.
function mist(img, x0, x1, y, thick, seed, alpha = 0.7) {
	for (let x = x0; x <= x1; x++) {
		const t = (x - x0) / Math.max(1, x1 - x0);
		const taper = Math.sin(clamp(t, 0, 1) * Math.PI) ** 0.6;
		const th = thick * taper * (0.65 + 0.7 * fbm(x, 0, 10, seed));
		if (th < 1) continue;
		const mid = y + (noise(x, 1, 14, 0, seed + 1) - 0.5) * thick * 0.8;
		for (let yy = Math.floor(mid - th / 2); yy <= Math.ceil(mid + th / 2); yy++) {
			const d = Math.abs(yy + 0.5 - mid) / (th / 2);
			if (d > 1) continue;
			const a = d < 0.45 ? alpha : d < 0.8 ? alpha * 0.62 : alpha * 0.32;
			const c = yy < mid - th * 0.15 ? hex("#FFF2E8") : yy < mid + th * 0.2 ? hex("#F3DDDA") : hex("#D9C3D3");
			img.set(x, yy, c, Math.round(a * 255));
		}
	}
}

// ---------- the middle cloud sea ----------
// Billows piled up around the massif's feet on the left (behind the cliffs), the sea dropping into a
// sweeping cloud valley across the centre-right so the far floor and the horizon range show beyond it.
function seaMid(w = 400, h = 128) {
	const img = new Img(w, h);
	sea(
		img,
		[
			// The cloud valley on the right: small far billows just in front of the floor, growing nearer.
			{ front: false, y: 26, size: 8, haze: 0.32, tone: 0.08, sq: 0.64, x0: 232, gap: 0.65, wide: [4, 7] },
			{ front: false, y: 36, size: 11, haze: 0.24, tone: 0.06, sq: 0.72, x0: 210, gap: 0.6, wide: [3.2, 5.5] },
			// Billows climbing the massif's right flank.
			{ y: 48, size: 24, haze: 0.16, tone: 0.06, sq: 0.84, x0: 176, x1: 270, gap: 0.55 },
			{ front: false, y: 46, size: 13, haze: 0.2, tone: 0.05, sq: 0.76, x0: 240, gap: 0.55, wide: [2.8, 4.4] },
			{ y: 54, size: 16, haze: 0.16, tone: 0.04, sq: 0.8, x0: 252, gap: 0.55, wide: [2.4, 3.8] },
		],
		7700,
	);
	// The far valley rows sit on a shadowed body, so no gap between them ever shows the sky.
	fillUnder(img, 30, 0.22, 206, w - 1, [HORIZON, 0.2]);
	sea(
		img,
		[
			// Behind the cliffs on the left (low, so the massif's lower slopes stay in view).
			{ y: 64, size: 22, haze: 0.1, tone: 0.03, sq: 0.84, x1: 200, gap: 0.6 },
			{ y: 68, size: 24, haze: 0.08, tone: 0.02, sq: 0.84, x0: 190, gap: 0.6 },
			{ y: 94, size: 32, haze: 0.03, tone: 0, sq: 0.86, gap: 0.6 },
			{ y: 124, size: 40, tone: -0.03, sq: 0.88, gap: 0.6 },
		],
		7701,
	);
	fillUnder(img, 60, 0.2);
	return img;
}

// ---------- the far cliff tier (centre) ----------
const BACK = { w: 232, h: 132 };
function cliffsBack() {
	const { w, h } = BACK;
	const img = new Img(w, h);
	const haze = [HAZE, 0.14];
	const main = { x0: 118, x1: 194, y0: 28, y1: 25, face: 30, seed: 8101, haze, sideR: 3, sideL: 3, period: 5 };
	const step = { x0: 180, x1: 214, y0: 37, y1: 39, face: 21, seed: 8102, haze, sideR: 4, period: 5 };
	const ledge = { x0: 208, x1: 228, y0: 47, y1: 50, face: 14, seed: 8103, haze: [HAZE, 0.2], sideR: 2, period: 5 };
	cliffBlock(img, main);
	cliffBlock(img, step);
	cliffBlock(img, ledge);
	grove(img, 124, 176, (x) => shelfY(main, x), 7, 13, 8110, { spacing: 2.5, spread: 2.5, haze: [HAZE, 0.08] });
	grove(img, 186, 210, (x) => shelfY(step, x), 6, 10, 8111, { spacing: 3, spread: 2, haze: [HAZE, 0.1] });
	grove(img, 212, 226, (x) => shelfY(ledge, x), 5, 8, 8112, { spacing: 3, spread: 2, haze: [HAZE, 0.16] });
	// Mist across the base, then the tier's own cloud skirt down to the sprite bottom.
	mist(img, 104, 231, 54, 14, 8120, 0.66);
	sea(
		img,
		[
			{ y: 66, size: 11, tone: 0.04, sq: 0.84, x0: 96, x1: 240, gap: 0.5, haze: 0.08 },
			{ y: 80, size: 14, tone: 0.02, sq: 0.86, x0: 90, x1: 244, gap: 0.5, haze: 0.04 },
			{ y: 98, size: 18, tone: -0.01, sq: 0.88, x0: 84, x1: 248, gap: 0.5 },
			{ y: 118, size: 22, tone: -0.04, sq: 0.9, x0: 80, x1: 250, gap: 0.5 },
			{ y: 140, size: 26, tone: -0.06, sq: 0.9, x0: 76, x1: 252, gap: 0.5 },
		],
		8130,
	);
	mist(img, 96, 214, 63, 6, 8121, 0.5);
	return img;
}

// ---------- the near cliff tier (left) and the foreground billows ----------
const FRONT = { w: 400, h: 150 };
function cliffsFront() {
	const { w, h } = FRONT;
	const img = new Img(w, h);
	const upper = { x0: 0, x1: 74, y0: 20, y1: 18, face: 58, seed: 8201, sideR: 4, period: 6 };
	const lower = { x0: 40, x1: 112, y0: 38, y1: 41, face: 44, seed: 8202, sideR: 5, sideL: 3, period: 6 };
	cliffBlock(img, upper);
	grove(img, 3, 64, (x) => shelfY(upper, x), 9, 17, 8210, { spacing: 3, spread: 3 });
	cliffBlock(img, lower);
	grove(img, 66, 106, (x) => shelfY(lower, x), 7, 12, 8211, { spacing: 3, spread: 3 });
	mist(img, 0, 176, 62, 16, 8220, 0.62);
	// Foreground billows: from the open centre-right (their tops at ~44 - 58) down to the sprite bottom,
	// coming up over the cliffs' feet on the left.
	sea(
		img,
		[
			{ y: 80, size: 26, tone: 0.06, sq: 0.86, x0: 150, gap: 0.6, haze: 0.04 },
			{ y: 96, size: 36, tone: 0.04, sq: 0.88, x0: 96, gap: 0.6 },
			{ y: 120, size: 48, tone: 0.02, sq: 0.9, gap: 0.6 },
			{ y: 150, size: 58, tone: 0, sq: 0.9, gap: 0.6 },
			{ y: 182, size: 64, tone: -0.02, sq: 0.9, gap: 0.6 },
		],
		8230,
	);
	mist(img, 100, 300, 70, 7, 8221, 0.45);
	fillUnder(img, 90, 0.18);
	return img;
}

// Sky keyframes for the mountain zone's full-screen gradient (screen fraction -> colour). Every set shares
// the same stop positions; Scenery blends between them by camera height.
const SKY_STOPS = [0, 0.12, 0.27, 0.37, 0.45, 0.52, 1];
const SKY_KEYS = {
	// The approved sunset: twilight indigo-violet overhead, dusty rose-mauve, a luminous peach-gold horizon.
	warm: ["#2C2E59", "#4B3F72", "#8C6A7B", "#B5838D", "#E5A97B", "#F6CA83", "#F9DAA4"],
	// Upper Frostspire: the rose drains out, the glow sinks into violet.
	dusk: ["#22244F", "#33346A", "#5C4E7E", "#7B6088", "#A1748A", "#BE8A8E", "#C8A0A2"],
	// Into Stormreach: crisp deep twilight indigo-blue, matching the base sky it hands over to.
	twilight: ["#181D54", "#1D235E", "#262D6E", "#2F377C", "#3A4288", "#474D94", "#4F5AA2"],
};
const skySet = (name) => SKY_STOPS.map((p, i) => [p, SKY_KEYS[name][i]]);

module.exports = { P, LIGHT, farRange, seaFar, massif, MASSIF, seaMid, cliffsBack, BACK, cliffsFront, FRONT, lobes, cumulus, sea, skySet };
