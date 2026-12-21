// Painters for the climb out of the Quilted Vale into the sunset mountains (~700 m - 8,000 m):
//   cloudDeck    - a tall, opaque cumulus deck the climber rises through (~750 - 1,150 m): its billowy
//                  underside is daylight cream-white, its body warms to a sunset top, so the village is
//                  covered and the sunset world revealed without any cross-fade
//   summits      - four overlapping craggy snow peaks anchored on the left: thick summit snow breaking
//                  into narrow trails down the gullies, golden-orange sunlit right faces, indigo-violet
//                  shadowed left faces, aerial haze on the peaks behind
//   horizonPeaks - small soft mountain silhouettes on the far right horizon
//   seaGlow      - the far, flat, sunlit cloud floor under the horizon
//   seaPath      - the middle cloud sea with a winding golden path toward the horizon on the right
//   seaFront     - large billowing foreground clouds (drift)
//   jet          - a tiny high-altitude airliner (contrails are drawn at runtime)
// Clouds are cel-shaded lobes of mixed sizes with a darker scallop where a lobe overlaps the one behind
// (no repeated puffballs, no dithered cut-outs). Packed into their own atlas (atlas7).
"use strict";
const { Img, pal, hex, rng, clamp, pick, noise, hash2 } = require("./raster");

const U = {
	// Rock, sunlit faces: crease shadow -> rose -> copper -> golden orange.
	rockLit: pal("#3B2A4E", "#5A3658", "#7E4458", "#A55452", "#C96C4C", "#E38E52", "#F2AE62"),
	// Rock, shaded faces: deep indigo -> violet with a little bounce light.
	rockShade: pal("#121230", "#1A1A3E", "#23224C", "#2E2B5A", "#3B3568", "#4B4176"),
	snowLit: pal("#C7B2CE", "#E6CFD6", "#F8E6DE", "#FFF4EA", "#FFFBF4"),
	snowShade: pal("#5E5A9A", "#7470AE", "#8D89C2", "#A8A4D4", "#C2BEE2"),
	// Sunset clouds: purple underside -> mauve -> rose -> peach rim -> gold -> cream -> white.
	cloud: pal("#2E2452", "#3F2F6A", "#563F82", "#6F5194", "#8D66A0", "#B07CA2", "#D49498", "#EDB088", "#F8CC90", "#FFE3B4", "#FFF3DE"),
	// Daylight cumulus (the deck's underside, seen from the village): lavender-grey -> cream white.
	day: pal("#8E89B4", "#A6A1C6", "#BEB8D8", "#D6D0E6", "#E8E2EE", "#F6F0EE", "#FFFAF2"),
	horizon: pal("#B97A94", "#CF8C92", "#E2A190", "#F0B892", "#F8CC9C"),
	jet: pal("#2B2D45", "#5C6180", "#C9CEDE", "#F4F6FA"),
};
const HAZE = hex("#B98AAE"); // aerial perspective on far peaks
const BASE_HAZE = hex("#6E5294"); // peak feet dissolving into the cloud sea
const mixc = (a, b, t) => a.map((v, k) => Math.round(v + (b[k] - v) * t));
const smooth = (t) => {
	t = clamp(t, 0, 1);
	return t * t * (3 - 2 * t);
};

// ---------- cel-shaded cloud lobes ----------
// Sun low on the right and a little above. Tones: dot(normal, light) quantised through the palette, a
// darker underside, a golden rim on the lit edge, and a 1 px scallop shadow along the lower-left edge
// wherever the lobe overlaps cloud already drawn (so stacked lobes read as separate billows).
function lobe(img, cx, cy, r, p, o = {}) {
	const lx = o.lx ?? 0.62;
	const ly = o.ly ?? -0.5;
	const lz = Math.sqrt(Math.max(0, 1 - lx * lx - ly * ly));
	const ry = r * (o.squash ?? 0.86);
	const tone = o.tone ?? 0;
	const seed = o.seed ?? 1;
	const writes = [];
	for (let y = Math.floor(cy - ry - 1); y <= cy + ry + 1; y++)
		for (let x = Math.floor(cx - r - 1); x <= cx + r + 1; x++) {
			const dx = (x + 0.5 - cx) / r;
			const dy = (y + 0.5 - cy) / ry;
			const ang = Math.atan2(dy, dx);
			const edge = 0.95 + 0.05 * hash2(Math.floor((ang + 4) * 4), seed, 3);
			const d2 = dx * dx + dy * dy;
			if (d2 > edge * edge) continue;
			if (o.flat !== undefined && dy > o.flat) continue;
			const nz = Math.sqrt(Math.max(0, 1 - Math.min(1, d2)));
			const light = dx * lx + dy * ly + nz * lz; // -1..1
			let v = 0.42 + light * 0.42 + tone;
			if (dy > 0.25) v -= (dy - 0.25) * 0.5; // underside
			if (d2 > 0.7 && light > 0.35) v += 0.1; // lit rim
			v = Math.round(v * 7) / 7; // cel steps
			const d = Math.sqrt(d2);
			const scallop = d > edge - 0.12 && (dx < 0.25 || dy > 0.2) && img.alpha(x, y) > 0;
			if (scallop) v -= 0.22;
			writes.push([x, y, pick(p, v, x, y)]);
		}
	for (const [x, y, c] of writes) img.set(x, y, c);
}

// ---------- cloud masses ----------
// One cumulus mass = a cauliflower union of circles (broad base lobes, a crown, small crenellations on
// the top edge). It is shaded as a whole, not per circle: each pixel's tone comes from how deep it sits
// behind the lit edge along the sun direction (rim bright, interior mid, far side and underside deep),
// quantised into flat cel bands. Where a mass overlaps cloud already drawn, its lower-left rim gets a
// thin darker crease, so masses separate without outlining every lobe.
function massShape(cx, base, width, height, seed, o = {}) {
	const r = rng(seed);
	const circles = [];
	const n = Math.max(2, Math.round(width / (height * 0.75)));
	const peakAt = 0.3 + r() * 0.4;
	for (let i = 0; i < n; i++) {
		const t = n === 1 ? 0.5 : i / (n - 1);
		const crown = Math.exp(-(((t - peakAt) / 0.38) ** 2));
		const rad = height * (0.34 + crown * 0.3) * (0.85 + r() * 0.3);
		circles.push({ x: cx - width / 2 + rad * 0.6 + t * (width - rad * 1.2), y: base - rad * 0.55 - crown * height * 0.12, r: rad });
	}
	circles.push({ x: cx - width / 2 + peakAt * width, y: base - height * 0.58, r: height * 0.42 });
	if (r() < 0.6) circles.push({ x: cx - width / 2 + (peakAt + (r() - 0.5) * 0.4) * width, y: base - height * 0.5, r: height * 0.3 });
	const inside = (x, y) => {
		if (y > base + (o.below ?? 0)) return false;
		for (const c of circles) {
			const dx = x - c.x;
			const dy = (y - c.y) / (o.squash ?? 1);
			if (dx * dx + dy * dy <= c.r * c.r) return true;
		}
		return false;
	};
	// Crenellate the top edge with small bumps sitting on the silhouette.
	const bumps = [];
	const x0 = Math.floor(cx - width / 2);
	for (let x = x0; x <= cx + width / 2; x += 2 + r() * 4) {
		let y = Math.floor(base - height * 1.3);
		while (y < base && !inside(x, y)) y++;
		if (y >= base - 2) continue;
		bumps.push({ x: x + (r() - 0.5) * 2, y: y + 1.5, r: 1.6 + r() * (height * 0.09 + 1) });
	}
	circles.push(...bumps);
	return { inside, circles, cx, base, width, height };
}
function drawMass(img, m, p, o = {}) {
	const L = o.light ?? [0.74, -0.67];
	const tone = o.tone ?? 0;
	const top = Math.floor(m.base - m.height * 1.4);
	const x0 = Math.floor(m.cx - m.width / 2 - m.height);
	const x1 = Math.ceil(m.cx + m.width / 2 + m.height);
	const writes = [];
	for (let y = top; y <= m.base + (o.below ?? 0); y++)
		for (let x = x0; x <= x1; x++) {
			if (!m.inside(x + 0.5, y + 0.5)) continue;
			const reach = Math.max(10, m.height * 0.9);
			let dl = 0;
			while (dl < reach && m.inside(x + 0.5 + L[0] * (dl + 1), y + 0.5 + L[1] * (dl + 1))) dl++;
			let du = 0;
			while (du < 8 && m.inside(x + 0.5, y + 1.5 + du)) du++;
			// Dome term from the lobe this pixel sits deepest in: each billow keeps a rounded face.
			let dome = 0;
			let best = -Infinity;
			for (const c of m.circles) {
				const dx = (x + 0.5 - c.x) / c.r;
				const dy = (y + 0.5 - c.y) / c.r;
				const k = 1 - dx * dx - dy * dy;
				if (k > best) {
					best = k;
					const nz = Math.sqrt(Math.max(0, k));
					dome = dx * L[0] * 0.8 + dy * L[1] * 0.8 + nz * 0.6;
				}
			}
			const lift = clamp((m.base - y) / m.height, 0, 1);
			let v = (0.95 - Math.sqrt(dl / reach) * 0.7) * 0.55 + (0.5 + dome * 0.42) * 0.45 + lift * 0.08 + tone;
			if (dl <= 1) v += 0.08; // bright rim
			// Rounded lobe bottoms are shaded (not the flat cut the next row hides).
			if (o.underside !== false && du < 3 && y + du < m.base - 1) v -= (3 - du) * 0.06;
			// Left/lower edge over cloud already drawn: a thin crease, so masses separate.
			const edge = !m.inside(x - 0.5, y + 0.5) || (!m.inside(x + 0.5, y + 1.5) && y < m.base - 1);
			if (edge && img.alpha(x, y) > 0) v -= 0.26;
			const steps = p.length - 1;
			const idx = clamp(Math.round(clamp(v, 0, 1) * steps), 0, steps);
			writes.push([x, y, p[idx]]);
		}
	for (const [x, y, c] of writes) img.set(x, y, c);
}
function mass(img, cx, base, width, height, p, seed, o = {}) {
	drawMass(img, massShape(cx, base, width, height, seed, o), p, o);
}

// Close every hole under a cloud layer skyline (deeper cloud, never sky), starting `gap` rows below
// each column first cloud pixel.
function closeHoles(img, gap, p, v) {
	for (let x = 0; x < img.w; x++) {
		let top = 0;
		while (top < img.h && !img.alpha(x, top)) top++;
		for (let y = top + gap; y < img.h; y++) if (!img.alpha(x, y)) img.set(x, y, p[clamp(Math.round(v * (p.length - 1)), 0, p.length - 1)]);
	}
}
// Fill everything below `from` that is still empty with a soft deep cloud body.
function fillBelow(img, from, p, v0, seed) {
	for (let x = 0; x < img.w; x++)
		for (let y = from; y < img.h; y++)
			if (!img.alpha(x, y)) img.set(x, y, pick(p, v0 + (noise(x, y, 6, img.wrap ? img.w / 6 : 0, seed) - 0.5) * 0.12, x, y));
}

// Two palettes resampled to 11 steps and mixed (w = 0 -> a, 1 -> b).
function blendPal(a, b, w) {
	const at = (q, i) => q[Math.round((i / 10) * (q.length - 1))];
	const out = [];
	for (let i = 0; i <= 10; i++) out.push(mixc(at(a, i), at(b, i), w));
	return out;
}

// ---------- the cloud deck (village -> sunset) ----------
// Rows of masses from the top (sunset domes, sun low on the right) down to the daylight body (cream,
// lit from above); the bottom row hangs mirrored masses, so the underside the village sees is billowy.
function cloudDeck(w, h) {
	const img = new Img(w, h, true);
	const r = rng(7101);
	const rows = 13;
	for (let i = 0; i < rows; i++) {
		const t = i / (rows - 1); // 0 top .. 1 bottom
		const base = 62 + t * (h - 86); // the first row's crowns stay inside the sprite
		// Sunset palette and low sun at the top, daylight palette and overhead light below, blended.
		const wDay = smooth((t - 0.2) / 0.45);
		const p = blendPal(U.cloud, U.day, wDay);
		const light = [0.74 - wDay * 0.54, -0.67 - wDay * 0.31];
		const size = 30 + r() * 10 - t * 8;
		let x = -size + r() * size;
		while (x < w + size) {
			const height = size * (0.75 + r() * 0.5);
			const width = height * (1.8 + r() * 1.3);
			const tone = 0.08 - t * 0.3 + wDay * 0.1;
			mass(img, x, base + (r() - 0.5) * 10, width, height, p, 7200 + i * 97 + Math.floor(x), { tone, light });
			x += width * (0.6 + r() * 0.3);
		}
	}
	// Opaque body between the scalloped top and the underside.
	for (let x = 0; x < w; x++) {
		let top = 0;
		while (top < h && !img.alpha(x, top)) top++;
		for (let y = top; y < h - 26; y++) if (!img.alpha(x, y)) img.set(x, y, blendPal(U.cloud, U.day, smooth((y / h - 0.2) / 0.45))[3]);
	}
	// Billowy underside: mirrored masses hanging below the body (rounded bottoms, shaded lavender).
	const under = new Img(w, 40, true);
	let x = r() * 10;
	while (x < w) {
		const height = 14 + r() * 12;
		const width = height * (1.6 + r() * 1.2);
		mass(under, x, 38, width, height, U.day, 7400 + Math.floor(x), { tone: 0.02, light: [0.3, -0.95], underside: false });
		x += width * (0.55 + r() * 0.3);
	}
	for (let y = 0; y < 40; y++)
		for (let x2 = 0; x2 < w; x2++) {
			const c = under.get(x2, 39 - y);
			const yy = h - 40 + y;
			if (c && c[3] > 0 && !img.alpha(x2, yy)) img.set(x2, yy, [c[0], c[1], c[2]]);
			else if (c && c[3] > 0 && y > 12) img.set(x2, yy, [c[0], c[1], c[2]]);
		}
	for (let x2 = 0; x2 < w; x2++) for (let y = h - 30; y < h - 26; y++) if (!img.alpha(x2, y)) img.set(x2, y, U.day[2]);
	return img;
}

// ---------- main peaks (left-anchored) ----------
const SUMMITS = { w: 280, h: 150 };
// x / y: summit; l / rt: slope run per row on each side; lean: spine drift; dist: aerial haze 0..1;
// cap: summit snow depth. Drawn back to front.
const PEAK_LIST = [
	{ x: 206, y: 50, l: 0.8, rt: 0.72, lean: 0.1, dist: 0.55, cap: 16, seed: 41 },
	{ x: 152, y: 28, l: 0.72, rt: 0.74, lean: 0.08, dist: 0.32, cap: 22, seed: 42 },
	{ x: 10, y: 20, l: 0.7, rt: 0.74, lean: -0.04, dist: 0.12, cap: 30, seed: 43 },
	{ x: 96, y: 3, l: 0.66, rt: 0.7, lean: 0.05, dist: 0, cap: 42, seed: 44 },
];
function peakShape(p, y) {
	const v = y - p.y;
	const depth = clamp(v / 14, 0, 1);
	const crag = (s) => ((noise(y, 0, 9, 0, p.seed + s) - 0.5) * 12 + (noise(y, 0, 2.5, 0, p.seed + s + 9) - 0.5) * 3) * depth;
	const left = p.x - v * p.l + crag(1);
	const right = p.x + v * p.rt + crag(2);
	const spine = p.x + v * p.lean + (noise(y, 0, 16, 0, p.seed + 3) - 0.5) * 10 * depth;
	return { left, right, spine, v };
}
function summitPeak(img, p) {
	const { h } = SUMMITS;
	const tall = h - p.y;
	const shadeEdge = [];
	for (let y = Math.max(0, Math.floor(p.y)); y < h; y++) {
		const s = peakShape(p, y);
		if (s.v < 0) continue;
		const down = s.v / tall; // 0 summit .. 1 base
		for (let x = Math.ceil(s.left); x <= Math.floor(s.right); x++) {
			if (x < 0 || x >= img.w) continue;
			const lit = x >= s.spine;
			const span = lit ? Math.max(1, s.right - s.spine) : Math.max(1, s.spine - s.left);
			const u = lit ? (x - s.spine) / span : (s.spine - x) / span; // 0 at the spine .. 1 at the edge
			// Secondary ridges run down and outward from the spine; each band between them is a facet.
			const bx = Math.floor(x / 2);
			const by = Math.floor(y / 2);
			const phase = u * 1.9 - s.v * 0.026 + (noise(x, y, 18, 0, p.seed + 5) - 0.5) * 1.1 + (hash2(bx, by, p.seed + 4) - 0.5) * 0.08;
			const f = phase - Math.floor(phase); // 0 at a ridge crest .. 1 in the gully below the next
			// Snow: a thick ragged summit cap, snow along the upper crests, narrow trails down the gullies.
			const capDepth = p.cap * (0.6 + noise(x, 0, 6, 0, p.seed + 6) * 0.8);
			const trailWidth = 0.28 - down * 0.22;
			const trail = f > 0.45 && f < 0.45 + trailWidth && noise(x, y, 6, 0, p.seed + 7) > 0.32 && down < 0.82;
			const crestSnow = f < 0.14 && down < 0.4 && noise(x, y, 5, 0, p.seed + 9) > 0.42 - (1 - down) * 0.2;
			const cap = s.v < capDepth && noise(x, y, 3, 0, p.seed + 8) > 0.12;
			let col;
			if (cap || trail || crestSnow) {
				const v = lit ? 0.45 + (1 - f) * 0.45 - u * 0.12 : 0.2 + (1 - f) * 0.5 - u * 0.1;
				col = pick(lit ? U.snowLit : U.snowShade, v, x, y);
			} else if (lit) {
				// Dark rock with warm golden-orange light along the facet crests.
				// Golden-orange sunlit faces, rose-copper in the gullies, brightest just under each crest.
				let v = 0.74 - f * 0.34 + (1 - down) * 0.14 - u * 0.06;
				if (f < 0.1) v += 0.24;
				else if (f > 0.85) v -= 0.18;
				col = pick(U.rockLit, v, x, y);
			} else {
				// Indigo-violet shadowed faces with soft bounce light on the crests.
				let v = 0.44 - f * 0.32 + u * 0.08;
				if (f < 0.12) v += 0.3;
				col = pick(U.rockShade, v, x, y);
			}
			// A warm rim of light on the sunlit right skyline.
			if (lit && x >= Math.floor(s.right) && down < 0.5) col = U.snowLit[2];
			if (p.dist > 0) col = mixc(col, HAZE, p.dist * 0.5);
			const low = smooth((y - 70) / 70);
			if (low > 0) col = mixc(col, BASE_HAZE, low * 0.7);
			img.set(x, y, col);
		}
		shadeEdge.push([Math.ceil(s.left) - 1, y]);
	}
	// A dark crag outline down the shaded left edge separates this peak from the ones behind it.
	const ink = mixc(U.rockShade[0], HAZE, p.dist * 0.5);
	for (const [x, y] of shadeEdge) if (x >= 0 && y < h - 40) img.set(x, y, ink);
}
function summits() {
	const img = new Img(SUMMITS.w, SUMMITS.h);
	for (const p of PEAK_LIST) summitPeak(img, p);
	return img;
}

// ---------- far horizon silhouettes (right) ----------
// Two soft ranges (the back one paler): rounded summits, a lit right flank, no spikes.
function horizonPeaks(w, h) {
	const img = new Img(w, h);
	for (const [seed, n, rise, lift, tone] of [[7501, 6, 0.5, 0, 0.18], [7502, 8, 0.36, 6, 0]]) {
		const r = rng(seed);
		const tops = [];
		for (let i = 0; i < n; i++) tops.push({ x: 4 + (i * (w - 8)) / (n - 1) + (r() - 0.5) * 16, y: lift + 3 + r() * h * rise, s: 0.3 + r() * 0.25 });
		for (let x = 0; x < w; x++) {
			let top = h;
			let owner = tops[0];
			for (const t of tops) {
				const d = Math.abs(x - t.x);
				const y = t.y + d * t.s + (d < 3 ? (3 - d) * -0.3 * 0 : 0) + (d < 4 ? 0.6 * (1 - d / 4) : 0);
				if (y < top) (top = y), (owner = t);
			}
			for (let y = Math.max(0, Math.round(top)); y < h; y++) {
				const lit = x > owner.x;
				const v = (lit ? 0.7 : 0.45) + tone - ((y - top) / h) * 0.35;
				img.set(x, y, pick(U.horizon, v, x, y));
			}
		}
	}
	return img;
}

// ---------- cloud sea ----------
// Far floor right under the horizon: long flat sunlit strata (solid top edge, no cut-outs).
function seaGlow(w, h) {
	const img = new Img(w, h, true);
	for (let x = 0; x < w; x++) {
		const top = Math.round(1 + noise(x, 0, 16, w / 16, 7602) * 3);
		for (let y = top; y < h; y++) {
			const t = y / h;
			const stripe = noise(x * 0.2, y * 3, 3, w / 15, 7601);
			const v = 0.96 - t * 0.5 + (stripe > 0.64 ? 0.05 : stripe < 0.28 ? -0.07 : 0);
			img.set(x, y, U.cloud[clamp(Math.round(clamp(v, 0, 1) * 10), 0, 10)]);
		}
	}
	const r = rng(7603);
	let x = 0;
	while (x < w) {
		const height = 4 + r() * 5;
		const width = height * (3 + r() * 3);
		mass(img, x, h * 0.55 + r() * h * 0.4, width, height, U.cloud, 7610 + Math.floor(x), { tone: 0.04, squash: 0.6 });
		x += width * (0.8 + r() * 0.6);
	}
	return img;
}
// The winding path: from the lower centre it bends right and narrows toward the horizon.
const PATH = { w: 480, h: 120, top: 24 };
function pathCentre(y) {
	const t = clamp(1 - y / PATH.h, 0, 1); // 0 bottom .. 1 top
	return 250 + t * 175 + Math.sin(t * 3.6 + 0.5) * 38;
}
function pathHalf(y) {
	return 58 - clamp(1 - y / PATH.h, 0, 1) * 50;
}
function seaPath() {
	const { w, h } = PATH;
	// T rows of headroom above the far edge, so billows piled around the peaks' feet are never clipped.
	const T = PATH.top;
	const img = new Img(w, h + T);
	// Golden path floor (flat, streaked, brightest near the horizon).
	for (let y = 0; y < h; y++) {
		const c = pathCentre(y);
		const half = pathHalf(y) * 1.2;
		for (let x = Math.floor(c - half); x <= c + half; x++) {
			const u = Math.abs(x + 0.5 - c) / half;
			if (u > 1) continue;
			const t = 1 - y / h;
			let v = 0.98 - u * 0.3 - (1 - t) * 0.14;
			const streak = noise(x * 0.3, y * 2.4, 4, 0, 7701);
			if (streak > 0.64) v += 0.05;
			else if (streak < 0.3) v -= 0.1;
			img.set(x, y + T, U.cloud[clamp(Math.round(clamp(v, 0, 1) * 10), 0, 10)]);
		}
	}
	// Cloud masses on both banks of the path: far (small, bright) to near (big, deep), never on it.
	const r = rng(7702);
	const bands = [
		{ y: 10, size: 7, tone: 0.1 },
		{ y: 19, size: 9, tone: 0.08 },
		{ y: 30, size: 12, tone: 0.05 },
		{ y: 43, size: 15, tone: 0.02 },
		{ y: 58, size: 19, tone: -0.02 },
		{ y: 76, size: 23, tone: -0.06 },
		{ y: 96, size: 28, tone: -0.1 },
		{ y: 120, size: 34, tone: -0.14 },
		{ y: 140, size: 38, tone: -0.16 },
	];
	// A few towering billows climb the mountains' feet (left half), so the peaks rise out of uneven cloud;
	// they stand just in front of the far rows.
	const towers = () => {
		for (const [tx, size, w0] of [[20, 24, 2.2], [76, 36, 1.9], [128, 26, 2.2], [182, 34, 1.8], [250, 34, 1.9], [336, 22, 2.6]])
			mass(img, tx, 28 + T, size * w0, size, U.cloud, 7700 + tx, { tone: 0.08 + (tx / w) * 0.1 });
	};
	for (const b of bands) {
		if (b.y === 30) towers();
		let x = -20 + r() * 20;
		while (x < (b.xMax ?? w + 20)) {
			const size = b.size * (1 - (b.vary ?? 0.6) / 2 + r() * (b.vary ?? 0.6));
			const width = size * (1.8 + r() * 1.6);
			const y = b.y + (r() - 0.5) * b.size * 0.4;
			const yc = clamp(Math.round(y), 0, h - 1);
			const away = Math.abs(x - pathCentre(yc)) - pathHalf(yc);
			if (away > width * 0.3) mass(img, x, y + T, width, size, U.cloud, 7710 + Math.floor(x * 7 + y * 13), { tone: b.tone + 0.06 + (x / w) * 0.18 });
			x += width * ((b.gap ?? 0.45) + r() * 0.3);
		}
	}
	fillBelow(img, img.h - 20, U.cloud, 0.12, 7790);
	closeHoles(img, 6, U.cloud, 0.4);
	return img;
}
// Big foreground masses (tileable).
function seaFront(w, h) {
	const img = new Img(w, h, true);
	const r = rng(7801);
	for (const [y, size, tone] of [[36, 22, 0.02], [54, 26, -0.03], [74, 30, -0.08], [98, 34, -0.13]]) {
		let x = r() * 30;
		while (x < w + size) {
			const s = size * (0.75 + r() * 0.5);
			const width = s * (2 + r() * 1.4);
			mass(img, x, y + (r() - 0.5) * 10, width, s, U.cloud, 7810 + Math.floor(x * 5 + y), { tone: tone + 0.04 });
			x += width * (0.45 + r() * 0.3);
		}
	}
	fillBelow(img, h - 14, U.cloud, 0.08, 7890);
	closeHoles(img, 6, U.cloud, 0.32);
	return img;
}

// Tiny distant airliner facing right (contrail drawn at runtime).
function jet() {
	const img = new Img(9, 4);
	img.rect(1, 1, 7, 1, U.jet[3]); // fuselage
	img.set(8, 1, U.jet[2]); // nose
	img.rect(1, 2, 6, 1, U.jet[2]); // belly
	img.set(0, 0, U.jet[1]); // tail fin
	img.set(1, 0, U.jet[1]);
	img.set(3, 3, U.jet[1]); // wing
	img.set(4, 3, U.jet[0]);
	return img;
}

module.exports = { U, cloudDeck, summits, SUMMITS, horizonPeaks, seaGlow, seaPath, PATH, seaFront, jet, mass };
