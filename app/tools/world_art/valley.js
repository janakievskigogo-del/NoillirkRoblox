// Painters for the Sunlit Windmill & Waterfall Valley (~250 m - 950 m), the zone above Leafcrown.
// It replaces the old Quilted Vale village picture (atlas4, now unused) and packs into its own atlas
// (atlas8), so every uploaded atlas stays byte-identical.
//
// The whole valley is ONE ground plane (`valley`, 400 x 186 art px): every hill, terrace, cliff, the
// waterfall, the river, fences, trees and both windmills share one coordinate system and one parallax,
// so nothing can slide out of register while the camera climbs. Only two things move, both pixel-frame
// loops attached to that plane at fixed art-pixel spots: the windmills' lattice sails (valleySails) and
// the falling water (valleyFalls).
//
// Depth order, back to front (sun from the upper left, shadows fall to the lower right):
//   hazy snow mountains -> far rolling hills -> terraced wheat + meadows with the two windmill ridges ->
//   the waterfall cliff, the right dirt plateau and the winding river -> foreground trees and pines.
// The bottom ~30 rows are lush treetops; Leafcrown's hem (valeFringe, same parallax) rides over them.
"use strict";
const { Img, pal, hex, rng, clamp, pick, noise, hash2, blob } = require("./raster");
const Lobby = require("./lobby");
const ValeSky = require("./valesky");
const { outlined, leafMass, tuft } = Lobby.helpers;

const W = 400;
const H = 186;

const C = {
	ink: hex("#13201A"),
	inkWood: hex("#1E120A"),
	inkStone: hex("#17191A"),
	// Deep slate-indigo rock, so the white snow caps pop against both the faces and the sky.
	mtn: pal("#1E2140", "#282C52", "#333A64", "#414A78", "#535F8E", "#6876A4"),
	snow: pal("#A9B9D8", "#C5D3EA", "#DFE8F5", "#F2F6FC", "#FFFFFF"),
	mtnNear: pal("#23344E", "#2C4160", "#375170", "#456381", "#577792"),
	hillFar: pal("#4F8B68", "#5E9C6E", "#71AD76", "#87BE80", "#A0CD8E", "#B9DBA0"),
	grass: pal("#21502A", "#2B672E", "#387F34", "#47973B", "#5BAE43", "#77C34F", "#98D762", "#BBE87F"),
	gold: pal("#6E4515", "#8E5E1C", "#AE7A27", "#CC9834", "#E3B647", "#F2D063", "#FCE795"),
	dirt: pal("#331D10", "#4A2C17", "#62401F", "#7E5629", "#9A6D36", "#B5874A", "#CDA265"),
	rock: pal("#252423", "#383532", "#4D4843", "#645D55", "#7D756A", "#998F81", "#B6AD9C"),
	moss: pal("#1E4A1F", "#2A6326", "#3A7D2E", "#4E9637", "#68AF43", "#8AC856"),
	water: pal("#0B4F5E", "#0F6574", "#147D8B", "#1C97A2", "#2BB1B6", "#46C8C7", "#72DDD6", "#B4F1EA"),
	foam: pal("#9CDCE2", "#C4EEF0", "#E4FAF9", "#FFFFFF"),
	leaf: pal("#0E3122", "#14442C", "#1B5934", "#246E3C", "#308645", "#459E4D", "#63B759", "#8FD06C"),
	olive: pal("#2F3D17", "#43541C", "#5B6F23", "#76892B", "#93A235", "#B2BA46", "#CDCF66", "#E4E296"),
	pine: pal("#0A2219", "#102F22", "#173F2B", "#1F5135", "#2A6541", "#387A4E"),
	wood: pal("#2A180E", "#3D2414", "#55341C", "#6F4625", "#8A5B31", "#A6733F", "#C08E55", "#D7AA72"),
	stone: pal("#2C3032", "#41474A", "#585F62", "#71787A", "#8A9192", "#A5ABAA", "#C2C6C3"),
	cap: pal("#2E1A10", "#452818", "#5E3A22", "#794D2D", "#93633A", "#AE7C4C"),
	trunk: pal("#22150C", "#352113", "#4C301B", "#654126"),
	// Chiseled cliff rock: deep slate crevices up to warm tan-gray sunlit planes.
	crag: pal("#171B26", "#232937", "#323846", "#444852", "#5B5B5E", "#756F68", "#918672", "#AE9F84", "#CBBB9C"),
	// Far mountains: cool steel-blue lit faces, slate-indigo shadow faces, white / ice-blue snow.
	mtnLit: pal("#3A4C7A", "#4A6090", "#5B76A6", "#6F8DBC", "#88A6D0"),
	mtnShade: pal("#141832", "#1B2142", "#232B52", "#2D3762", "#384473"),
	ice: pal("#6D86BA", "#8DA6D6", "#B2C8EA", "#D8E6F8", "#FFFFFF"),
	waterDeep: pal("#06283E", "#0A3A58", "#0F4F74", "#166690"),
	berry: pal("#8E1630", "#C82848", "#F05A70"),
};
const SKY_HAZE = [206, 228, 238];
const Art = require("./art");
const CANOPY = { leaf: Art.P.leafDeep, jade: Art.P.jade }; // Leafcrown's own crown palettes
const mix = (a, b, t) => a.map((v, k) => Math.round(v + (b[k] - v) * t));

// ---------- geometry helpers ----------
function inPoly(pts, x, y) {
	let inside = false;
	for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
		const [xi, yi] = pts[i];
		const [xj, yj] = pts[j];
		if (yi > y !== yj > y && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) inside = !inside;
	}
	return inside;
}
function bounds(pts) {
	let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
	for (const [x, y] of pts) (x0 = Math.min(x0, x)), (y0 = Math.min(y0, y)), (x1 = Math.max(x1, x)), (y1 = Math.max(y1, y));
	return [Math.floor(x0), Math.floor(y0), Math.ceil(x1), Math.ceil(y1)];
}
// Fill a polygon with shader(x, y) -> colour | null (pixel centres).
function fillPoly(img, pts, shader) {
	const [x0, y0, x1, y1] = bounds(pts);
	for (let y = y0; y <= y1; y++)
		for (let x = x0; x <= x1; x++) if (inPoly(pts, x + 0.5, y + 0.5)) {
			const c = shader(x, y);
			if (c) img.set(x, y, c);
		}
}
// Catmull-Rom through points -> dense polyline (for crests and the river).
function spline(points, steps = 12) {
	const out = [];
	for (let i = 0; i < points.length - 1; i++) {
		const p0 = points[Math.max(0, i - 1)];
		const p1 = points[i];
		const p2 = points[i + 1];
		const p3 = points[Math.min(points.length - 1, i + 2)];
		for (let s = 0; s < steps; s++) {
			const t = s / steps;
			const t2 = t * t;
			const t3 = t2 * t;
			const f = (a, b, c, d) => 0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3);
			out.push([f(p0[0], p1[0], p2[0], p3[0]), f(p0[1], p1[1], p2[1], p3[1])]);
		}
	}
	out.push(points[points.length - 1]);
	return out;
}
// A crest profile y(x) from control points (sorted by x), linear between spline samples.
function profile(points) {
	const pts = spline(points, 16);
	return (x) => {
		if (x <= pts[0][0]) return pts[0][1];
		for (let i = 1; i < pts.length; i++)
			if (x <= pts[i][0]) {
				const [ax, ay] = pts[i - 1];
				const [bx, by] = pts[i];
				return ay + ((by - ay) * (x - ax)) / Math.max(1e-6, bx - ax);
			}
		return pts[pts.length - 1][1];
	};
}
// Darken what is already painted (cast shadows), dithered so it stays pixel-crisp.
const SHADE = [18, 46, 52];
function darken(img, x, y, amt) {
	const p = img.get(x, y);
	if (!p || p[3] === 0) return;
	img.set(x, y, mix(p, SHADE, amt));
}
function shadowEllipse(img, cx, cy, rx, ry, amt) {
	for (let y = Math.floor(cy - ry); y <= cy + ry; y++)
		for (let x = Math.floor(cx - rx); x <= cx + rx; x++) {
			const dx = (x + 0.5 - cx) / rx;
			const dy = (y + 0.5 - cy) / ry;
			if (dx * dx + dy * dy <= 1) darken(img, x, y, amt);
		}
}
function shadowPoly(img, pts, amt) {
	const [x0, y0, x1, y1] = bounds(pts);
	for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) if (inPoly(pts, x + 0.5, y + 0.5)) darken(img, x, y, amt);
}

// ---------- props ----------
// Multi-lobe tree: 3-4 overlapping shaded foliage puffs over a dark trunk, a soft cast shadow to the
// lower right, inked. (x, y) = trunk foot. `s` ~ crown radius in art px.
function tree(img, x, y, s, seed, p = C.leaf, o = {}) {
	const r = rng(seed);
	if (o.shadow !== false) shadowEllipse(img, x + s * 0.7, y + 0.5, s * 1.25, Math.max(1.2, s * 0.32), 0.38);
	const draw = (t) => {
		const trunkH = Math.max(2, Math.round(s * 0.9));
		const tw = s >= 6 ? 2 : 1;
		for (let j = 0; j < trunkH; j++)
			for (let i = 0; i < tw + (j > trunkH - 2 && s >= 5 ? 1 : 0); i++) t.set(x - Math.floor(tw / 2) + i - (j > trunkH - 2 && s >= 5 ? 0 : 0), y - j, C.trunk[i === 0 ? 2 : 1]);
		if (s >= 7) {
			// Two limbs forking into the crown.
			t.line(x, y - trunkH + 1, x - s * 0.35, y - trunkH - s * 0.35, C.trunk[2]);
			t.line(x + 1, y - trunkH + 1, x + s * 0.3, y - trunkH - s * 0.3, C.trunk[1]);
		}
		const cy = y - trunkH - s * 0.55;
		const lobes = s >= 5 ? 4 : 3;
		const spec = [
			[-0.5, 0.15, 0.7, -0.18],
			[0.5, 0.1, 0.72, -0.24],
			[0.02, -0.38, 0.78, 0.02],
			[-0.12, 0.28, 0.66, 0.08],
		];
		for (let i = 0; i < lobes; i++) {
			const [dx, dy, rs, base] = spec[i];
			const jx = (r() - 0.5) * s * 0.18;
			if (s >= 4) leafMass(t, x + dx * s + jx, cy + dy * s, s * rs, seed * 7 + i, { p, base: base + (o.tone ?? 0), squash: 0.86, sprigs: 1.1 });
			else blob(t, x + dx * s + jx, cy + dy * s, Math.max(1.3, s * rs), p, { seed: seed * 7 + i, lobes: 6, bump: 0.25, base: 0.1 + base + (o.tone ?? 0), range: 0.85 });
		}
	};
	if (o.ink === false) draw(img);
	else outlined(img, draw, o.inkCol ?? C.ink);
}
// Tiered evergreen with a lit left flank.
function pine(img, x, y, h, seed, o = {}) {
	x = Math.round(x);
	if (o.shadow !== false) shadowEllipse(img, x + h * 0.28, y + 0.5, h * 0.42, Math.max(1, h * 0.09), 0.4);
	outlined(img, (t) => {
		const tiers = Math.max(3, Math.round(h / 6));
		for (let k = 0; k < tiers; k++) {
			const top = y - h + (k * h * 0.78) / tiers;
			const th = (h * 0.42) * (0.75 + k * 0.08);
			const half = (h * 0.16) * (0.75 + k * 0.32);
			for (let j = 0; j < th; j++) {
				const w = Math.round((j / th) * half);
				for (let i = -w; i <= w; i++) {
					const u = (i + w) / (2 * w + 1);
					let v = 0.78 - u * 0.62 + (j > th - 2 ? -0.25 : 0) + (hash2(x + i, Math.round(top + j), seed) - 0.5) * 0.2;
					t.set(x + i, top + j, pick(C.pine, v, x + i, top + j));
				}
			}
		}
		t.rect(x, y - 2, 1, 3, C.trunk[1]);
	}, C.ink);
}
function bush(img, x, y, r, seed, p = C.leaf, tone = 0) {
	shadowEllipse(img, x + r * 0.6, y + 0.5, r * 1.1, Math.max(1, r * 0.3), 0.32);
	outlined(img, (t) => {
		leafMass(t, x - r * 0.45, y - r * 0.45, r * 0.72, seed, { p, base: -0.1 + tone, squash: 0.8, sprigs: 1 });
		leafMass(t, x + r * 0.45, y - r * 0.4, r * 0.7, seed + 1, { p, base: -0.05 + tone, squash: 0.8, sprigs: 1 });
		leafMass(t, x, y - r * 0.75, r * 0.75, seed + 2, { p, base: 0.08 + tone, squash: 0.8, sprigs: 1.2 });
	}, C.ink);
}
function rock(img, x, y, rx, ry, seed, o = {}) {
	if (o.wet) for (let i = -rx - 1; i <= rx + 1; i++) img.set(x + i, y + 1, C.foam[i % 3 === 0 ? 3 : 2]);
	outlined(img, (t) => {
		t.shade(x - rx - 1, y - ry - 1, x + rx + 1, y + 1, (px, py) => {
			const dx = (px + 0.5 - x) / rx;
			const dy = (py + 0.5 - y) / ry;
			const ang = Math.atan2(dy, dx);
			const edge = 0.85 + 0.15 * hash2(Math.floor((ang + 4) * 1.8), seed, 3);
			if (dx * dx + dy * dy > edge * edge || dy > 0.7) return null;
			const facet = hash2(Math.floor((ang + 4) * 2.2), Math.floor((dx * dx + dy * dy) * 2), seed);
			let v = 0.62 - dx * 0.3 - dy * 0.4 + (facet - 0.5) * 0.25;
			if (o.moss && dy < -0.25 && dx < 0.5) return pick(C.moss, v + 0.1, px, py);
			return pick(o.p ?? C.stone, v, px, py);
		});
	}, C.inkStone);
}
// A split-rail fence that follows the ground: ground(x) gives the turf row under each column, so every post
// stands on the slope and both rails run parallel to it. Posts every 4 px, inked caps, lit left faces.
function fence(img, ground, x0, x1, seed, o = {}) {
	const gap = o.gap ?? 4;
	const yAt = (x) => Math.round(ground(x));
	for (let x = x0; x <= x1; x++) {
		const y = yAt(x);
		img.set(x, y - 4, C.wood[6]);
		img.set(x, y - 3, C.wood[2]);
		img.set(x, y - 2, C.wood[5]);
		img.set(x, y - 1, C.wood[2]);
		darken(img, x + 1, y + 1, 0.18); // soft shadow on the turf
	}
	for (let x = x0; x <= x1; x += gap) {
		const y = yAt(x);
		img.set(x, y - 6, C.inkWood);
		img.set(x, y - 5, C.wood[6]);
		for (let j = -4; j <= 0; j++) img.set(x, y + j, j === -4 ? C.wood[5] : C.wood[3]);
		img.set(x, y + 1, C.wood[1]); // post foot sunk in the grass
		darken(img, x + 1, y + 1, 0.35);
	}
}
// Wildflower meadow patches: each flower is a 4-petal head round a contrasting centre on a green stem
// with a leaf (near meadows), or a 2-pixel bud on a stem (far slopes). Only drawn on open grass.
// [petal, centre, shape]: cross = 4-petal head, spike = lavender spire, bell = nodding bluebells.
const PETALS = [
	["#D8283C", "#2A1418", "cross"], // crimson poppy
	["#FFFFFF", "#FFC23A", "cross"], // daisy
	["#FFD21E", "#E0780E", "cross"], // buttercup
	["#A97BE6", "#6E44B8", "spike"], // lavender
	["#5C86EE", "#B8CCFF", "bell"], // bluebell
	["#F2678C", "#FFD34E", "cross"], // pink campion
];
function onGrass(img, x, y) {
	const p = img.get(x, y);
	return p && p[3] === 255 && p[1] > p[0] + 12 && p[1] > p[2] + 4;
}
function flowerPatch(img, cx, cy, n, seed, o = {}) {
	const r = rng(seed);
	const spread = o.spread ?? 7;
	const big = o.big ?? true;
	const kind = o.kind !== undefined ? PETALS[o.kind] : PETALS[seed % PETALS.length];
	const placed = [];
	for (let i = 0; i < n * 4 && placed.length < n; i++) {
		const x = Math.round(cx + (r() - 0.5) * spread * 2);
		const y = Math.round(cy + (r() - 0.5) * spread * 0.8);
		if (placed.some(([px, py]) => Math.abs(px - x) < (big ? 3 : 2) && Math.abs(py - y) < 3)) continue;
		const need = big ? [[0, 0], [-1, 0], [1, 0], [0, -1], [0, 2]] : [[0, 0], [0, 1]];
		if (!need.every(([dx, dy]) => onGrass(img, x + dx, y + dy))) continue;
		placed.push([x, y]);
		const [p, c, shape] = r() < (o.pure ?? 0.75) ? kind : PETALS[Math.floor(r() * PETALS.length)];
		const petal = hex(p);
		const centre = hex(c);
		const shadeP = mix(petal, [50, 30, 70], 0.28);
		if (!big) {
			img.set(x, y, petal);
			if (shape !== "cross") img.set(x, y - 1, shadeP);
			img.set(x, y + 1, C.grass[2]);
			continue;
		}
		img.set(x, y + 1, C.grass[1]);
		img.set(x, y + 2, C.grass[2]);
		img.set(x + (r() < 0.5 ? -1 : 1), y + 2, C.grass[5]); // leaf
		if (shape === "spike") {
			// Lavender: a violet spire of alternating lit / shaded florets.
			img.set(x, y - 2, petal);
			img.set(x, y - 1, shadeP);
			img.set(x, y, petal);
			img.set(x + 1, y - 1, centre);
			img.set(x - 1, y, centre);
		} else if (shape === "bell") {
			// Bluebells: an arched stem with two nodding bells.
			img.set(x, y, C.grass[3]);
			img.set(x + 1, y - 1, C.grass[3]);
			img.set(x - 1, y + 1, petal);
			img.set(x + 1, y, petal);
			img.set(x + 2, y + 1, shadeP);
			img.set(x - 1, y, centre);
		} else {
			img.set(x - 1, y, petal);
			img.set(x + 1, y, shadeP); // shaded right petal
			img.set(x, y - 1, petal);
			img.set(x, y, centre);
		}
	}
}
// A drift of mixed meadow flowers: several small single-species clusters around (cx, cy).
function meadowDrift(img, cx, cy, seed, o = {}) {
	const r = rng(seed);
	const groups = o.groups ?? 3;
	for (let g = 0; g < groups; g++)
		flowerPatch(img, cx + (r() - 0.5) * (o.spread ?? 14), cy + (r() - 0.5) * 4, o.n ?? 4, seed * 13 + g, { kind: Math.floor(r() * PETALS.length), spread: o.cluster ?? 4, big: o.big, pure: 0.85 });
}
// Fern tuft: arching fronds with paired leaflets, lit on top.
function fern(img, x, y, s, seed) {
	const r = rng(seed);
	const fronds = 4 + Math.floor(r() * 2);
	for (let f = 0; f < fronds; f++) {
		const dir = f % 2 ? 1 : -1;
		const reach = s * (0.6 + r() * 0.5);
		const lift = s * (0.5 + r() * 0.5);
		for (let i = 0; i <= reach; i++) {
			const u = i / reach;
			const fx = Math.round(x + dir * i);
			const fy = Math.round(y - lift * Math.sin(u * Math.PI * 0.9) - u * 0.5);
			img.set(fx, fy, C.leaf[u < 0.5 ? 4 : 5]);
			if (i % 2 === 0) img.set(fx, fy - 1, C.leaf[6]);
			if (i % 2 === 1) img.set(fx, fy + 1, C.leaf[3]);
		}
	}
	img.set(x, y, C.leaf[2]);
}
// Mossy field stone: an angular boulder with a moss cap and a cast shadow.
function fieldStone(img, x, y, w, seed) {
	w = Math.max(3, w);
	const h = Math.max(2, Math.round(w * 0.6));
	shadowEllipse(img, x + w * 0.5, y + 0.5, w * 0.8, 1.2, 0.35);
	// Too small for facets: a lit left plane, a shaded right plane, a moss cap on the upper left, inked.
	outlined(img, (t) => {
		for (let j = 0; j < h; j++) {
			const inset = j === 0 ? 1 : 0;
			for (let i = inset; i < w - (j === 0 ? 0 : 0); i++) {
				const px = Math.round(x - w / 2) + i;
				const py = y - h + 1 + j;
				const u = i / Math.max(1, w - 1);
				let c = pick(C.crag, 0.82 - u * 0.55 - j * 0.08 + (hash2(px, py, seed) - 0.5) * 0.1, px, py);
				if (j === 0 && u < 0.7) c = C.moss[hash2(px, 0, seed) > 0.5 ? 4 : 3];
				t.set(px, py, c);
			}
		}
	}, C.inkStone);
}
// A shrub, optionally flowering or hung with berries.
function shrub(img, x, y, r, seed, o = {}) {
	bush(img, x, y, r, seed, o.p ?? C.leaf, o.tone ?? 0);
	if (!o.berries && !o.blossom) return;
	const rr = rng(seed + 5);
	const n = Math.round(r * 2.2);
	for (let i = 0; i < n; i++) {
		const a = -Math.PI * (0.1 + rr() * 0.8);
		const d = r * (0.3 + rr() * 0.6);
		const bx = Math.round(x + Math.cos(a) * d);
		const by = Math.round(y - r * 0.55 + Math.sin(a) * d * 0.7);
		if (!img.alpha(bx, by)) continue;
		if (o.berries) {
			img.set(bx, by, C.berry[1]);
			img.set(bx - 1, by - 1, C.berry[2]);
		} else img.set(bx, by, hex(o.blossom));
	}
}
// A soft sunlit patch on the grass (dithered toward the bright shades).
function sunPatch(img, cx, cy, rx, ry, amt = 0.5) {
	for (let y = Math.floor(cy - ry); y <= cy + ry; y++)
		for (let x = Math.floor(cx - rx); x <= cx + rx; x++) {
			const dx = (x + 0.5 - cx) / rx;
			const dy = (y + 0.5 - cy) / ry;
			const d = dx * dx + dy * dy;
			if (d > 1 || !onGrass(img, x, y)) continue;
			const t = (1 - d) * amt;
			if (t > ((x * 7 + y * 13) % 16) / 16) img.set(x, y, mix(img.get(x, y), hex("#C8EC7A"), 0.35));
		}
}
// A small distant split-rail fence (3 px tall) following the ground.
function smallFence(img, ground, x0, x1) {
	for (let x = x0; x <= x1; x++) {
		const y = Math.round(ground(x));
		img.set(x, y - 2, C.wood[6]);
		img.set(x, y - 1, C.wood[3]);
	}
	for (let x = x0; x <= x1; x += 3) {
		const y = Math.round(ground(x));
		img.set(x, y - 3, C.wood[5]);
		img.set(x, y - 2, C.wood[2]);
		img.set(x, y - 1, C.wood[2]);
		img.set(x, y, C.wood[1]);
	}
}
// A winding dirt footpath through control points: worn earth with a sunlit edge and pebbles.
function footpath(img, pts, w0, w1, seed) {
	const path = spline(pts, 20);
	path.forEach(([px, py], i) => {
		const t = i / (path.length - 1);
		const half = w0 + (w1 - w0) * t;
		for (let x = Math.floor(px - half); x <= px + half; x++) {
			const y = Math.round(py);
			if (!onGrass(img, x, y) && !isPath(img, x, y)) continue;
			const u = (x + 0.5 - px) / Math.max(0.5, half);
			let v = 0.62 - u * 0.2 + (hash2(x, y, seed) - 0.5) * 0.2;
			if (hash2(x, y, seed + 1) > 0.93) v = 0.95;
			img.set(x, y, pick(C.dirt, v, x, y));
		}
	});
}
function isPath(img, x, y) {
	const p = img.get(x, y);
	return p && p[0] > p[1] && p[1] > p[2] && p[0] < 220;
}
// Chiseled rock formation inside polygon `pts`: Voronoi facets, each a flat plane lit by its own normal
// (sun from the upper left), slate crevices along the facet seams, sunlit tan-gray highlights on their
// upper-left edges, vertical cracks, and an optional moss cap draped over the top edge. Inked.
function crag(img, pts, seed, o = {}) {
	const r = rng(seed);
	const [x0, y0, x1, y1] = bounds(pts);
	const nf = o.facets ?? Math.max(3, Math.round(((x1 - x0) * (y1 - y0)) / 30));
	const sites = [];
	for (let i = 0; i < nf; i++) {
		const sx = x0 + r() * (x1 - x0);
		const sy = y0 + r() * (y1 - y0);
		// Facet normal: mostly facing the viewer, tilted; lit when tilted toward the upper left.
		const a = r() * Math.PI * 2;
		const tilt = 0.35 + r() * 0.5;
		sites.push({ sx, sy, lit: 0.5 + Math.cos(a - Math.PI * 1.25) * tilt * 0.5 });
	}
	const near = (x, y) => {
		let a = Infinity, b = Infinity, ai = 0;
		for (let i = 0; i < sites.length; i++) {
			const d = Math.hypot((x - sites[i].sx) * 0.8, y - sites[i].sy);
			if (d < a) (b = a), (a = d), (ai = i);
			else if (d < b) b = d;
		}
		return [ai, b - a];
	};
	const base = o.base ?? 0.08;
	outlined(img, (t) => {
		fillPolyOn(t, pts, (x, y) => {
			const [i, gap] = near(x + 0.5, y + 0.5);
			const s = sites[i];
			const top = (y - y0) / Math.max(1, y1 - y0);
			let v = 0.18 + s.lit * 0.62 - top * 0.18 + base + (hash2(x, y, seed) - 0.5) * 0.08;
			if (gap < 0.9) {
				// Seam: dark crevice under / right of a facet, bright arris above / left of it.
				const [j] = near(x + 1.5, y + 1.5);
				v = j === i ? 0.88 + base : 0.04;
			}
			return pick(C.crag, v, x, y);
		});
		// Vertical cracks with a lit lip on their left.
		if (o.crack !== false)
			for (let k = 0; k < Math.max(1, Math.round((x1 - x0) / 6)); k++) {
				let cx = Math.round(x0 + 2 + r() * (x1 - x0 - 4));
				const cy = Math.round(y0 + 2 + r() * (y1 - y0) * 0.4);
				const len = 3 + Math.round(r() * (y1 - y0) * 0.5);
				for (let j = 0; j < len; j++) {
					if (r() < 0.25) cx += r() < 0.5 ? -1 : 1;
					if (!t.alpha(cx, cy + j) || !t.alpha(cx, cy + j + 1)) break;
					t.set(cx, cy + j, C.crag[0]);
					if (t.alpha(cx - 1, cy + j)) t.set(cx - 1, cy + j, C.crag[7]);
				}
			}
		// Moss draped over the top edge, with drips.
		if (o.moss) {
			for (let x = x0; x <= x1; x++) {
				let y = y0 - 1;
				while (y <= y1 && !t.alpha(x, y)) y++;
				if (y > y1 || hash2(x, 1, seed) > o.moss + 0.45) continue;
				const d = Math.min(o.mossMax ?? 9, 1 + Math.round(hash2(x, 2, seed) * 2) + (hash2(x, 3, seed) > 0.85 ? 2 : 0));
				for (let j = 0; j < d; j++) if (t.alpha(x, y + j)) t.set(x, y + j, C.moss[j === 0 ? 5 : j === 1 ? 3 : 2]);
			}
		}
	}, C.inkStone);
}
// fillPoly into any image (crag draws into a scratch layer).
function fillPolyOn(img, pts, shader) {
	const [x0, y0, x1, y1] = bounds(pts);
	for (let y = y0; y <= y1; y++)
		for (let x = x0; x <= x1; x++) if (inPoly(pts, x + 0.5, y + 0.5)) {
			const c = shader(x, y);
			if (c) img.set(x, y, c);
		}
}
// An angular block outline: a chiseled boulder / cliff column around (cx, bottom).
function blockPts(cx, bottom, w, h, seed) {
	const r = rng(seed);
	const j = () => (r() - 0.5) * 2;
	return [
		[cx - w / 2 + j(), bottom],
		[cx - w / 2 - 0.5 + j() * 0.5, bottom - h * (0.45 + r() * 0.2)],
		[cx - w * 0.3 + j(), bottom - h + r() * 1.5],
		[cx + w * 0.05 + j(), bottom - h - 0.5 * r()],
		[cx + w * 0.35 + j(), bottom - h + 1 + r() * 2],
		[cx + w / 2 + 0.5 + j() * 0.5, bottom - h * (0.4 + r() * 0.2)],
		[cx + w / 2 + j(), bottom],
	];
}
function tufts(img, x0, y0, x1, y1, n, seed) {
	const r = rng(seed);
	for (let i = 0; i < n; i++) {
		const x = Math.round(x0 + r() * (x1 - x0));
		const y = Math.round(y0 + r() * (y1 - y0));
		const p = img.get(x, y);
		if (!p || p[3] < 255 || p[1] < p[0] + 10 || p[1] < p[2]) continue;
		tuft(img, x, y, 2 + Math.round(r() * 2), seed + i, 0.15);
	}
}

// ---------- terrain ----------
// A range of peaks drawn column by column. Each peak owns the columns where it is highest; its ridge line
// (a slightly wandering spine from the summit) splits a cool steel-blue sunlit face on the left from a deep
// slate-indigo shadow face on the right. Gullies (diagonal streaks) break each face into spurs, and the
// snow caps run down the gullies in fingers: white on the lit side, ice-blue in shadow, with a crisp 1 px
// ice rim against the sky and a dark seam where snow meets rock.
function range(img, peaks, o) {
	const top = (x) => {
		let best = Infinity;
		let who = 0;
		for (let i = 0; i < peaks.length; i++) {
			const [px, py, sl, sr] = peaks[i];
			const d = x - px;
			const y = py + (d < 0 ? -d * sl : d * sr) + (noise(x, i, 2, 0, o.seed) - 0.5) * o.jag + (noise(x, i, 7, 0, o.seed + 1) - 0.5) * o.jag * 1.6;
			if (y < best) (best = y), (who = i);
		}
		return [best, who];
	};
	const tops = [];
	for (let x = 0; x < W; x++) tops.push(top(x));
	for (let x = 0; x < W; x++) {
		const [t0, who] = tops[x];
		const [px, py, , , cap] = peaks[who];
		const yt = Math.round(t0);
		for (let y = yt; y < o.bottom; y++) {
			const depth = y - py;
			const spine = px + Math.sin(depth * 0.35 + who) * 1.2 + depth * 0.18; // ridge line drifts right as it falls
			const left = x + 0.5 < spine;
			// Gullies: streaks parallel to each face's fall line.
			const g = noise(x * 0.9 + y * (left ? 0.75 : -0.75), y * 0.25, 3.2, 0, o.seed + 2);
			const gully = g < 0.38;
			const snowLine = py + (cap ?? 0) * (o.capScale ?? 1) + (noise(x, 0, 4, 0, o.seed + 3) - 0.5) * 5 + (g > 0.62 ? 4 : g < 0.38 ? -3 : 0);
			let c;
			if (cap && y < snowLine) {
				const v = (left ? 0.88 : 0.38) + (g - 0.5) * 0.35 + (Math.abs(x + 0.5 - spine) < 1 && !left ? -0.2 : 0);
				c = pick(C.ice, v, x, y);
				if (y === yt) c = left ? C.ice[4] : C.ice[1]; // crisp rim against the sky
			} else if (cap && y - snowLine < 1) c = C.mtnShade[0]; // dark seam under the snow
			else {
				const v = 0.55 + (g - 0.5) * 0.7 - clamp((y - snowLine) * 0.008, 0, 0.25) + (gully ? -0.18 : 0);
				c = pick(left ? C.mtnLit : C.mtnShade, v, x, y);
				if (Math.abs(x + 0.5 - spine) < 0.8 && left) c = C.mtnLit[4]; // sunlit arris along the ridge
				if (y === yt) c = left ? C.mtnLit[3] : C.mtnShade[3];
			}
			img.set(x, y, mix(c, SKY_HAZE, cap && y < snowLine ? 0 : clamp((y - o.hazeFrom) / 60, 0, o.haze)));
		}
	}
}
function mountains(img) {
	// Far snowy range: a few big, distinct peaks (the centre stays lower, behind the river's source).
	// [x, summit y, left slope, right slope, snow depth]
	range(img, [
		[-6, 8, 0.7, 0.75, 13], [30, 16, 0.8, 0.85, 9], [70, 1, 0.68, 0.72, 17], [118, 14, 0.8, 0.7, 11],
		[160, 9, 0.75, 0.8, 13], [214, 20, 0.85, 0.8, 8], [262, 10, 0.7, 0.75, 12], [312, 0, 0.66, 0.7, 18],
		[358, 13, 0.8, 0.75, 11], [404, 5, 0.7, 0.7, 14],
	], { seed: 41, jag: 1.6, bottom: 62, hazeFrom: 34, haze: 0.12, capScale: 1.35 });
	// Nearer foothill range: darker steel blue, only a dusting of snow on the tallest shoulders.
	range(img, [
		[0, 33, 0.8, 0.9, 3], [46, 31, 0.9, 0.8, 4], [100, 36, 0.8, 0.9], [150, 38, 0.9, 0.9],
		[238, 40, 0.9, 0.9], [292, 32, 0.8, 0.85, 3], [350, 35, 0.9, 0.8], [400, 31, 0.8, 0.8, 4],
	], { seed: 45, jag: 1.2, bottom: 64, hazeFrom: 36, haze: 0.16 });
}

const FAR_TOP = profile([[-10, 47], [40, 44], [90, 48], [140, 46], [200, 52], [250, 47], [310, 45], [360, 48], [410, 44]]);
// Contour-terraced hillside colour at (x, y), t0 = the hill's crest row there: rolling sunlit swells, warm
// golden-green meadow patches, and every `step` rows a terrace (a bright grass lip over a 1 px earthen
// ledge) whose contour wobbles with the hill, so the slope reads as layered terraces, never a flat strip.
function terraceShade(x, y, t0, o) {
	const d = y - t0 + (noise(x, o.seed, 16, 0, o.seed + 1) - 0.5) * 4 + Math.sin(x * 0.045 + o.seed) * 1.5;
	const ph = ((d % o.step) + o.step) % o.step;
	const swell = noise(x * 0.6, y, 9, 0, o.seed + 2);
	let v = o.base - (y - t0) * o.fall + (swell - 0.5) * 0.4 + (hash2(x, y, o.seed) - 0.5) * 0.08;
	const warm = noise(x, y * 1.4, 20, 0, o.seed + 3) > 0.58;
	if (y - t0 < 1) return pick(o.p, 0.95, x, y);
	if (d > 2 && ph < 1) v += 0.3; // sunlit terrace lip
	else if (d > 2 && ph >= o.step - 1) return mix(pick(C.dirt, 0.45 + swell * 0.3, x, y), o.p[2], 0.5); // earthen ledge
	else if (d > 2 && ph >= o.step - 2) v -= 0.18; // shade under the next lip
	const c = pick(o.p, v, x, y);
	return warm ? mix(c, pick(C.olive, v + 0.15, x, y), 0.45) : c;
}
function farHills(img) {
	for (let x = 0; x < W; x++) {
		const t0 = Math.round(FAR_TOP(x) + (noise(x, 0, 9, 0, 51) - 0.5) * 2);
		for (let y = t0; y < 80; y++) img.set(x, y, mix(terraceShade(x, y, t0, { p: C.hillFar, base: 0.66, fall: 0.012, step: 5, seed: 52 }), SKY_HAZE, 0.1));
	}
	// The river's source: a shaded crease folding down between two far hills.
	for (let y = 42; y < 64; y++)
		for (let x = 232; x < 274; x++) {
			const cx = riverAt(Math.max(RIVER_TOP, y)) ?? SOURCE[0];
			const d = Math.abs(x + 0.5 - cx) / (3 + Math.abs(y - SOURCE[1]) * 0.45);
			if (d < 1 && img.alpha(x, y)) darken(img, x, y, (y < SOURCE[1] ? 0.4 : 0.26) * (1 - d));
		}
}

// The two windmill ridges and the meadow/terrace bowl between them.
const LEFT_RIDGE = profile([[-10, 60], [30, 58], [72, 62], [100, 64], [130, 70], [165, 78], [200, 86]]);
const RIGHT_RIDGE = profile([[190, 80], [225, 72], [262, 70], [300, 74], [340, 80], [372, 76], [410, 72]]);
const BOWL_TOP = profile([[-10, 58], [120, 60], [200, 62], [260, 58], [410, 60]]);
function meadow(x, y, seed, light = 0) {
	// Soft rolling meadow: big sunlit swells, darker hollows, fine mowing stripes.
	const swell = noise(x, y * 1.6, 22, 0, seed);
	const stripe = Math.sin((x * 0.35 + y * 1.1) * 0.9) > 0.55 ? 0.08 : 0;
	return 0.48 + (swell - 0.5) * 0.55 + stripe + light + (hash2(x, y, seed) - 0.5) * 0.12;
}
function midlands(img) {
	// Bowl (behind both ridges): terraced meadows at mid-distance.
	for (let x = 0; x < W; x++) {
		const t0 = Math.round(BOWL_TOP(x));
		for (let y = t0; y < 130; y++) img.set(x, y, mix(terraceShade(x, y, t0, { p: C.grass, base: 0.66, fall: 0.006, step: 6, seed: 61 }), SKY_HAZE, clamp(0.14 - (y - t0) * 0.006, 0.03, 0.14)));
	}
}
// The upper hillside band (far hills + the bowl behind both windmill ridges): hedgerows of small round
// oaks and pine clumps along the terrace contours, split-rail fences, winding footpaths, mossy boulders,
// shrubs and flower drifts. Drawn before the ridges, which overlap its lower edge. The centre, behind the
// river's source and the prompt text, keeps only low details so it stays open and readable.
function upperDecor(img) {
	const r = rng(53);
	const hedge = C.leaf.map((c) => mix(c, [70, 120, 90], 0.12));
	const far = { inkCol: hex("#1E3A2A"), shadow: false };
	// Far-hill hedgerows (tiny trees with gaps) along a terrace contour.
	for (const [x0, x1, off] of [[-4, 64, 5], [92, 160, 4], [272, 336, 6], [344, 404, 5]])
		for (let x = x0; x <= x1; x += 3 + Math.floor(r() * 3)) {
			if (r() < 0.22) continue;
			const y = Math.round(FAR_TOP(x) + off + Math.sin(x * 0.09) * 1.2);
			if (y >= BOWL_TOP(x) - 1) continue;
			tree(img, x, y, 1.6 + r() * 0.8, 5300 + x, r() < 0.35 ? C.olive : hedge, far);
		}
	for (const [x, h] of [[14, 6], [19, 8], [24, 6], [108, 6], [113, 7], [376, 7], [381, 9], [386, 6]]) farPine(img, x, FAR_TOP(x) + 7, h, 1450 + x);
	footpath(img, [[0, 57], [14, 54], [26, 53], [40, 50], [54, 48]], 0.6, 0.3, 531);
	// Bowl, right of the river: an oak row on a ledge, a fence, a footpath winding up to the far hills,
	// pines, boulders and flowers.
	footpath(img, [[268, 75], [284, 70], [300, 67], [318, 63], [338, 61], [356, 59]], 1.2, 0.5, 532);
	smallFence(img, (x) => BOWL_TOP(x) + 11, 320, 360);
	smallFence(img, (x) => BOWL_TOP(x) + 7, 274, 296);
	for (const [x, dy, s, pal] of [[270, 7, 2.8, C.olive], [280, 6, 3.2, null], [290, 6, 2.6, null], [304, 8, 3, C.olive], [366, 9, 3.4, null], [374, 8, 2.8, C.olive], [398, 7, 3.2, null]])
		tree(img, x, BOWL_TOP(x) + dy, s, 5400 + x, pal ?? C.leaf, { inkCol: hex("#1E3A2A") });
	for (const [x, dy, h] of [[384, 10, 9], [389, 9, 11], [394, 11, 8], [344, 6, 8], [349, 7, 9]]) farPine(img, x, BOWL_TOP(x) + dy, h, 1460 + x);
	for (const [x, dy, w] of [[312, 9, 3], [330, 6, 2], [358, 12, 3], [286, 12, 2]]) fieldStone(img, x, BOWL_TOP(x) + dy, w, 5500 + x);
	shrub(img, 300, BOWL_TOP(300) + 12, 2.2, 5601, { berries: true });
	shrub(img, 336, BOWL_TOP(336) + 9, 2, 5602, { blossom: "#FFE9F0" });
	// Bowl centre (behind the left field): a low fence, a couple of small oaks, flowers.
	smallFence(img, (x) => BOWL_TOP(x) + 6, 128, 156);
	for (const [x, dy, s] of [[120, 6, 2.6], [164, 7, 2.4], [172, 8, 2.2]]) tree(img, x, BOWL_TOP(x) + dy, s, 5450 + x, s > 2.5 ? C.olive : C.leaf, { inkCol: hex("#1E3A2A") });
	fieldStone(img, 150, BOWL_TOP(150) + 9, 2, 5510);
	sunPatch(img, 230, 66, 16, 3, 0.5);
	sunPatch(img, 320, 66, 18, 3, 0.6);
	sunPatch(img, 140, 64, 14, 2.5, 0.5);
	for (const [x, y, seed] of [[136, 66, 5701], [182, 66, 5702], [246, 64, 5703], [262, 68, 5704], [326, 70, 5705], [292, 72, 5706], [360, 66, 5707], [40, 55, 5708], [74, 54, 5709]])
		meadowDrift(img, x, y, seed, { big: false, n: 4, spread: 12, groups: 3 });
}
// A terraced wheat field that follows its hill: band k's top runs along top(x, k) (a hill contour), each
// band a sunlit lip, warm striped body and an earthen drop-off. The ends round off and every border is
// dithered into the surrounding grass with tufts over it, so it reads as farmland on the hill, never a
// pasted rectangle.
function terraces(img, x0, x1, top, bands, depth, slant, seed, stagger = [3, -2]) {
	const smooth = (t) => t * t * (3 - 2 * t);
	const edges = [];
	for (let k = 0; k < bands; k++) {
		const xs = Math.round(x0 - k * stagger[0]);
		const xe = Math.round(x1 - k * stagger[1]);
		for (let x = xs; x <= xe; x++) {
			const e = Math.min(x - xs, xe - x);
			const round = smooth(clamp(e / 7, 0, 1));
			const ty = top(x, k);
			const t0 = Math.round(ty + (noise(x, k, 6, 0, seed) - 0.5) * 1.4 + (1 - round) * depth * 0.5);
			const bottom = Math.round(ty + depth - (1 - round) * depth * 0.2);
			if (bottom - t0 < 2) continue;
			for (let y = t0; y <= bottom; y++) {
				const fromTop = y - t0;
				const toBottom = bottom - y;
				const border = fromTop === 0 || x === xs || x === xe || (round < 1 && fromTop <= 1);
				if (border && (x + y) % 2 === 0 && toBottom > 1) continue; // grass shows through: dithered edge
				let c;
				if (toBottom === 0) c = C.dirt[1]; // earthen drop-off
				else if (toBottom === 1) c = C.dirt[3];
				else if (x >= xe - 1 && round > 0.4) c = C.gold[2]; // shaded right end
				else if (fromTop === 0 || x <= xs + 1) c = C.gold[6]; // sunlit lip and left end
				else {
					const row = Math.floor((x * slant + y * 2 + seed) / 3) % 2;
					let v = 0.72 - (fromTop / depth) * 0.35 + (row ? 0.1 : -0.12) + (hash2(x, y, seed) - 0.5) * 0.12;
					if ((x + y * 3 + seed) % 7 === 0) v += 0.15;
					c = pick(C.gold, v, x, y);
				}
				img.set(x, y, c);
			}
			// A grassy verge under each band's drop-off.
			img.set(x, bottom + 1, C.grass[3]);
			if (k === 0 || x % 3 === 0) edges.push([x, t0]);
		}
		edges.push([xs, Math.round(top(xs, k) + depth * 0.6)], [xe, Math.round(top(xe, k) + depth * 0.6)]);
	}
	// Grass tufts along the top border and both ends.
	const r = rng(seed + 7);
	for (const [x, y] of edges) if (r() < 0.22) tuft(img, x, y + 1, 2 + Math.round(r() * 2), seed * 31 + x, 0.2);
}
function ridgeHill(img, crest, x0, x1, bottom, seed, lightSide) {
	for (let x = x0; x <= x1; x++) {
		const t0 = Math.round(crest(x));
		for (let j = 1; j <= 4; j++) darken(img, x, t0 - j, 0.22 - j * 0.045);
		const slope = crest(x + 1) - crest(x - 1);
		for (let y = t0; y < bottom; y++) {
			const below = y - t0;
			let v = meadow(x, y, seed, 0.14) - below * 0.007;
			// Faces turned toward the upper-left sun are brighter; slopes falling away to the right are shaded.
			v += clamp(-slope * 0.9, -0.32, 0.28) * Math.max(0.35, 1 - below / 30) * (lightSide ?? 1);
			if (below < 2) v += 0.25;
			img.set(x, y, pick(C.grass, v, x, y));
		}
		img.set(x, t0, C.grass[7]);
		if (hash2(x, 9, seed) > 0.72) img.set(x, t0 - 1, C.grass[6]);
	}
}

// ---------- windmill ----------
// A stone-and-timber windmill: cobblestone foundation set into the crest, tapered plank tower (sunlit left
// wall, shadowed right wall), shingled cap, door, window, side stairs and crates, inked, with a long cast
// shadow down the hill to the lower right. Returns the sail hub (art px) for the animated sails.
function windmill(img, x, by, s, seed, stairsSide = 1) {
	const baseW = Math.round(26 * s);
	const baseH = Math.round(11 * s);
	const towerB = Math.round(19 * s);
	const towerT = Math.round(12 * s);
	const towerH = Math.round(33 * s);
	const capH = Math.round(9 * s);
	const top = by - baseH - towerH;
	// Cast shadow first (onto the hill).
	shadowPoly(img, [[x - baseW / 2 + 4, by], [x + baseW / 2, by - 2], [x + baseW / 2 + 30 * s, by + 4 * s], [x + 8 * s, by + 8 * s]], 0.42);
	outlined(img, (t) => {
		// Foundation: irregular cobbles, lit from the left, with a slight batter.
		const bx0 = Math.round(x - baseW / 2);
		for (let y = by - baseH; y < by; y++) {
			const row = Math.floor((by - 1 - y) / 3);
			const off = row % 2 ? 2 : 0;
			const batter = Math.round((y - (by - baseH)) / baseH * 1.5);
			for (let px = bx0 - batter; px < bx0 + baseW + batter; px++) {
				const col = Math.floor((px - bx0 + off) / 4 + hash2(row, 0, seed) * 0.5);
				const u = (px - bx0) / baseW;
				let v = 0.72 - u * 0.5 + (hash2(col, row, seed) - 0.5) * 0.35;
				if ((by - 1 - y) % 3 === 2 || (px - bx0 + off) % 4 === 0) v = 0.05;
				if (y === by - baseH) v = 0.95 - u * 0.4;
				if (hash2(px, y, seed + 3) > 0.93 && u < 0.6) {
					t.set(px, y, C.moss[3]);
					continue;
				}
				t.set(px, y, pick(C.stone, v, px, y));
			}
		}
		// Tower: tapered timber, horizontal planks, two corner posts, light from the left.
		for (let j = 0; j < towerH; j++) {
			const y = by - baseH - 1 - j;
			const half = (towerB + (towerT - towerB) * (j / towerH)) / 2;
			for (let px = Math.round(x - half); px <= Math.round(x + half); px++) {
				const u = (px - (x - half)) / (2 * half);
				let v = u < 0.3 ? 0.85 : u < 0.68 ? 0.6 : 0.28;
				v -= u * 0.12;
				if (j % 3 === 0) v -= 0.22; // plank seams
				if (Math.abs(u - 0.3) < 0.05 || Math.abs(u - 0.68) < 0.05) v = u < 0.5 ? 0.35 : 0.12; // corner posts
				v += (hash2(px, Math.floor(j / 3), seed) - 0.5) * 0.12;
				t.set(px, y, pick(C.wood, v, px, y));
			}
		}
		// A cross brace band halfway up.
		const midY = by - baseH - Math.round(towerH * 0.52);
		const halfMid = (towerB + (towerT - towerB) * 0.52) / 2;
		t.rect(Math.round(x - halfMid), midY, Math.round(halfMid * 2) + 1, 1, C.wood[1]);
		// Cap: rounded shingled hood, overhanging the tower.
		const capW = towerT + Math.round(6 * s);
		for (let j = 0; j < capH; j++) {
			const yy = top - j;
			const u = j / capH;
			const half = (capW / 2) * (1 - Math.pow(u, 1.25)) + 0.5;
			for (let px = Math.round(x - half); px <= Math.round(x + half); px++) {
				const lu = (px - (x - half)) / Math.max(1, 2 * half);
				let v = lu < 0.45 ? 0.82 - lu * 0.3 : 0.45 - (lu - 0.45) * 0.5;
				if (j % 2 === 1) v -= 0.18; // shingle courses
				if (j % 2 === 0 && (px + j) % 3 === 0) v -= 0.12;
				t.set(px, yy, pick(C.cap, v, px, yy));
			}
		}
		t.line(x, top - capH + 1, x, top, C.cap[1]); // ridge seam (lit side left of it)
		t.rect(Math.round(x - capW / 2) - 1, top + 1, capW + 3, 1, C.wood[1]); // eave
		t.set(x, top - capH, C.cap[5]);
		t.set(x, top - capH - 1, C.wood[1]); // finial
		// Door (arched planks) in the foundation, window up the tower, a small loft window.
		const dw = Math.max(4, Math.round(5 * s));
		const dh = Math.round(8 * s);
		for (let j = 0; j < dh; j++)
			for (let i = 0; i < dw; i++) {
				if (j === dh - 1 && (i === 0 || i === dw - 1)) continue;
				t.set(Math.round(x - dw / 2) + i, by - 1 - j, i % 2 ? C.wood[2] : C.wood[3]);
			}
		t.set(Math.round(x - dw / 2) + dw - 2, by - Math.round(dh / 2), hex("#E8C060"));
		const wy = by - baseH - Math.round(towerH * 0.32);
		t.rect(x - 2, wy - 3, 4, 5, C.wood[1]);
		t.rect(x - 1, wy - 2, 2, 3, hex("#20262E"));
		t.set(x - 1, wy - 2, hex("#6F8FA8"));
		t.rect(x - 1, by - baseH - Math.round(towerH * 0.78) - 1, 2, 2, hex("#20262E"));
		// Side stairs climbing to a landing at the tower foot, and crates.
		const sd = stairsSide;
		const sx = Math.round(x + sd * (baseW / 2 + 1));
		for (let st = 0; st < baseH; st++) {
			const yy = by - 1 - st;
			const xx = sx + sd * (baseH - st) * 0.55;
			t.rect(Math.round(Math.min(xx, xx + sd * 3)), yy, 3, 1, st % 2 ? C.wood[5] : C.wood[3]);
		}
		t.line(sx, by - baseH, Math.round(sx + sd * baseH * 0.55 + sd * 3), by - 1, C.wood[1]);
		const cx = Math.round(x - sd * (baseW / 2 + 5));
		for (const [ox, oy, cs] of [[0, 0, 5], [-sd * 6, 0, 5], [-sd * 3, -5, 5]]) {
			const x0 = cx + ox - 2;
			const y0 = by + oy - cs;
			for (let j = 0; j < cs; j++)
				for (let i = 0; i < cs; i++) {
					const edge = i === 0 || j === 0 || i === cs - 1 || j === cs - 1;
					t.set(x0 + i, y0 + j, edge ? (j === 0 ? C.wood[7] : i === 0 ? C.wood[5] : C.wood[2]) : i === j ? C.wood[3] : C.wood[5]);
				}
		}
	}, C.inkWood);
	// Hub on the cap front (the sails turn here).
	return { x: x + 0.5, y: top - Math.round(capH * 0.35) + 0.5 };
}

// One frame of four wooden lattice sails turning about their hub (angle in radians). R = sail length.
function sailFrame(R, angle) {
	const size = R * 2 + 3;
	const img = new Img(size, size);
	const c = size / 2;
	const ca = Math.cos(-angle);
	const sa = Math.sin(-angle);
	for (let y = 0; y < size; y++)
		for (let x = 0; x < size; x++) {
			const dx = x + 0.5 - c;
			const dy = y + 0.5 - c;
			for (let b = 0; b < 4; b++) {
				const a = (b * Math.PI) / 2;
				// Blade-local coordinates: u along the stock, v across (lattice on the trailing side).
				const rx = dx * ca - dy * sa;
				const ry = dx * sa + dy * ca;
				const u = rx * Math.cos(a) + ry * Math.sin(a);
				const v = -rx * Math.sin(a) + ry * Math.cos(a);
				if (u < -0.5 || u > R + 0.9) continue;
				const BW = 7.4;
				let col = null;
				let alpha = 255;
				const inBlade = v > -0.9 && v < BW + 0.9 && u > 4.2;
				const inStock = Math.abs(v) < 0.9;
				if (!inBlade && !inStock) continue;
				const rim = u > R || v > BW || (inBlade && u < 5.2) || (inStock && !inBlade && u > R);
				if (rim) col = C.inkWood;
				else if (inStock) col = u < 3 ? C.wood[1] : C.wood[3];
				else {
					const bar = ((u - 4.6) % 2.9) < 0.95;
					const rail = Math.abs(v - BW * 0.5) < 0.55;
					if (bar || rail) col = C.wood[6];
					else (col = C.wood[0]), (alpha = 120); // open lattice cells, shaded and see-through
				}
				img.set(x, y, col, alpha);
				break;
			}
		}
	// Hub boss.
	for (let y = -1; y <= 1; y++) for (let x = -1; x <= 1; x++) img.set(Math.floor(c) + x, Math.floor(c) + y, Math.abs(x) + Math.abs(y) === 2 ? C.wood[1] : C.wood[0]);
	img.set(Math.floor(c) - 1, Math.floor(c) - 1, C.wood[4]);
	return img;
}
const SAIL_R = 25;
const SAIL_FRAMES = 12;
function sails() {
	const size = SAIL_R * 2 + 3;
	const strip = new Img(size * SAIL_FRAMES, size);
	for (let f = 0; f < SAIL_FRAMES; f++) strip.blit(sailFrame(SAIL_R, (f / SAIL_FRAMES) * (Math.PI / 2) + 0.2), f * size, 0);
	return strip;
}

// ---------- waterfall + river ----------
const FALL = { x: 121, y: 100, w: 21, h: 32 }; // the falling sheet (art px), lip to pool: ~40% wider than before
const FALL_FRAMES = 4;
// The cascade inside the FALL rect: a curved lip rolling over the rock, an upper sheet, a churning foam
// ledge, then a wider lower sheet bowing out over the pool. Streaks scroll down 2 rows a frame (period 8,
// 4 frames = seamless) along curved bands; lanes alternate white foam streaks, bright turquoise / cerulean
// water and deep blue shadow streaks; the sheet is sunlit on the left and falls into shadow on the right.
const LEDGE = 13;
function fallEdges(j) {
	// Sheet width per row (curved): the lip, a slight bulge at the ledge, bowing wide toward the pool.
	const c = (FALL.w - 1) / 2;
	let half;
	if (j < LEDGE) half = 7 + (j / LEDGE) * 1.6;
	else if (j < LEDGE + 3) half = 9;
	else half = 8.2 + Math.sin(((j - LEDGE - 3) / (FALL.h - LEDGE - 3)) * Math.PI * 0.6) * 1.8;
	return [c - half, c + half];
}
function fallFrame(phase) {
	const img = new Img(FALL.w, FALL.h);
	const c = (FALL.w - 1) / 2;
	for (let j = 0; j < FALL.h; j++) {
		const [xl, xr] = fallEdges(j);
		for (let i = 0; i < FALL.w; i++) {
			if (i < Math.round(xl) || i > Math.round(xr)) continue;
			// Curved lip: the water rolls over an arched edge (centre lowest).
			const lip = Math.round(1.6 - Math.pow((i - c) / 7.5, 2) * 1.6);
			if (j < lip) continue;
			const u = (i - xl) / Math.max(1, xr - xl); // 0 = sunlit left edge, 1 = shaded right edge
			const seg = j < LEDGE ? 0 : 1;
			const lane = hash2(i, seg, 71);
			const kind = hash2(Math.floor(i / 2), seg, 73); // lanes 2 px wide: foam / water / deep
			const bow = Math.pow((i - c) / c, 2) * 2.5; // curved bands: the sheet bows toward the viewer
			const dash = (((Math.round(j - bow) - phase * 2 - Math.floor(lane * 8)) % 8) + 8) % 8;
			let v = 0.8 - u * 0.42 + (dash < 2 ? 0.24 : dash < 4 ? 0.06 : -0.14) + (lane - 0.5) * 0.12;
			let col;
			const churn = hash2(i, j + phase * 3, 72);
			if (j <= lip + 1) col = u < 0.75 ? C.foam[churn > 0.4 ? 3 : 2] : C.water[6]; // bright rolling lip
			else if (j >= LEDGE && j < LEDGE + 3) col = churn > 0.28 ? C.foam[churn > 0.62 ? 3 : 2] : C.water[6]; // foam ledge
			else if (j > FALL.h - 6) col = churn > 0.3 ? C.foam[churn > 0.68 ? 3 : 2] : C.foam[1]; // froth at the base
			else if (kind < 0.24) col = dash < 4 ? C.foam[dash < 2 ? 3 : 2] : C.water[6]; // white foam streak
			else if (kind > 0.8 || u > 0.86) col = dash < 2 ? C.water[3] : pick(C.waterDeep, 0.35 + v * 0.6, i, j); // deep blue shadow streak
			else if (v > 0.98) col = C.foam[2];
			else col = pick(C.water, v, i, j);
			img.set(i, j, col);
		}
	}
	return img;
}
function falls() {
	const strip = new Img(FALL.w * FALL_FRAMES, FALL.h);
	for (let f = 0; f < FALL_FRAMES; f++) strip.blit(fallFrame(f), f * FALL.w, 0);
	return strip;
}

function isWater(img, x, y) {
	const p = img.get(x, y);
	return p && p[3] === 255 && ((p[2] > p[0] + 30 && p[1] > p[0] + 25) || (p[0] > 190 && p[2] > 225));
}
// River centreline (far -> near) and width.
// The source sits a few rows inside a far hill, in the shaded crease between two hills (see farHills), so
// the stream appears from behind the fold rather than starting on a crest line.
const SOURCE = [256, 51];
const RIVER = spline([SOURCE, [249, 52], [240, 54], [226, 57], [216, 62], [208, 68], [203, 75], [201, 83], [205, 93], [203, 104], [196, 118], [192, 132], [186, 146], [194, 158], [206, 170], [210, 192]], 24);
const RIVER_TOP = SOURCE[1];
function riverAt(y) {
	let best = null;
	for (let i = 1; i < RIVER.length; i++) {
		const [ax, ay] = RIVER[i - 1];
		const [bx, by] = RIVER[i];
		if ((ay <= y && y <= by) || (by <= y && y <= ay)) {
			const t = by === ay ? 0 : (y - ay) / (by - ay);
			best = ax + (bx - ax) * t;
			break;
		}
	}
	return best;
}
function riverHalf(y) {
	if (y < 60) return 0.35 + ((y - RIVER_TOP) / (60 - RIVER_TOP)) * 0.65; // a thread at its source
	const t = clamp((y - 60) / 126, 0, 1);
	return 1 + Math.pow(t, 1.35) * 30;
}
// The splash pool's outflow: a broad channel fanning out of the basin into the main river, its first
// stretch still white with churned foam, then foam trails drifting on turquoise water.
const OUTFLOW = [[FALL.x + FALL.w / 2, FALL.y + FALL.h + 3], [146, 139], [160, 143.5], [174, 147.5], [190, 152]];
const outflowHalf = (t) => 6 + t * 5;
function outflow(img) {
	const path = spline(OUTFLOW, 30);
	path.forEach(([cx, cy], i) => {
		const t = i / (path.length - 1);
		const hv = outflowHalf(t);
		for (let y = Math.floor(cy - hv - 1); y <= cy + hv + 2; y++) {
			const d = (y + 0.5 - cy) / hv;
			const x = Math.round(cx);
			if (d < -1) { if (!isWater(img, x, y)) img.set(x, y, pick(C.dirt, 0.72, x, y)); }
			else if (d > 1) { if (!isWater(img, x, y)) img.set(x, y, pick(C.dirt, d > 1.2 ? 0.12 : 0.38, x, y)); }
			else {
				const trail = hash2(Math.floor(x / 3), y, 85) > 0.86 - (1 - t) * 0.25;
				let c = pick(C.water, 0.5 + Math.abs(d) * 0.28 + (hash2(x, y, 84) > 0.9 ? 0.35 : 0), x, y);
				if (t < 0.09) c = C.foam[hash2(x, y, 86) > 0.4 ? 3 : 2];
				else if (trail && Math.abs(d) < 0.8) c = C.foam[t < 0.5 ? 2 : 1];
				img.set(x, y, c);
			}
		}
	});
}
function river(img) {
	for (let y = RIVER_TOP; y < H; y++) {
		const cx = riverAt(y);
		if (cx === null) continue;
		const half = riverHalf(y);
		const t = Math.max(0, (y - 60) / 126);
		const bank = y < 60 ? 0 : 1 + Math.round(t * 3.5); // the far thread has no visible banks
		// Wider sideways where the river runs across (keeps the band continuous on curves).
		const dxdy = Math.abs((riverAt(Math.min(H - 1, y + 1)) ?? cx) - (riverAt(Math.max(RIVER_TOP, y - 1)) ?? cx)) / 2;
		const extra = dxdy * 1.4;
		const hw = half + extra;
		for (let x = Math.floor(cx - hw - bank); x <= Math.ceil(cx + hw + bank); x++) {
			const d = x + 0.5 - cx;
			const ad = Math.abs(d);
			if (ad > hw) {
				if (y < 60) continue; // no banks on the far thread
				// Sculpted dirt banks: the right/near bank shows its face (darker), the left one is sunlit.
				const k = (ad - hw) / bank;
				const v = d < 0 ? 0.75 - k * 0.45 : 0.45 - k * 0.3;
				if (!isWater(img, x, y)) img.set(x, y, pick(C.dirt, v + (hash2(x, y, 81) - 0.5) * 0.15, x, y));
				continue;
			}
			const u = ad / Math.max(hw, 0.5);
			let v = 0.42 + u * 0.32 - (1 - t) * 0.05 + (y < 60 ? 0.18 : 0); // deep current in the middle, sunlit shallows at the edges
			const glint = noise(x * 0.5, y * 2.2, 4, 0, 82);
			if (glint > 0.7 && (x + y) % 2 === 0) v += 0.3;
			if (glint < 0.25) v -= 0.12;
			if (u > 0.86) v += 0.2;
			let c = pick(C.water, v, x, y);
			// Horizontal sparkle dashes.
			if (hash2(Math.floor(x / 3), y, 83) > 0.93 && u < 0.8) c = C.water[7];
			img.set(x, y, mix(c, SKY_HAZE, clamp(0.35 - t * 0.9, 0, 0.35)));
		}
	}
}

// Left plateau (the waterfall's upper meadow and stream) and its stepped rocky cliff. The stream widens as
// it nears the cliff and spreads into a shallow brink pool right above the lip, which pours over it.
const BRINK = { x: FALL.x + FALL.w / 2, y: FALL.y - 1.5, rx: 11.5, ry: 2.8 };
const STREAM = spline([[-6, 97], [24, 100], [52, 98], [80, 100], [100, 99.5], [114, 99], [BRINK.x - 4, BRINK.y]], 60);
const STREAM_END = BRINK.x - 4;
// Centre row of the feeder stream at column x (its control points run left to right).
function streamY(x) {
	for (let i = 1; i < STREAM.length; i++)
		if (STREAM[i][0] >= x) {
			const [ax, ay] = STREAM[i - 1];
			const [bx, by] = STREAM[i];
			return ay + ((by - ay) * (x - ax)) / Math.max(1e-6, bx - ax);
		}
	return STREAM[STREAM.length - 1][1];
}
// Half-width (art rows): ~50% wider than the old ribbon, broadening downstream to match the falls and the
// main river, then easing into the brink pool where it turns toward the viewer over the lip.
function streamHalf(x) {
	const s = clamp(x / 95, 0, 1);
	let hv = 2.4 + 1.9 * s * s * (3 - 2 * s);
	if (x > 108) hv -= clamp((x - 108) / (STREAM_END - 108), 0, 1) * 1.3;
	return hv;
}
// The feeder stream between columns xa..xb: a crisp 1 px sunlit tan rim on the far bank, turquoise water
// (deeper mid-current, bright shallows along the far edge, horizontal flow glints), a 1 px warm umber rim
// on the near bank with a soft shadow under it.
function paintStream(img, xa, xb) {
	for (let x = xa; x <= xb; x++) {
		const sy = streamY(x + 0.5);
		const hv = streamHalf(x);
		const top = sy - hv;
		const bot = sy + hv;
		for (let y = Math.floor(top) - 2; y <= Math.ceil(bot) + 2; y++) {
			const yc = y + 0.5;
			if (yc < top - 1 || yc > bot + 2) continue;
			if (yc < top) img.set(x, y, pick(C.dirt, 0.84 + (hash2(x, y, 90) - 0.5) * 0.12, x, y));
			else if (yc > bot + 1) darken(img, x, y, 0.28);
			else if (yc > bot) img.set(x, y, pick(C.dirt, 0.3 + (hash2(x, y, 91) - 0.5) * 0.1, x, y));
			else {
				const u = Math.abs(yc - sy) / hv;
				let c = pick(C.water, 0.46 + u * 0.3 + (yc < sy ? 0.05 : 0), x, y);
				if (u < 0.75 && hash2(Math.floor((x + y * 2) / 4), y, 92) > 0.8) c = C.water[7]; // flow glints
				else if (u > 0.8 && yc < sy) c = C.water[6]; // sunlit shallows under the far bank
				img.set(x, y, c);
			}
		}
	}
}
const LEFT_PLATEAU = profile([[-10, 86], [30, 84], [70, 86], [100, 90], [124, 98], [146, 104], [170, 112]]);
function leftPlateau(img) {
	const poly = [];
	for (let x = -2; x <= 172; x += 2) poly.push([x, LEFT_PLATEAU(x)]);
	poly.push([178, 128], [206, 150], [206, H], [-2, H]);
	fillPoly(img, poly, (x, y) => pick(C.grass, meadow(x, y, 91, 0.12) - (y - LEFT_PLATEAU(x)) * 0.004 + (x < 60 ? 0.05 : 0), x, y));
	for (let x = 0; x <= 170; x++) {
		const t0 = Math.round(LEFT_PLATEAU(x));
		img.set(x, t0, C.grass[7]);
	}
	// Upper stream: meanders in from the left across the plateau (its last stretch is drawn by brink()).
	paintStream(img, -2, 85);
}
// The waterfall cliff: a chiseled rock wall with tiers of angular, faceted columns and blocks either side of
// the falls (vertical cracks, tan-gray sunlit planes, slate crevices, moss draped over their tops), a
// mossy grass overhang along the plateau's edge, and the splash basin at the foot.
function cliff(img) {
	const r = rng(93);
	crag(img, [[88, 108], [100, 106], [114, 104], [121, 101], [140, 102], [160, 107], [176, 115], [183, 128], [178, 140], [150, 143], [112, 142], [96, 134], [88, 120]], 931, { facets: 26, base: -0.04 });
	// [centre x, bottom, width, height], back tier (top) to front: never over the sheet (FALL.x .. +w).
	const blocks = [
		[99, 117, 14, 10], [112, 118, 9, 12], [149, 113, 11, 11], [161, 117, 12, 12], [173, 121, 10, 11],
		[94, 126, 11, 12], [108, 129, 12, 14], [153, 127, 12, 12], [167, 131, 14, 13], [179, 133, 7, 10],
		[101, 141, 16, 11], [114, 141, 9, 8], [157, 141, 12, 9], [171, 143, 12, 10],
	];
	blocks.forEach(([cx, b, w, h], i) => crag(img, blockPts(cx, b, w, h, 940 + i), 940 + i, { moss: i < 5 ? 0.5 : 0.3 }));
	// Mossy overhang along the cliff lip (open where the stream pours over).
	for (let x = 90; x <= 178; x++) {
		if (x <= FALL.x + FALL.w + 2) continue; // left of the falls the feeder stream runs along the edge
		const t0 = Math.round(LEFT_PLATEAU(Math.min(x, 170)));
		const hang = 1 + Math.round(noise(x, 0, 3, 0, 95) * 3);
		for (let j = 1; j <= hang; j++) img.set(x, t0 + j, pick(C.moss, 0.75 - j * 0.18, x, t0 + j));
		img.set(x, t0 + hang + 1, C.ink);
		if (hash2(x, 7, 96) > 0.8) for (let j = 2; j < 2 + r() * 5; j++) img.set(x, t0 + hang + j, C.moss[2]);
	}
	// The waterfall itself (frame 0; the animated strip is laid over exactly this rect at runtime).
	// Dark wet rock behind the sheet with glistening seams, then the sheet, then the splash basin and mist.
	for (let y = FALL.y; y < FALL.y + FALL.h; y++)
		for (let x = FALL.x; x < FALL.x + FALL.w; x++) img.set(x, y, pick(C.crag, 0.06 + hash2(x, y, 98) * 0.14 + (hash2(x >> 1, y >> 2, 99) > 0.85 ? 0.35 : 0), x, y));
	for (let y = FALL.y + 1; y < FALL.y + FALL.h; y++)
		for (const side of [-1, 1]) {
			const w = 1 + Math.round(noise(y, side, 3, 0, 99) * 2);
			for (let i = 1; i <= w; i++) img.set(side < 0 ? FALL.x - i : FALL.x + FALL.w - 1 + i, y, i === 1 && hash2(y, side, 97) > 0.6 ? C.foam[1] : pick(C.crag, 0.1 + i * 0.12, side, y));
		}
	img.blit(fallFrame(0), FALL.x, FALL.y);
	const px = FALL.x + FALL.w / 2;
	const py = FALL.y + FALL.h;
	const RX = 22;
	const RY = 7.5;
	for (let y = Math.floor(py - 5); y <= py + 8; y++)
		for (let x = Math.floor(px - RX); x <= px + RX; x++) {
			const dx = (x + 0.5 - px) / RX;
			const dy = (y + 0.5 - py - 1.5) / RY;
			const d = dx * dx + dy * dy;
			if (d > 1) continue;
			// Bright white churn under the sheet, a broken foam ring, then turquoise with sunlit ripple rings.
			const ring = Math.abs(d - 0.6) < 0.08 && hash2(x, y, 99) > 0.3;
			if (d < 0.32) img.set(x, y, C.foam[hash2(x, y, 97) > 0.35 ? 3 : 2]);
			else if (d < 0.45 || ring) img.set(x, y, C.foam[hash2(x, y, 96) > 0.45 ? 2 : 1]);
			else img.set(x, y, pick(C.water, 0.58 - (x - px) / 50 + (Math.abs(d - 0.85) < 0.05 ? 0.35 : 0), x, y));
		}
	// Mist puffs around the splash.
	for (let i = 0; i < 14; i++) {
		const mx = px - 19 + i * 3;
		const my = py - 2 - (i % 3) - (Math.abs(i - 6.5) < 4 ? 2 : 0);
		img.ellipse(mx, my, 2.6, 1.7, C.foam[3], 110);
	}
}
// The stream's last stretch: it widens into a shallow brink pool right above the lip, rippling white where
// it tips over, so the upper stream runs continuously into the falls. Flanked by two chiseled lip rocks.
function brink(img) {
	paintStream(img, 86, Math.round(STREAM_END) + 2);
	// The cliff lip under the stream's near bank: a mossy hem with drips, inked, over the rock.
	for (let x = 86; x < FALL.x; x++) {
		const b = Math.round(streamY(x + 0.5) + streamHalf(x)) + 2;
		const hang = 1 + Math.round(noise(x, 1, 3, 0, 95) * 2);
		for (let j = 0; j < hang; j++) img.set(x, b + j, pick(C.moss, 0.7 - j * 0.2, x, b + j));
		img.set(x, b + hang, C.ink);
		if (hash2(x, 8, 96) > 0.78) img.set(x, b + hang + 1, C.moss[2]);
	}
	const { x: bx, y: by, rx, ry } = BRINK;
	for (let y = Math.floor(by - ry - 1); y <= FALL.y + 1; y++)
		for (let x = Math.floor(bx - rx - 1); x <= bx + rx + 1; x++) {
			const dx = (x + 0.5 - bx) / rx;
			const dy = (y + 0.5 - by) / ry;
			if (dx * dx + (dy < 0 ? dy * dy : 0) > 1) continue;
			if (dy < 0 && dx * dx + dy * dy > 0.82) { img.set(x, y, pick(C.dirt, 0.68, x, y)); continue; } // sunlit far bank
			const near = y >= FALL.y - 1; // the brink row tipping over the lip
			const c = near ? C.foam[hash2(x, y, 88) > 0.35 ? 3 : 2] : pick(C.water, 0.62 + Math.abs(dx) * 0.2 + (hash2(x, y, 89) > 0.8 ? 0.3 : 0), x, y);
			img.set(x, y, c);
		}
	// Rapids: white flecks where the current speeds toward the lip.
	for (let x = Math.floor(bx - rx + 2); x < bx + rx - 2; x += 2) if (hash2(x, 3, 87) > 0.45) img.set(x, Math.round(by) - (x % 4 === 0 ? 1 : 0), C.foam[2]);
	crag(img, blockPts(FALL.x - 2, FALL.y + 8, 5, 5, 951), 951, { moss: 0.6, facets: 4 });
	crag(img, blockPts(FALL.x + FALL.w + 4, FALL.y + 5, 8, 7, 952), 952, { moss: 0.6, facets: 4 });
}
// Shoreline boulders round the splash basin (drawn over the pool edge and the outflow's banks), with wet
// foam lines at their feet, and small river-edge stones.
function poolRim(img) {
	const wet = (x0, x1, y) => { for (let x = x0; x <= x1; x++) if (isWater(img, x, y + 1)) img.set(x, y + 1, C.foam[x % 3 ? 2 : 3]); };
	for (const [cx, b, w, h, seed] of [[108, 138, 9, 7, 961], [115, 141, 6, 4, 962], [154, 135, 9, 6, 963], [149, 132, 5, 4, 964], [124, 143, 5, 3, 965]]) {
		crag(img, blockPts(cx, b, w, h, seed), seed, { moss: 0.3, facets: 4 });
		wet(Math.round(cx - w / 2), Math.round(cx + w / 2), b);
	}
	const r = rng(966);
	for (let i = 0; i < 14; i++) {
		const x = Math.round(104 + r() * 80);
		const y = Math.round(140 + r() * 12);
		const p = img.get(x, y);
		if (!p || isWater(img, x, y)) continue;
		// Pebbles on the banks just beside the water.
		if (!isWater(img, x, y + 2) && !isWater(img, x, y - 2) && !isWater(img, x + 2, y) && !isWater(img, x - 2, y)) continue;
		img.set(x, y, C.crag[6]);
		img.set(x + 1, y, C.crag[4]);
		img.set(x, y + 1, C.crag[2]);
	}
}

// Right plateau: a raised meadow on the river's right with a sculpted brown dirt cliff face.
const RIGHT_PLATEAU = profile([[214, 116], [236, 108], [262, 104], [300, 102], [340, 100], [410, 96]]);
const RIGHT_LIP = profile([[226, 122], [248, 118], [276, 117], [304, 120], [324, 124], [340, 132]]); // the dirt cliff's grass edge
function rightPlateau(img) {
	const poly = [];
	for (let x = 212; x <= 404; x += 2) poly.push([x, RIGHT_PLATEAU(x)]);
	poly.push([404, H], [190, H], [190, 150], [208, 124]);
	fillPoly(img, poly, (x, y) => pick(C.grass, meadow(x, y, 101, 0.16) - (y - RIGHT_PLATEAU(x)) * 0.006, x, y));
	for (let x = 214; x <= 402; x++) img.set(x, Math.round(RIGHT_PLATEAU(x)), C.grass[7]);
	// Dirt cliff on its front edge (stepping down toward the river).
	const lip = RIGHT_LIP;
	for (let x = 226; x <= 340; x++) {
		const t0 = Math.round(lip(x));
		const hgt = Math.round(9 + noise(x, 0, 8, 0, 102) * 7 - Math.max(0, (x - 320) * 0.4) - Math.max(0, (238 - x) * 0.5));
		for (let j = 0; j < hgt; j++) {
			const strata = noise(x * 0.4, (t0 + j) * 1.3, 3, 0, 103);
			let v = 0.7 - j / hgt * 0.45 - (x - 226) / 114 * 0.12 + (strata - 0.5) * 0.35;
			if (hash2(x, t0 + j, 104) > 0.94) v -= 0.3; // pebbles
			img.set(x, t0 + j, pick(C.dirt, v, x, t0 + j));
		}
		// Grass lip with a drooping hem, ink line under it.
		img.set(x, t0 - 1, C.grass[6]);
		img.set(x, t0, C.grass[4]);
		if (hash2(x, 3, 105) > 0.6) img.set(x, t0 + 1, C.grass[3]);
		img.set(x, t0 + hgt, C.dirt[0]);
	}
	// Grass apron below the dirt cliff, down to the river's bank.
	const apron = [];
	for (let x = 222; x <= 404; x += 2) apron.push([x, lip(Math.min(340, Math.max(226, x))) + 13 + (x > 340 ? -6 : 0)]);
	apron.push([404, H], [222, H]);
	fillPoly(img, apron, (x, y) => (img.get(x, y) && img.get(x, y)[0] > img.get(x, y)[1] ? null : pick(C.grass, meadow(x, y, 101, 0.16) - (y - RIGHT_PLATEAU(x)) * 0.006, x, y)));
}

// Both banks of the feeder stream, hand-placed like the reference: rounded olive-gold and emerald oaks and
// crisp pines on the upper bank (standing between the plateau crest and the water), low multi-tone
// shrubs, mossy stones, ferns and wildflower drifts on the lower slope, small stones sitting on both rims,
// and a framing oak and pine at the far left. Nothing tall stands in front of the water or the falls.
function feederBanks(img) {
	const far = (x) => streamY(x + 0.5) - streamHalf(x); // the water's far (upper) edge
	const near = (x) => streamY(x + 0.5) + streamHalf(x); // its near (lower) edge
	const up = (x, gap) => Math.round(far(x) - gap);
	const low = (x, gap) => Math.round(near(x) + gap);
	// Upper bank: trees, bushes at their feet, ferns and flowers between them.
	trees(img, [[5, up(5, 3), 6, 161, C.olive], [21, up(21, 3), 7.5, 162], [38, up(38, 3), 6, 163, C.olive], [93, up(93, 2.5), 4.4, 165, C.olive]]);
	for (const [x, h] of [[52, 17], [59, 22], [66, 18], [74, 15], [82, 12]]) pine(img, x, up(x, 2.5), h, 1600 + x);
	shrub(img, 30, up(30, 1.5), 2.6, 8101, {});
	shrub(img, 46, up(46, 1.5), 2.4, 8102, { berries: true });
	shrub(img, 104, up(104, 1.5), 3, 8103, { p: C.olive });
	for (const x of [13, 87]) fern(img, x, up(x, 1.5), 3, 8110 + x);
	for (const [x, seed] of [[11, 8121], [28, 8122], [44, 8123], [70, 8124], [99, 8125], [110, 8126]]) flowerPatch(img, x, up(x, 2), 2, seed, { spread: 3, kind: seed % PETALS.length });
	// Small stones sitting on both rims (never mid-stream).
	const pebble = (x, y, big) => {
		img.set(x, y, C.crag[7]);
		img.set(x + 1, y, C.crag[5]);
		if (big) img.set(x + 2, y, C.crag[4]), img.set(x + 1, y - 1, C.crag[6]);
		img.set(x, y + 1, C.crag[2]);
		img.set(x + 1, y + 1, C.crag[1]);
	};
	for (const [x, big] of [[9, 1], [26, 0], [45, 1], [62, 0], [79, 1], [96, 0], [108, 1]]) pebble(x, Math.round(near(x)) - 1, big);
	for (const [x, big] of [[17, 0], [56, 1], [89, 0]]) pebble(x, Math.round(far(x)), big);
	// Lower slope, left of the cliff: low shrubs, stones, ferns, flowers along the bank and in drifts.
	for (const [x, gap, r, o] of [[8, 9, 4.4, { berries: true }], [34, 8, 4, {}], [58, 10, 4.2, { blossom: "#FFFFFF" }], [80, 8, 3.6, { p: C.olive }]]) shrub(img, x, low(x, gap), r, 8130 + x, o);
	for (const [x, gap, w] of [[20, 5, 3], [47, 5, 4], [70, 6, 3]]) fieldStone(img, x, low(x, gap), w, 8140 + x);
	for (const [x, gap] of [[27, 4], [66, 4], [86, 5]]) fern(img, x, low(x, gap), 3, 8150 + x);
	for (let x = 3; x <= 82; x += 6) flowerPatch(img, x, low(x, 3), 1, 8160 + x, { spread: 2 });
	for (const [x, gap, seed] of [[14, 12, 8171], [40, 13, 8172], [66, 12, 8173], [84, 14, 8174], [26, 20, 8175], [56, 21, 8176]]) meadowDrift(img, x, low(x, gap), seed, { n: 3, spread: 12, cluster: 4, groups: 3 });
	sunPatch(img, 44, low(44, 10), 22, 4, 0.5);
	// Framing oak and pine at the far left of the lower slope (their crowns stay below the water).
	tree(img, 2, low(2, 26), 8, 166, C.olive);
	pine(img, 17, low(17, 27), 18, 1690);
	shrub(img, 26, low(26, 27), 3, 8180, { berries: true });
}

// ---------- foreground ----------
// Leafcrown's treetops rising in front of the valley, painted with the canopy sprite's own recipe (atlas1,
// Art.canopy): the same scalloped 8-lobe blobs, radii, palettes, bases and draw order (deep jade row first,
// then the emerald row, then the sunlit lime crowns on top), so climbing out of the canopy into the valley
// shows one continuous forest. Crowns that would cover the river, the splash pool or its outflow step
// down below the water (or are left out); the front rows close over the river's foot, and Leafcrown's hem
// (valeFringe, same parallax) continues them over the bottom rows.
const CROWN_ROWS = [
	{ y: 182, n: 20, rmin: 12, rmax: 20, p: CANOPY.jade, range: 0.8, base: 0, corridor: -8 },
	{ y: 166, n: 22, rmin: 13, rmax: 22, p: CANOPY.leaf, range: 0.85, base: 0, corridor: -2 },
	{ y: 150, n: 18, rmin: 12, rmax: 20, p: CANOPY.leaf, range: 1, base: 0.08, corridor: 2, top: true },
];
const TREELINE = H - 134; // art rows from the plane's bottom edge up to the crowns' tops
function canopyBand(img) {
	const r = rng(2000);
	const wet = (x, y) => isWater(img, Math.round(x), Math.round(y));
	for (const row of CROWN_ROWS)
		for (let i = 0; i < row.n; i++) {
			const x = ((i + 0.15 + r() * 0.7) / row.n) * (W + 24) - 12;
			let y = row.y + (r() - 0.5) * 6;
			let rad = row.rmin + r() * (row.rmax - row.rmin);
			const seed = Math.floor(r() * 9999);
			const rc = riverAt(Math.min(H - 1, Math.round(y)));
			if (rc !== null && Math.abs(x - rc) < riverHalf(y) + row.corridor + rad * 0.5) continue;
			// Step down (and shrink) until the crown's upper rim no longer covers open water.
			let tries = 0;
			const covers = () => [-0.7, -0.35, 0, 0.35, 0.7].some((a) => wet(x + Math.sin(a) * rad * 0.9, y - Math.cos(a) * rad * 0.9));
			while (covers() && tries < 4) (y += 5), (rad = Math.max(row.rmin * 0.8, rad - 1.5)), tries++;
			if (covers()) continue;
			blob(img, x, y, rad, row.p, { seed, lobes: 8, bump: 0.2, range: row.range, base: row.base });
		}
	// Occasional blossoms in the sunlit crowns, as in the canopy.
	for (let i = 0; i < 16; i++) {
		const x = Math.floor(r() * W);
		const y = 136 + Math.floor(r() * 18);
		const c = img.get(x, y);
		if (c && c[1] > 150 && c[2] < 140 && img.alpha(x, y - 2)) img.set(x, y, hex(i % 2 ? "#FFE9A0" : "#FFB8D0"));
	}
}
// A low far knoll in front of the river's source: the stream flows out from behind it.
function sourceKnoll(img) {
	const [cx, cy] = [SOURCE[0] + 5, SOURCE[1] + 1.5];
	const rx = 12;
	const ry = 4;
	for (let y = Math.floor(cy - ry); y <= cy; y++)
		for (let x = Math.floor(cx - rx); x <= cx + rx; x++) {
			const dx = (x + 0.5 - cx) / rx;
			const dy = (y + 0.5 - cy) / ry;
			if (dx * dx + dy * dy > 1) continue;
			const crest = dx * dx + Math.pow((y - 0.5 - cy) / ry, 2) > 1;
			const v = crest ? 1 : 0.74 - dx * 0.18 + (y - (cy - ry)) * 0.02 + (hash2(x, y, 57) - 0.5) * 0.15;
			img.set(x, y, mix(pick(C.hillFar, v, x, y), SKY_HAZE, 0.2));
		}
	// Its shadow falls on the water just below, where the stream slips out.
	for (let x = Math.floor(cx - rx * 0.6); x <= cx + rx * 0.6; x++) darken(img, x, Math.round(cy) + 1, 0.22);
}
// Small far pines: a crisp layered triangle (lit left flank), for the ridges and hill crests.
function farPine(img, x, y, h, seed) {
	pine(img, x, y, h, seed, { shadow: h > 10 });
}
function trees(img, list, p = C.leaf) {
	for (const [x, y, s, seed, pal] of list) tree(img, x, y, s, seed, pal ?? p, s < 4 ? { inkCol: hex("#20402C") } : {});
}

// Lush meadow life across the open grass: sunlit patches, multi-coloured wildflower drifts (poppies,
// buttercups, lavender, bluebells, daisies), emerald and berry shrubs, fern tufts and mossy field stones,
// grouped along the slopes, the riverbanks, the fences and the tree bases. Everything only lands on grass.
function meadowLife(img) {
	const r = rng(7000);
	// Sunlit grass patches on the open slopes.
	for (const [x, y, rx, ry] of [[270, 124, 22, 5], [350, 122, 24, 5], [380, 92, 14, 3], [24, 72, 16, 3], [214, 112, 10, 3]]) sunPatch(img, x, y, rx, ry, 0.55);
	// Wildflower drifts: left plateau meadow, right plateau, ridge slopes.
	const drifts = [
		[256, 118], [276, 128], [298, 116], [312, 130], [338, 112], [360, 128], [386, 118], [396, 132], [290, 140], [338, 140], [372, 142],
		[14, 66], [30, 74], [64, 80], [372, 86], [392, 90], [222, 92], [236, 100],
	];
	drifts.forEach(([x, y], i) => meadowDrift(img, x, y, 7100 + i, { n: 3, spread: 12, cluster: 4, groups: 3 }));
	// Riverbanks: flowers, ferns and stones a few px off both banks.
	for (let y = 86; y < 146; y += 4) {
		const cx = riverAt(y);
		if (cx === null) continue;
		const off = riverHalf(y) + 4 + r() * 4;
		for (const side of [-1, 1]) {
			const x = Math.round(cx + side * (off + (side > 0 ? 3 : 0)));
			const k = r();
			if (k < 0.45) flowerPatch(img, x, y, 2, 7300 + y * 2 + side, { kind: Math.floor(r() * PETALS.length), spread: 3, pure: 0.9 });
			else if (k < 0.62 && onGrass(img, x, y)) fern(img, x, y, 3, 7400 + y);
			else if (k < 0.72 && onGrass(img, x, y)) fieldStone(img, x, y, 2, 7500 + y);
		}
	}
	// Fence lines: flowers and tufts along their feet.
	for (let x = 106; x <= 150; x += 6) flowerPatch(img, x, LEFT_RIDGE(x) + 3, 1, 7600 + x, { spread: 2 });
	for (let x = 258; x <= 292; x += 5) flowerPatch(img, x, RIGHT_PLATEAU(x) + 8, 1, 7650 + x, { spread: 2 });
	for (let x = 346; x <= 374; x += 5) flowerPatch(img, x, RIGHT_PLATEAU(x) + 7, 1, 7700 + x, { spread: 2 });
	// Shrubs (emerald, olive, berry, blossom), ferns and mossy stones by the trees and on the slopes.
	for (const [x, y, rad, o] of [
		[262, 112, 3, { berries: true }], [330, 106, 2.6, { blossom: "#FFD0E0" }], [342, 132, 3, {}], [398, 112, 2.6, { p: C.olive, berries: true }],
		[30, 80, 2.4, { berries: true }], [72, 82, 2.2, { p: C.olive }], [388, 96, 2.4, { blossom: "#FFFFFF" }],
	]) shrub(img, x, y, rad, 7800 + x, o);
	for (const [x, y, s] of [[244, 112, 3], [370, 106, 4], [392, 104, 3], [324, 138, 4]]) if (onGrass(img, x, y)) fern(img, x, y, s, 7900 + x);
	for (const [x, y, w] of [[280, 118, 3], [318, 124, 2], [366, 116, 3], [52, 78, 2]]) if (onGrass(img, x, y)) fieldStone(img, x, y, w, 7950 + x);
}

// ---------- the valley ----------
// A hazy cumulus bank stands behind the snow peaks (rows 0 - TOP + ~40), so the plane is opaque from well
// above the sky layers' flat bottoms all the way to the cloud deck: no straight horizontal cut ever shows.
const TOP = 26;
function valley() {
	const land = paintLand();
	const img = new Img(W, H + TOP);
	const bank = ValeSky.cumulusBand(W, 64);
	img.blit(bank, -200, 0);
	img.blit(bank, 200, 0);
	// Carry the bank's solid underside down behind the peaks (only ever seen through their deepest gaps).
	for (let x = 0; x < W; x++) {
		const under = bank.get(x + 200, 62);
		for (let y = 34; y < TOP + 60; y++) if (y >= 63 || img.alpha(x, y) < 255) img.set(x, y, under);
	}
	img.blit(land.img, 0, TOP);
	return {
		img,
		hubs: land.hubs.map((h) => ({ x: h.x, y: h.y + TOP })),
		fall: { x: FALL.x, y: FALL.y + TOP },
	};
}
function paintLand() {
	const img = new Img(W, H);
	mountains(img);
	farHills(img);
	midlands(img);
	upperDecor(img);
	// Back ridges with the windmills.
	ridgeHill(img, LEFT_RIDGE, -4, 210, 130, 121, 1);
	ridgeHill(img, RIGHT_RIDGE, 188, 404, 130, 122, 1);
	// The two wheat fields, each following its ridge's contour (no far-left or across-the-river fields).
	// Both run long across their hills (left ~94 px, right ~126 px), four bands deep.
	terraces(img, 100, 190, (x, k) => LEFT_RIDGE(x) + 5 + k * 7, 4, 7, 2, 11, [3, 1]);
	terraces(img, 226, 348, (x, k) => RIGHT_RIDGE(x) + 4 + k * 7, 4, 7, -2, 17, [-1, -2]);
	// Far pines on the hill crests left of the river's source, and hedgerow clusters along both ridges.
	for (const [x, h] of [[282, 6], [287, 7], [293, 6], [302, 7], [307, 6]]) farPine(img, x, FAR_TOP(x) + 4, h, 1400 + x);
	trees(img, [
		[8, LEFT_RIDGE(8) + 2, 2.8, 1308, C.olive], [16, LEFT_RIDGE(16) + 3, 2.6, 1316], [58, LEFT_RIDGE(58) + 2, 2.6, 1358],
		[192, LEFT_RIDGE(192) + 1, 2.6, 1392],
		[218, RIGHT_RIDGE(218) + 1, 2.6, 1326, C.olive], [356, RIGHT_RIDGE(356) + 1, 2.8, 1344, C.olive],
		[352, RIGHT_RIDGE(352) + 3, 2.4, 1352], [392, RIGHT_RIDGE(392) + 2, 2.6, 1392, C.olive],
	]);
	for (const [x, h] of [[34, 10], [40, 12], [46, 9], [362, 11], [368, 13], [375, 10], [228 + 6, 9]]) {
		const crest = x < 200 ? LEFT_RIDGE(x) : RIGHT_RIDGE(x);
		farPine(img, x, crest + 3, h, 1500 + x);
	}
	// The left windmill on its ridge, a fence down its slope to the field, and trees flanking it.
	const hubs = [];
	hubs.push(windmill(img, 84, 70, 1, 141, 1));
	fence(img, (x) => LEFT_RIDGE(x) + 4, 104, 152, 1); // along the left field's upper edge
	trees(img, [[50, 72, 5.5, 151, C.olive], [62, 74, 4.2, 155], [196, LEFT_RIDGE(196) + 4, 4.6, 152]]);
	// Near plateaus and the waterfall cliff.
	rightPlateau(img);
	leftPlateau(img);
	cliff(img);
	brink(img);
	outflow(img);
	river(img);
	poolRim(img);
	sourceKnoll(img);
	// The right windmill stands on the green edge of the right plateau's dirt cliff.
	hubs.push(windmill(img, 318, Math.round(RIGHT_LIP(318)) - 2, 1.12, 142, -1));
	fence(img, (x) => RIGHT_PLATEAU(x) + 6, 256, 294, 3);
	fence(img, (x) => RIGHT_PLATEAU(x) + 5, 344, 376, 4);
	// Left plateau: a tree grove with a stand of pines toward the cliff top.
	feederBanks(img);
	// Right plateau: trees at the cliff's left end, a grove and pines past the windmill.
	trees(img, [[238, 113, 5, 166], [248, 110, 6, 167, C.olive]]);
	trees(img, [[364, 104, 6.5, 168, C.olive], [380, 102, 7, 169]]);
	for (const [x, y, h] of [[350, 106, 15], [392, 103, 19], [398, 105, 14]]) pine(img, x, y, h, 1700 + x);
	bush(img, 300, 112, 3.5, 171, C.olive);
	// Wildflower meadows (multi-pixel heads) and grass tufts.
	for (const [x, y, n, seed] of [[244, 126, 5, 195], [282, 112, 6, 196], [352, 116, 6, 197], [384, 112, 5, 198], [372, 128, 5, 199], [264, 132, 5, 200]])
		flowerPatch(img, x, y, n, seed);
	for (const [x, y, n, seed] of [[20, 70, 5, 211], [66, 78, 4, 212], [110, 82, 4, 213], [228, 80, 4, 214], [340, 88, 5, 215], [388, 84, 4, 216]])
		flowerPatch(img, x, y, n, seed, { big: false, spread: 6 });
	tufts(img, 0, 108, 84, 130, 18, 194);
	tufts(img, 230, 104, 400, 140, 26, 195);
	meadowLife(img);
	// Foreground: Leafcrown-style treetops.
	canopyBand(img);
	return { img, hubs };
}

// Soft golden sunbeams from the upper left, slanting down to the right (dithered alpha).
// Soft diagonal golden sunbeams slanting down-right from the upper-left sun (dithered alpha, no hard
// edges). Set 0 and set 1 interleave, so the two layers can shimmer out of step.
function valleyBeams(w, h, set = 0) {
	const img = new Img(w, h);
	const gold = hex("#FFE3A0");
	const all = [[-30, 30, 0.3], [40, 18, 0.24], [96, 34, 0.28], [150, 14, 0.2], [196, 26, 0.24], [262, 16, 0.18]];
	const beams = all.filter((_, i) => i % 2 === set);
	const B = [
		[0, 8, 2, 10],
		[12, 4, 14, 6],
		[3, 11, 1, 9],
		[15, 7, 13, 5],
	];
	for (let y = 0; y < h; y++)
		for (let x = 0; x < w; x++) {
			let a = 0;
			for (const [x0, bw, peak] of beams) {
				const d = Math.abs(x + 0.5 - (x0 + y * 0.55)) / (bw / 2);
				if (d < 1) a = Math.max(a, peak * (1 - d * d));
			}
			const fade = clamp((y - 8) / 30, 0, 1) * Math.pow(clamp((h - y) / (h * 0.55), 0, 1), 0.9);
			const t = (B[y % 4][x % 4] + 0.5) / 16;
			const q = Math.floor(clamp(a * fade, 0, 1) * 10 + t) / 10;
			if (q > 0) img.set(x, y, gold, Math.round(q * 255));
		}
	return img;
}

// Water animation data for Scenery, in composed-sprite pixels (TOP already added): the river's centreline
// (far -> near) and the pool's outflow as [x, y, half-width, onWater] samples, sparkle spots that sit on
// open water (never on a bank or under a tree), and the fall's face and splash pool.
function waterMeta(img) {
	const r = rng(8801);
	const onWater = (x, y) => isWater(img, Math.round(x), Math.round(y)) && isWater(img, Math.round(x) - 1, Math.round(y)) && isWater(img, Math.round(x) + 1, Math.round(y));
	const river = [];
	for (let y = RIVER_TOP + 3; y <= 190; y += 3) {
		const cx = riverAt(y);
		if (cx === null) continue;
		river.push([Math.round(cx * 10) / 10, y + TOP, Math.round(riverHalf(y) * 10) / 10, onWater(cx, y + TOP) ? 1 : 0]);
	}
	const flowPath = spline(OUTFLOW, 30);
	const outflow = [];
	for (let i = 0; i < flowPath.length; i += 3) {
		const [x, y] = flowPath[i];
		const t = i / (flowPath.length - 1);
		outflow.push([Math.round(x * 10) / 10, Math.round((y + TOP) * 10) / 10, Math.round(outflowHalf(t) * 10) / 10, onWater(x, y + TOP) ? 1 : 0]);
	}
	const sparkles = [];
	for (let tries = 0; sparkles.length < 30 && tries < 4000; tries++) {
		const useOut = r() < 0.18;
		const path = useOut ? outflow : river;
		const [x, y, half] = path[Math.floor(r() * path.length)];
		const sx = Math.round(x + (r() - 0.5) * half * 1.4);
		const sy = Math.round(y + (r() - 0.5) * 3);
		if (onWater(sx, sy) && !sparkles.some(([px, py]) => Math.abs(px - sx) + Math.abs(py - sy) < 4)) sparkles.push([sx, sy]);
	}
	return {
		river,
		outflow,
		sparkles,
		fall: { x: FALL.x, y: FALL.y + TOP, w: FALL.w, h: FALL.h },
		pool: { x: FALL.x + FALL.w / 2, y: FALL.y + FALL.h + TOP + 2, w: FALL.w + 8 },
	};
}

module.exports = { W, H, TOP, TREELINE, valley, sails, falls, valleyBeams, waterMeta, SAIL_R, SAIL_FRAMES, FALL, FALL_FRAMES, C };
