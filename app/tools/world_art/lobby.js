// Painters for the 0 m Fernhollow lobby (the forest-pond glade the player hovers in before the
// climb). These sprites pack into their own atlas (atlas3) so the higher-zone atlases stay
// byte-identical. Sizes are art pixels; the runtime scales them by an integer factor.
//
// Screen guide (356 x 188 art px view, k = 4): the glade (400 x 176) is centred, so screen x =
// glade x - 22 and screen y = glade y + 37; the meadow line (GL = 70) sits at 57 % of the height.
"use strict";
const { Img, pal, hex, rng, clamp, pick, noise, hash2, blob, BAYER } = require("./raster");
const { P, POND } = require("./art");

const L = {
	bark: pal("#160D08", "#24160D", "#352113", "#4A2F1B", "#634024", "#7E552F", "#9C6E3D"),
	// Ancient framing trunks: espresso, umber and a warm bark highlight.
	frame: pal("#0D0805", "#1A100A", "#2A190F", "#3D2415", "#4E2E1A", "#5E3922", "#764A2D"),
	logBark: pal("#170E08", "#24160D", "#36210F", "#4A2E17", "#603C1E", "#7A4E28", "#946234"),
	moss: pal("#1D4017", "#2C5B21", "#407A2B", "#5A9A36", "#7FBA48", "#AAD866"),
	mossE: pal("#0F3A1C", "#175226", "#1F6B30", "#2B863B", "#41A247", "#67C05A"),
	stone: pal("#2B3133", "#3E4547", "#545C5F", "#6C7578", "#858E90", "#9EA6A8", "#BCC3C3"),
	step: pal("#3A443F", "#525E58", "#6D7A73", "#86938B", "#A2ADA5"),
	stepMoss: pal("#2E5E25", "#3E7630", "#4E8C3B", "#68A84A", "#86C25C"),
	bush: pal("#09251B", "#0E3222", "#14402A", "#1B5132", "#25633B", "#337744"),
	fern: pal("#15411D", "#205A26", "#2F7630", "#44933A", "#62B048", "#8FCE63"),
	leaf: pal("#0D3021", "#13432B", "#1A5734", "#236C3B", "#2F8443", "#459D4B", "#66B757", "#93D26C"),
	// Overhead canopy: pine-shadow undersides, emerald mids, sunlit lime tips.
	canopy: pal("#0A1F14", "#112B1D", "#1A4128", "#265C34", "#357A3B", "#4A9140", "#5CA346", "#82C25A"),
	cap: pal("#6E1510", "#A3241A", "#D93829", "#EE5A41", "#F7866A"),
	stem: pal("#BFAE92", "#DCCDB2", "#F2E4CF", "#FFF6E5"),
	wood: pal("#5A391D", "#7B5128", "#9D6C38", "#BF8B50", "#DCAE77"),
	dirt: pal("#28170C", "#382112", "#4A2D18", "#5C3A21", "#74492A", "#8C5E38", "#A8774A"),
	water: pal("#0F5F6A", "#187A85", "#1F9AA3", "#29B8BD", "#45CFCB", "#6BE3DC", "#B5F4EA"),
	pad: pal("#0F3317", "#1C5523", "#2C732D", "#46923A", "#69B545", "#9BD95E"),
	shelf: pal("#6B3612", "#94501E", "#BD6E2C", "#DB9244", "#F0B76A", "#F8D79A"),
	midBark: pal("#1C3A32", "#26493E", "#31584A", "#3F6853", "#507A5E", "#658E6C"),
	midLeaf: pal("#1A4430", "#22553A", "#2D6943", "#3A7D4C", "#4D9256", "#67A862"),
	grass: P.grass,
};
const SPOT = hex("#FFF6E5");
const MIST = hex("#A9D9C6");

// ---------- shared helpers ----------
function bez(p, t) {
	const u = 1 - t;
	const a = u * u * u;
	const b = 3 * u * u * t;
	const c = 3 * u * t * t;
	const d = t * t * t;
	return [a * p[0][0] + b * p[1][0] + c * p[2][0] + d * p[3][0], a * p[0][1] + b * p[1][1] + c * p[2][1] + d * p[3][1]];
}

// A tapering, top-lit cylinder along a cubic curve: roots, limbs and branches. Spiral grooves
// (twist) and a moss cap along the upper side are optional.
function tube(img, pts, r0, r1, p, o = {}) {
	const steps = 700;
	let len = 0;
	let prev = bez(pts, 0);
	for (let i = 1; i <= 40; i++) {
		const q = bez(pts, i / 40);
		len += Math.hypot(q[0] - prev[0], q[1] - prev[1]);
		prev = q;
	}
	const mossP = o.mossP ?? L.moss;
	for (let i = 0; i <= steps; i++) {
		const t = i / steps;
		const c = bez(pts, t);
		const n = bez(pts, Math.min(1, t + 0.002));
		const m = bez(pts, Math.max(0, t - 0.002));
		let tx = n[0] - m[0];
		let ty = n[1] - m[1];
		const tl = Math.hypot(tx, ty) || 1;
		tx /= tl;
		ty /= tl;
		let nx = -ty;
		let ny = tx;
		if (ny > 0) (nx = -nx), (ny = -ny); // normal points up
		const r = r0 + (r1 - r0) * Math.pow(t, o.taper ?? 0.85);
		for (let s = -r; s <= r; s += 0.5) {
			const x = c[0] + nx * s;
			const y = c[1] + ny * s;
			const q = s / r; // -1 = top edge, +1 = bottom edge
			let v = 0.5 + -q * 0.32 - q * q * 0.18 + (o.tone ?? 0);
			if (o.twist) {
				const ph = (t * len) / o.twist + q * 0.7;
				if (ph - Math.floor(ph) < 0.11) v -= 0.3;
			}
			if (o.grain) v += (noise(t * len, q * 3, 2, 0, o.grain) - 0.5) * 0.3;
			// Lengthwise grain ridges, so a trunk's vertical grain flows on along its roots and limbs.
			if (o.ridges) {
				const g = (q + 1) * o.ridges + (noise(t * len, 0, 9, 0, (o.grain || 1) + 40) - 0.5) * 1.4;
				const fg = g - Math.floor(g);
				if (fg < 0.26) v -= 0.42;
				else if (fg < 0.34) v -= 0.16;
				else if (fg > 0.76) v += 0.14;
			}
			if (o.moss && q < -(o.mossDepth ?? 0.5) && noise(t * len, 0, 5, 0, o.moss) > (o.mossAmt ?? 0.6)) {
				img.set(x, y, pick(mossP, v - 0.05, x, y));
				continue;
			}
			img.set(x, y, pick(p, v, x, y));
		}
	}
}

// Draws into a scratch layer, rims it with a crisp dark outline, then lays it onto dst.
const INK = hex("#0A1F14");
function outlined(dst, draw, col = INK, test) {
	const t = new Img(dst.w, dst.h);
	draw(t);
	t.outline(col, test);
	dst.blit(t, 0, 0);
}

// Hanging vine strand with alternating little leaf pairs.
function vine(img, x, y, len, seed, o = {}) {
	const r = rng(seed);
	const lp = o.leafP ?? L.leaf;
	let cx = x;
	for (let i = 0; i < len; i++) {
		cx += Math.sin((i + seed * 3) * 0.3) * (o.sway ?? 0.3);
		const yy = y + i;
		img.set(cx, yy, pick(L.moss, 0.22 + r() * 0.22, cx, yy));
		if (i % 3 === 1) {
			const side = i % 6 === 1 ? 1 : -1;
			img.set(cx + side, yy, pick(lp, 0.5 + r() * 0.35, cx + side, yy));
			if (r() < 0.45) img.set(cx + side * 2, yy - 1, pick(lp, 0.7, cx, yy));
		}
	}
	img.set(cx, y + len, pick(lp, 0.65, cx, y + len));
	img.set(cx - 1, y + len - 1, pick(lp, 0.5, cx, y + len));
	img.set(cx + 1, y + len - 1, pick(lp, 0.75, cx, y + len));
}

// A fern: fronds fanning upward from (fx, fy), outer fronds arching over, pinnae on both sides.
function fern(img, fx, fy, len, seed, p, o = {}) {
	const fr = rng(seed);
	const n = o.fronds ?? 5;
	const spread = o.spread ?? 2.3;
	for (let s = 0; s < n; s++) {
		const k = n > 1 ? s / (n - 1) - 0.5 : 0;
		const base = -Math.PI / 2 + k * spread + (fr() - 0.5) * 0.25 + (o.lean ?? 0);
		const L0 = len * (0.75 + fr() * 0.35) * (1 - Math.abs(k) * 0.35);
		const bend = k * 1.5;
		let x = fx;
		let y = fy;
		for (let i = 0; i < L0; i++) {
			const t = i / L0;
			const ang = base + bend * t * t;
			x += Math.cos(ang);
			y += Math.sin(ang);
			img.set(x, y, pick(p, 0.28 + t * 0.25 + (o.tone ?? 0), x, y));
			if (i % 2 === 0 && t > 0.08) {
				const leaf = Math.max(1, Math.round((1 - t) * (o.leaf ?? 3.5)));
				const nx = -Math.sin(ang);
				const ny = Math.cos(ang);
				for (let l = 1; l <= leaf; l++) {
					const fx2 = Math.cos(ang) * l * 0.55;
					const fy2 = Math.sin(ang) * l * 0.55;
					img.set(x + nx * l + fx2, y + ny * l + fy2, pick(p, 0.6 + t * 0.3 - l * 0.04 + (o.tone ?? 0), x, y));
					img.set(x - nx * l + fx2, y - ny * l + fy2, pick(p, 0.4 + t * 0.25 + (o.tone ?? 0), x, y));
				}
			}
		}
	}
}

function tuft(img, x, y, hgt, seed, bright = 0) {
	const r = rng(seed);
	const n = 3 + Math.floor(r() * 3);
	for (let b = 0; b < n; b++) {
		const bx = x + (b - n / 2) * 1.1;
		const lean = (r() - 0.5) * 0.5 + (b - n / 2) * 0.22;
		const bh = hgt * (0.55 + r() * 0.5);
		for (let j = 0; j < bh; j++) img.set(bx + lean * j, y - j, pick(L.grass, 0.4 + (j / bh) * 0.5 + bright, bx, y - j));
	}
}

function flower(img, x, y, color) {
	const c = hex(color);
	img.set(x, y + 1, L.fern[2]);
	img.set(x, y + 2, L.fern[2]);
	img.set(x - 1, y, c);
	img.set(x + 1, y, c);
	img.set(x, y - 1, c);
	img.set(x, y, hex("#FFB43C"));
}

function mossRock(img, x, y, rx, ry, seed, sp = L.stone) {
	img.shade(x - rx - 1, y - ry - 1, x + rx + 1, y + ry, (px, py) => {
		const dx = (px + 0.5 - x) / rx;
		const dy = (py + 0.5 - y) / ry;
		const d = dx * dx + dy * dy;
		if (d > 1 || dy > 0.55) return null;
		const v = 0.66 - dx * 0.22 - dy * 0.38 - d * 0.18 + (hash2(px, py, seed) - 0.5) * 0.16;
		if (dy < -0.2 + (noise(px, 0, 3, 0, seed) - 0.5) * 0.7) return pick(L.moss, v + 0.05, px, py);
		return pick(sp, v, px, py);
	});
}

// Red-capped, white-spotted toadstool standing at (x, y) (stem foot); s ~ 3..5.
function mushroom(img, x, y, s) {
	x = Math.round(x);
	y = Math.round(y);
	const sh = Math.max(2, Math.round(s * 0.8));
	const sw = s >= 4 ? 3 : 2;
	for (let j = 0; j < sh; j++)
		for (let i = 0; i < sw; i++) img.set(x - Math.floor(sw / 2) + i, y - j, pick(L.stem, 0.85 - i * 0.3 - (j === sh - 1 ? 0.3 : 0), x + i, y - j));
	const cw = s + 1.2;
	const ch = s * 0.85;
	const cy = y - sh + 1;
	img.shade(x - cw - 1, cy - ch - 1, x + cw + 1, cy + 1, (px, py) => {
		const dx = (px + 0.5 - x) / cw;
		const dy = (py + 0.5 - cy) / ch;
		if (dy > 0.2 || dx * dx + dy * dy > 1) return null;
		if (dy > -0.12) return L.cap[0];
		return pick(L.cap, 0.62 - dx * 0.35 + (dy + 0.4) * -0.4, px, py);
	});
	img.set(x - Math.round(cw * 0.45), cy - Math.round(ch * 0.45), SPOT);
	img.set(x + Math.round(cw * 0.3), cy - Math.round(ch * 0.7), SPOT);
	if (s >= 3) {
		img.set(x + Math.round(cw * 0.62), cy - Math.round(ch * 0.25), SPOT);
		img.set(x - Math.round(cw * 0.05), cy - Math.round(ch * 0.85), SPOT);
		img.set(x - Math.round(cw * 0.75), cy - 1, SPOT);
	}
	if (s >= 4) img.set(x - Math.round(cw * 0.45) + 1, cy - Math.round(ch * 0.45), SPOT);
}

// First opaque row at column x from yFrom downward (the surface something can stand on).
function surface(img, x, yFrom, yTo) {
	for (let y = yFrom; y <= yTo; y++) if (img.alpha(x, y) > 200) return y;
	return yTo;
}

// Crisp overlapping leaf cluster with 4 contrast tones and lit leaf sprigs on top.
function leafMass(img, cx, cy, rad, seed, o = {}) {
	const p = o.p ?? L.canopy;
	blob(img, cx, cy, rad, p, { seed, lobes: 13, bump: 0.36, range: o.range ?? 1, base: o.base ?? 0, grain: 0.3, squash: o.squash ?? 0.8, lx: o.lx ?? -0.4, ly: -0.9 });
	const r = rng(seed + 77);
	const n = Math.round(rad * (o.sprigs ?? 1.6));
	for (let i = 0; i < n; i++) {
		const a = -Math.PI * (0.08 + r() * 0.84);
		const d = rad * (0.45 + r() * 0.5);
		const x = Math.round(cx + Math.cos(a) * d);
		const y = Math.round(cy + Math.sin(a) * d * (o.squash ?? 0.8));
		const lit = (o.base ?? 0) > -0.12;
		img.set(x, y, p[lit ? 6 : 4]);
		img.set(x + 1, y - 1, p[lit ? 7 : 5]);
		img.set(x - 1, y + 1, p[lit ? 5 : 3]);
	}
	for (let i = 0; i < n * 0.6; i++) {
		const a = Math.PI * (0.15 + r() * 0.7);
		const d = rad * (0.3 + r() * 0.5);
		const x = Math.round(cx + Math.cos(a) * d);
		const y = Math.round(cy + Math.sin(a) * d * (o.squash ?? 0.8));
		if (img.alpha(x, y) > 0) {
			img.set(x, y, p[1]);
			img.set(x + 1, y, p[0]);
		}
	}
}

// ---------- pond props ----------
function lilyPad(img, x, y, rx, notch) {
	const ry = rx * 0.46;
	const mask = new Map();
	const key = (px, py) => py * 4096 + px;
	for (let py = Math.floor(y - ry - 1); py <= y + ry + 1; py++)
		for (let px = Math.floor(x - rx - 1); px <= x + rx + 1; px++) {
			const dx = (px + 0.5 - x) / rx;
			const dy = (py + 0.5 - y) / ry;
			if (dx * dx + dy * dy > 1) continue;
			const ang = Math.atan2(py + 0.5 - y, (px + 0.5 - x) * (ry / rx));
			let da = Math.abs(ang - notch);
			if (da > Math.PI) da = 2 * Math.PI - da;
			if (da < 0.3 && dx * dx + dy * dy > 0.04) continue; // V-notch
			mask.set(key(px, py), [px, py, dx, dy, ang]);
		}
	// water shadow just below the pad
	for (const [px, py] of mask.values()) if (!mask.has(key(px, py + 1))) img.set(px, py + 1, L.water[1]);
	for (const [px, py, dx, dy, ang] of mask.values()) {
		const edge = !mask.has(key(px + 1, py)) || !mask.has(key(px - 1, py)) || !mask.has(key(px, py + 1)) || !mask.has(key(px, py - 1));
		if (edge) {
			img.set(px, py, dy < -0.3 && dx < 0.2 ? L.pad[3] : L.pad[0]);
			continue;
		}
		let v = 0.72 - dx * 0.2 - dy * 0.26 + (hash2(px, py, 5) - 0.5) * 0.15;
		if (Math.abs(Math.sin((ang - notch) * 3.5)) < 0.16) v -= 0.18; // veins
		if (dy < -0.25 && dx < 0.1 && hash2(px, py, 6) > 0.55) v = 0.95; // lime glints
		img.set(px, py, pick(L.pad, v, px, py));
	}
}
const LOTUS = ["...l...", ".l.p.l.", ".pplpp.", "dpgggpd", ".ddddd."];
function lotus(img, x, y) {
	const col = { l: hex("#FFD1DF"), p: hex("#FF8FB1"), d: hex("#D9577F"), g: hex("#FFD447") };
	LOTUS.forEach((row, j) => [...row].forEach((ch, i) => ch !== "." && img.set(x - 3 + i, y - 4 + j, col[ch])));
}
function stepStone(img, x, y, rx) {
	const ry = rx * 0.5;
	// ripple ring and a dark wet side band under the flat top
	img.shade(x - rx - 2, y - ry, x + rx + 2, y + ry + 3, (px, py) => {
		const dx = (px + 0.5 - x) / (rx + 1.6);
		const dy = (py + 0.5 - y - 1.2) / (ry + 1.4);
		const d = dx * dx + dy * dy;
		return d <= 1 && d > 0.78 && dy > 0 ? L.water[5] : null;
	});
	img.ellipse(x, y + 1.4, rx, ry, L.step[0]);
	img.shade(x - rx - 1, y - ry - 1, x + rx + 1, y + ry + 1, (px, py) => {
		const dx = (px + 0.5 - x) / rx;
		const dy = (py + 0.5 - y) / ry;
		const d = dx * dx + dy * dy;
		if (d > 1) return null;
		const v = 0.6 - dx * 0.2 - dy * 0.3 - d * 0.15 + (hash2(px, py, 3) - 0.5) * 0.18;
		if (dy < 0.1 - dx * 0.4 && noise(px, py, 2.5, 0, 9) > 0.35) return pick(L.stepMoss, v + 0.1, px, py);
		return pick(L.step, v, px, py);
	});
}

// ---------- the glade: undergrowth seam, meadow, archway, dirt bank, pond, log, mushrooms ----------
// Pond outline (glade px): a rounded oval (screen X ~31-81 %, Y ~66-93 %) with a gently uneven shore,
// clear of both framing trunks. poolD < 1 inside the water.
const POOL = { cx: 222, cy: 114, rx: 90, ry: 25 };
function poolD(x, y) {
	const dx = (x + 0.5 - POOL.cx) / POOL.rx;
	const dy = (y + 0.5 - POOL.cy) / POOL.ry;
	const a = (Math.atan2(dy, dx) + Math.PI) / (2 * Math.PI); // 0..1, periodic
	const wob = 1 + (noise(a * 14, 0, 1, 14, 501) - 0.5) * 0.09 + (noise(a * 40, 0, 1, 40, 502) - 0.5) * 0.03;
	return Math.hypot(dx, dy) / wob;
}
const inWater = (x, y) => poolD(x, y) <= 1;
// Per-column water top/bottom and per-row left/right extents.
const POOL_TOP = [];
const POOL_BOT = [];
const POOL_L = [];
const POOL_R = [];
for (let x = 0; x < 400; x++)
	for (let y = POOL.cy - POOL.ry - 4; y <= POOL.cy + POOL.ry + 4; y++)
		if (inWater(x, y)) {
			if (POOL_TOP[x] === undefined) POOL_TOP[x] = y;
			POOL_BOT[x] = y;
			if (POOL_L[y] === undefined) POOL_L[y] = x;
			POOL_R[y] = x;
		}

// Multi-shaded, faceted boulder with a moss cap, crisp charcoal outline and (in water) a pale wet ring.
const STONE_INK = hex("#161A1B");
function boulder(img, x, y, rx, ry, seed, wet) {
	if (wet)
		img.shade(x - rx - 3, y, x + rx + 3, y + ry + 2, (px, py) => {
			const dx = (px + 0.5 - x) / (rx + 2);
			const dy = (py + 0.5 - y - ry * 0.55) / (ry * 0.55 + 1.2);
			const d = dx * dx + dy * dy;
			return d <= 1 && d > 0.55 ? L.water[d > 0.8 ? 6 : 5] : null;
		});
	outlined(
		img,
		(t) => {
			t.shade(x - rx - 2, y - ry - 2, x + rx + 2, y + ry + 2, (px, py) => {
				const dx = (px + 0.5 - x) / rx;
				const dy = (py + 0.5 - y) / ry;
				const ang = Math.atan2(dy, dx);
				const edge = 0.86 + 0.14 * hash2(Math.floor((ang + 4) * 1.7), seed, 3);
				const d2 = dx * dx + dy * dy;
				if (d2 > edge * edge || dy > 0.6) return null;
				const facet = hash2(Math.floor((ang + 4) * 2.3), Math.floor(d2 * 2.2), seed);
				let v = 0.62 - dx * 0.26 - dy * 0.42 - d2 * 0.14 + (facet - 0.5) * 0.24 + (hash2(px, py, seed + 1) - 0.5) * 0.1;
				if (dy > 0.28) v -= 0.2;
				if (dy < -0.18 + (noise(px, 0, 2.5, 0, seed + 2) - 0.5) * 0.7 && dx < 0.55) return pick(L.mossE, v + 0.2 + (dy < -0.62 ? 0.18 : 0), px, py);
				return pick(L.stone, v, px, py);
			});
			// A hairline crack and a couple of sparkling highlights.
			let cx = x + rx * 0.2;
			for (let j = 0; j < ry * 0.9; j++) {
				cx += hash2(j, seed, 4) < 0.35 ? 1 : hash2(j, seed, 5) < 0.3 ? -1 : 0;
				if (t.alpha(cx, y - ry * 0.2 + j) > 0) t.set(cx, y - ry * 0.2 + j, L.stone[1]);
			}
			t.set(x - rx * 0.45, y - ry * 0.25, L.stone[6]);
			t.set(x - rx * 0.3, y - ry * 0.05, L.stone[5]);
		},
		STONE_INK,
	);
}

function glade() {
	const { w, h, GL } = POND;
	const img = new Img(w, h);
	const r = rng(7071);

	// ----- Undergrowth: dark varied bush mounds (taller toward the sides), spiky back ferns -----
	for (let i = 0; i < 42; i++) {
		const x = (i / 42) * w + (r() - 0.5) * 12;
		const side = Math.abs(x - 205) / 200;
		blob(img, x, GL - 3 - side * 5 + r() * 4, 5 + r() * 6 + side * 6, L.bush, { seed: 900 + i, range: 0.75, lobes: 11, bump: 0.36, flatBottom: 0.7 });
	}
	for (let i = 0; i < 20; i++) fern(img, 6 + r() * (w - 12), GL + 1, 10 + r() * 9, 300 + i, L.bush, { tone: 0.2, leaf: 4 });
	for (let i = 0; i < 26; i++) blob(img, r() * w, GL - 1 + r() * 4, 4 + r() * 5, L.leaf, { seed: 950 + i, range: 0.62, base: 0.04, lobes: 10, bump: 0.34, flatBottom: 0.6 });

	// ----- Meadow, sunlit in the centre, with a ragged top edge -----
	const mtop = [];
	for (let x = 0; x < w; x++) mtop[x] = GL + Math.round((noise(x, 0, 9, 0, 71) - 0.5) * 8 + (noise(x, 0, 3, 0, 72) - 0.5) * 4);
	for (let x = 0; x < w; x++)
		for (let y = mtop[x]; y < h; y++) {
			let v = 0.4 + (noise(x, y, 7, 0, 5) - 0.5) * 0.36 + (noise(x, y, 2.5, 0, 6) - 0.5) * 0.18;
			v += 0.22 * Math.exp(-(((x - 205) / 85) ** 2)) * clamp(1 - (y - GL - 14) / 20, 0, 1);
			v -= 0.32 * clamp(1 - (y - mtop[x]) / 7, 0, 1);
			v += (y - GL) * 0.004;
			const stroke = hash2(x, Math.floor(y / 2), 78);
			if (stroke > 0.85) v += 0.16;
			else if (stroke < 0.08) v -= 0.16;
			img.set(x, y, pick(L.grass, v, x, y));
		}
	// Jagged blades of varied height poking up into the bushes (no ruled horizon).
	for (let x = 0; x < w; x++) {
		if (hash2(x, 1, 79) < 0.22) continue;
		const bh = 2 + Math.floor(hash2(x, 2, 79) * 8 * (0.3 + noise(x, 0, 5, 0, 80)));
		const lean = hash2(x, 3, 79) < 0.5 ? -0.3 : 0.3;
		for (let j = 1; j <= bh; j++) img.set(x + lean * j, mtop[x] - j, pick(L.grass, 0.3 + (j / bh) * 0.45, x, mtop[x] - j));
	}
	for (let i = 0; i < 46; i++) tuft(img, r() * w, GL + 2 + r() * 6, 6 + r() * 6, 1500 + i, 0.08);
	for (let i = 0; i < 18; i++) fern(img, 4 + r() * (w - 8), GL + 6 + r() * 5, 7 + r() * 7, 1400 + i, L.fern, { tone: -0.04 });
	for (let i = 0; i < 10; i++) {
		const x = 10 + r() * (w - 20);
		if (x > 236 && x < 330) continue; // archway base gets its own stones
		mossRock(img, x, GL + 6 + r() * 6, 2.5 + r() * 2.5, 1.8 + r() * 1.2, 1300 + i);
	}
	for (let i = 0; i < 26; i++) flower(img, Math.round(8 + r() * (w - 16)), Math.round(GL + 4 + r() * 12), r() < 0.75 ? "#FFE15A" : "#FFF3B0");

	// ----- Weathered stone archway, tilted ~1.5 degrees and settled into the ground -----
	const arch = new Img(w, h);
	const ax = 285;
	const base = GL + 12; // pillar feet
	const sy = base - 36; // spring line (top of the caps)
	const R1 = 15;
	const R2 = 27;
	const pillars = [
		[ax - R2, ax - R1],
		[ax + R1 + 1, ax + R2 + 1],
	];
	for (const [p0, p1] of pillars) {
		const pw = p1 - p0;
		const inner = p0 < ax ? 1 : 0; // the side of the pillar facing the opening (u = 1 or 0)
		for (let y = sy + 2; y < base; y++) {
			const course = Math.floor((base - 1 - y) / 6);
			const cy = (base - 1 - y) % 6;
			const split = p0 + (course % 2 ? 4 : 8);
			for (let x = p0; x < p1; x++) {
				const u = (x - p0 + 0.5) / pw;
				const block = x < split ? 0 : 1;
				let v = 0.6 + (0.5 - u) * 0.44 + (hash2(course, block, 33 + p0) - 0.5) * 0.36;
				v += (noise(x, y, 2.5, 0, 34) - 0.5) * 0.22;
				if (cy === 5) v += 0.2;
				if (cy === 1) v -= 0.1;
				if (cy === 0 || x === split) v = 0.02;
				if (Math.abs(u - inner) < 0.14) v -= 0.34; // shadowed inner face of the opening
				else if (u > 0.88) v -= 0.18;
				if (hash2(x, y, 35) > 0.94) v -= 0.28;
				arch.set(x, y, pick(L.stone, v, x, y));
			}
		}
		// Hairline cracks down the pillar faces.
		for (let k = 0; k < 2; k++) {
			let cx = p0 + 3 + k * 5;
			for (let y = sy + 6 + k * 9; y < sy + 18 + k * 11; y++) {
				cx += hash2(y, k, 36 + p0) < 0.3 ? 1 : hash2(y, k, 37 + p0) < 0.3 ? -1 : 0;
				if (cx > p0 && cx < p1 - 1) arch.set(cx, y, L.stone[1]);
			}
		}
		for (let y = sy - 3; y <= sy + 1; y++) {
			const wide = y <= sy - 1;
			const x0 = p0 - (wide ? 3 : 1);
			const x1 = p1 + (wide ? 3 : 1);
			for (let x = x0; x < x1; x++) {
				const u = (x - x0 + 0.5) / (x1 - x0);
				let v = 0.72 + (0.5 - u) * 0.3 + (noise(x, y, 2, 0, 36) - 0.5) * 0.15;
				if (y === sy - 3) v += 0.16;
				if (y === sy - 1 || y === sy + 1) v -= 0.3;
				arch.set(x, y, pick(L.stone, v, x, y));
			}
		}
	}
	const cx = ax + 0.5;
	const cyA = sy - 3;
	arch.shade(ax - R2 - 4, cyA - R2 - 5, ax + R2 + 4, cyA, (x, y) => {
		const dx = x + 0.5 - cx;
		const dy = y + 0.5 - cyA;
		if (dy > 0) return null;
		const d = Math.hypot(dx, dy);
		const ang = Math.atan2(dy, dx);
		const key = Math.abs(ang + Math.PI / 2) < 0.16;
		const outer = key ? R2 + 3 : R2;
		const inner = key ? R1 - 1 : R1;
		if (d < inner || d > outer) return null;
		const seg = ((ang + Math.PI) / Math.PI) * 9;
		const joint = Math.abs(seg - Math.round(seg)) * (Math.PI / 9) * d < 0.6 && !key;
		const keyEdge = key && Math.abs(Math.abs(ang + Math.PI / 2) - 0.16) * d < 0.7;
		let v = 0.6 + (-dx / d) * 0.18 + (-dy / d) * 0.12 + (hash2(Math.floor(seg), 1, 37) - 0.5) * 0.24;
		v += (noise(x, y, 2.5, 0, 38) - 0.5) * 0.2;
		if (d > outer - 1.2) v += 0.14;
		if (d < inner + 1.6) v -= 0.36; // deep crevice along the inner curve
		if (key) v += 0.1;
		if (joint || keyEdge) v = 0.02;
		const mossy = noise(x, y, 4, 0, 39) > 0.7 - (-dy / R2) * 0.16;
		if (mossy && d > (R1 + R2) / 2) return pick(L.mossE, v + 0.08, x, y);
		return pick(L.stone, v, x, y);
	});
	// Thick moss over the crown and shoulders, streaks down the pillars.
	for (let i = 0; i < 12; i++) {
		const a = -Math.PI + 0.35 + (i / 11) * (Math.PI - 0.7) + (r() - 0.5) * 0.2;
		if (i % 4 === 2) continue; // leave bare stone showing between the clumps
		const rr = R2 + 1.5 + r() * 1.5;
		blob(arch, cx + Math.cos(a) * rr, cyA + Math.sin(a) * rr, 2.2 + r() * 2.4, L.mossE, { seed: 1600 + i, lobes: 8, bump: 0.38, base: 0.05 });
	}
	for (const [p0, p1] of pillars)
		for (let x = p0; x < p1; x++) {
			const run = Math.floor(noise(x, 0, 2.5, 0, 41) * 14) - 4;
			for (let y = sy + 2; y < sy + 2 + run; y++) if (hash2(x, y, 42) > 0.4) arch.set(x, y, pick(L.mossE, 0.6 - (y - sy) * 0.02, x, y));
		}
	const vines = [];
	for (let k = 0; k < 10; k++) {
		const a = -Math.PI + 0.32 + (k / 9) * (Math.PI - 0.64);
		const vx = cx + Math.cos(a) * (R1 + 0.5);
		const vy = cyA + Math.sin(a) * (R1 + 0.5);
		vines.push([vx, vy, Math.min(base - vy - 4, 8 + ((k * 7) % 5) * 5 + r() * 6), 1700 + k]);
	}
	for (const [vx, len, sd] of [[ax - R2 + 2, 12, 1720], [ax + R2 - 1, 16, 1721], [ax - 20, 8, 1722], [ax + 22, 10, 1723]])
		vines.push([vx, cyA - Math.sqrt(Math.max(0, R2 * R2 - (vx - cx) ** 2)) + 1, len, sd]);
	for (const [y0, y1, half] of [[base, base + 3, 33], [base + 3, base + 7, 39]])
		for (let y = y0; y < y1; y++)
			for (let x = ax - half; x <= ax + half; x++) {
				let v = 0.62 + ((ax - x) / half) * 0.12 + (noise(x, y, 2.5, 0, 43) - 0.5) * 0.2;
				if (y === y0) v += 0.18;
				if (y === y1 - 1) v -= 0.2;
				if ((x - ax + 64 + (y0 === base ? 0 : 5)) % 11 === 0 && y > y0) v = 0.1;
				if (x === ax - half || x === ax + half) v -= 0.2;
				arch.set(x, y, pick(L.stone, v, x, y));
			}
	// Bold charcoal outline around the outer and inner edges, then the vines drape over it.
	arch.outline(STONE_INK, (x, y) => y < base);
	for (const [vx, vy, len, sd] of vines) vine(arch, vx, vy, len, sd);
	// Rotate by ~1.5 degrees about the base centre (nearest-neighbour backward map: a crooked settle).
	const th = 0.026;
	for (let y = 0; y < h; y++)
		for (let x = ax - 50; x <= ax + 50; x++) {
			const c = arch.get(Math.round(x + (y - base) * th), Math.round(y - (x - ax) * th));
			if (c && c[3] > 0) img.set(x, y, [c[0], c[1], c[2]], c[3]);
		}
	// Settled into the turf: moss over the lower step, grass blades and mossy stones over the corners.
	for (let x = ax - 40; x <= ax + 40; x++) {
		const yb = base + 6 + Math.round((x - ax) * th);
		if (noise(x, 0, 3, 0, 44) > 0.5) img.set(x, yb - 3, pick(L.moss, 0.62, x, yb));
		if (hash2(x, 7, 45) > 0.35) {
			const bh = 1 + Math.floor(hash2(x, 8, 45) * 4);
			for (let j = 0; j < bh; j++) img.set(x + (hash2(x, 9, 45) < 0.5 ? 0 : (j > 1 ? 1 : 0)), yb + 1 - j, pick(L.grass, 0.4 + j * 0.12, x, yb - j));
		}
	}
	mossRock(img, ax - 41, base + 6, 4.5, 3, 2401);
	mossRock(img, ax - 35, base + 8, 3, 2, 2402);
	mossRock(img, ax + 42, base + 7, 5, 3.2, 2403);
	mossRock(img, ax + 48, base + 9, 3, 2, 2404);
	fern(img, ax - 44, base + 9, 15, 1801, L.fern, { fronds: 6 });
	fern(img, ax + 46, base + 10, 16, 1802, L.fern, { fronds: 6 });
	fern(img, ax - 31, base + 9, 9, 1803, L.fern, { tone: 0.08 });
	fern(img, ax + 34, base + 10, 10, 1804, L.fern, { tone: 0.08 });
	for (let i = 0; i < 9; i++) tuft(img, ax - 38 + i * 9.5 + r() * 3, base + 8 + r() * 2, 3 + r() * 3, 2410 + i, 0.06);
	for (const [fx, fy, col] of [[ax - 50, base + 4, "#FFE15A"], [ax + 54, base + 5, "#FFE15A"], [ax - 27, base + 9, "#FFF3B0"]]) flower(img, fx, fy, col);

	// ----- Curved umber dirt bank around the far half of the pond (sandy rim, overhanging grass) -----
	const near = (x) => clamp((x - POOL.cx) / POOL.rx, -1, 1);
	for (let x = 0; x < w; x++) {
		if (POOL_TOP[x] === undefined) continue;
		const t = POOL_TOP[x];
		const thick = Math.max(2, Math.round(2 + 5 * Math.sqrt(Math.max(0, 1 - near(x) ** 4)) + noise(x, 0, 6, 0, 510) * 1.4));
		for (let j = 1; j <= thick; j++) {
			const y = t - j;
			let v;
			if (j === thick) v = 0.92;
			else if (j === thick - 1) v = 0.78;
			else if (j === 1) v = 0.16;
			else if (j === 2) v = 0.34;
			else v = 0.56 + (noise(x, y, 3, 0, 511) - 0.5) * 0.3;
			if (hash2(x, y, 512) > 0.93 && j > 2 && j < thick - 1) v = 0.85; // pebbles
			if (hash2(x, y, 513) < 0.05 && j > 1) v -= 0.25; // root threads
			img.set(x, y, pick(L.dirt, v, x, y));
		}
		const rim = t - thick;
		if (hash2(x, 0, 514) > 0.35) img.set(x, rim, pick(L.grass, 0.45 + hash2(x, 1, 514) * 0.3, x, rim));
		if (hash2(x, 2, 514) > 0.72) img.set(x, rim + 1, pick(L.grass, 0.35, x, rim + 1));
		if (hash2(x, 3, 514) > 0.6) for (let j = 1; j <= 1 + Math.floor(hash2(x, 4, 514) * 3); j++) img.set(x, rim - j, pick(L.grass, 0.5 + j * 0.08, x, rim - j));
	}
	// The earth curves down both ends of the oval; the near shore is a dark grassy lip with blades leaning in.
	for (let y = POOL.cy - POOL.ry; y <= POOL.cy + POOL.ry + 2; y++) {
		if (POOL_L[y] === undefined) continue;
		const upper = y < POOL.cy + 6;
		for (const [ex, dir] of [[POOL_L[y], -1], [POOL_R[y], 1]])
			for (let k = 1; k <= 3; k++) {
				const px = ex + dir * k;
				if (inWater(px, y)) continue;
				img.set(px, y, upper ? pick(L.dirt, k === 3 ? 0.8 : 0.22 + k * 0.15, px, y) : pick(L.grass, 0.1 + k * 0.08, px, y));
			}
	}
	for (let x = 0; x < w; x++) {
		if (POOL_BOT[x] === undefined) continue;
		const b = POOL_BOT[x];
		img.set(x, b + 1, pick(L.grass, 0.1, x, b + 1));
		img.set(x, b + 2, pick(L.grass, 0.24, x, b + 2));
		if (hash2(x, 5, 516) > 0.55) for (let j = 0; j < 1 + Math.floor(hash2(x, 6, 516) * 3); j++) img.set(x + (j > 1 ? 1 : 0), b - j, pick(L.grass, 0.45 + j * 0.12, x, b - j));
	}

	// ----- Turquoise water: deep shoreline shadow under the far bank, bright body, pale ripples -----
	for (let y = 80; y < h; y++)
		for (let x = 0; x < w; x++) {
			if (!inWater(x, y)) continue;
			const ty = y - POOL_TOP[x];
			const d = poolD(x, y);
			let v = 0.5 + (noise(x, y, 9, 0, 520) - 0.5) * 0.12;
			v += 0.12 * Math.exp(-(((x - POOL.cx) / 62) ** 2)) * clamp((ty - 6) / 10, 0, 1);
			if (ty < 2) v = 0.12;
			else if (ty < 4) v = 0.26;
			else if (ty < 6) v -= 0.1;
			if (d > 0.95) v = Math.min(v, 0.22);
			else if (d > 0.88) v -= 0.1;
			const rp = noise(x * 0.3, y, 3, 0, 521);
			if (ty > 3 && d < 0.9 && y % 3 === 0 && rp > 0.66) v = 0.84;
			else if (ty > 3 && d < 0.9 && y % 3 === 1 && rp > 0.74) v = 0.68;
			img.set(x, y, pick(L.water, v, x, y));
		}

	// ----- Mossy boulders on the left and right shores (half in the water) -----
	for (const [bx, by, brx, bry, sd, wet] of [
		[134, 121, 6.5, 5, 2601, true],
		[127, 129, 5, 4, 2602, false],
		[141, 132, 4, 3, 2603, true],
		[310, 103, 6.5, 5, 2604, true],
		[318, 113, 5, 4, 2605, false],
		[309, 124, 5.5, 4, 2606, true],
		[298, 134, 4, 3, 2607, true],
		[322, 125, 3.5, 2.6, 2608, false],
	])
		boulder(img, bx, by, brx, bry, sd, wet);

	// ----- Lily pads, lotuses and flat mossy stepping-stone pads (left and right of the lobby buttons) -----
	stepStone(img, 150, 114, 4.5);
	stepStone(img, 284, 117, 5);
	stepStone(img, 270, 129, 4);
	for (const [px, py, prx, notch, flower] of [
		[156, 104, 5, 0.7, true],
		[151, 127, 5.2, 2.3, false],
		[258, 100, 5.8, 0.6, true],
		[288, 102, 5, 2.4, false],
		[264, 113, 6, 0.9, true],
		[294, 122, 4.8, 2.2, true],
		[248, 132, 5.2, 0.8, false],
	]) {
		lilyPad(img, px, py, prx, notch);
		if (flower) lotus(img, px - 1, py);
	}
	lotus(img, 287, 130);

	// ----- Coarse fallen log on the left bank, angled down toward the pond -----
	const lx0 = 68;
	const lx1 = 134;
	const lr = 10;
	const yc = (x) => 96 + (x - lx0) * (5 / 66);
	// Two toadstools tucked just behind the hollow end (drawn first so the log overlaps their feet).
	mushroom(img, 126, 89, 4);
	mushroom(img, 133, 90, 3);
	img.ellipse((lx0 + lx1) / 2 + 2, yc((lx0 + lx1) / 2) + lr, (lx1 - lx0) / 2 + 6, 3.5, L.grass[0]); // contact shadow
	for (let x = lx0; x <= lx1; x++) {
		const c = yc(x);
		const inMoss = x > 78 && x < 128;
		const mossT = inMoss ? 3 + noise(x, 0, 5, 0, 82) * 3 : noise(x, 0, 4, 0, 83) > 0.6 ? 2 : 0;
		for (let y = Math.floor(c - lr); y <= c + lr; y++) {
			if (x - lx0 < Math.floor(hash2(0, y, 85) * 5)) continue; // splintered left end
			const s = (y + 0.5 - (c - lr)) / (2 * lr);
			let v = 0.78 - s * 0.68;
			const g = s * 9 + (noise(x, 0, 10, 0, 81) - 0.5) * 1.8 + (noise(x, s * 6, 3, 0, 84) - 0.5) * 0.7;
			const fg = g - Math.floor(g);
			if (fg < 0.26) v -= 0.46; // deep grooves along the bark
			else if (fg > 0.7) v += 0.24; // ridge highlights
			if (x % 11 === Math.floor(hash2(Math.floor(g), 0, 86) * 11) && hash2(x, Math.floor(g), 87) > 0.35) v -= 0.34; // plate breaks
			v += (hash2(x, y, 88) - 0.5) * 0.14;
			if (y < c - lr + mossT) img.set(x, y, pick(L.mossE, 0.92 - (y - (c - lr)) * 0.1 + (noise(x, y, 3, 0, 89) - 0.5) * 0.3, x, y));
			else img.set(x, y, pick(x - lx0 < 4 ? L.wood : L.logBark, x - lx0 < 4 ? v + 0.15 : v, x, y));
		}
		if (inMoss && noise(x, 0, 3, 0, 90) > 0.45) img.set(x, Math.floor(c - lr) - 1, pick(L.mossE, 0.85, x, c));
		if (inMoss && noise(x, 0, 2, 0, 91) > 0.62) img.set(x, Math.floor(c - lr) - 2, pick(L.mossE, 0.95, x, c));
	}
	// Moss drips down the side.
	for (let x = 80; x < 128; x += 1) if (noise(x, 0, 2.5, 0, 92) > 0.6) for (let j = 0; j < 2 + Math.floor(hash2(x, 0, 93) * 4); j++) img.set(x, Math.floor(yc(x) - lr) + 4 + j, pick(L.mossE, 0.55, x, j));
	for (let i = 0; i < 7; i++) tuft(img, 84 + i * 6.5, Math.floor(yc(84 + i * 6.5) - lr) + 1, 2 + (i % 3), 2300 + i, 0.15);
	// Broken branch stub jutting up-left from the top.
	tube(img, [[93, yc(93) - lr + 3], [91, yc(93) - lr - 2], [88, yc(93) - lr - 7], [84, 78]], 2.8, 1.5, L.logBark, { tone: 0.12, moss: 94, mossP: L.mossE });
	for (const [dx, dy] of [[0, 0], [1, -1], [-1, 0], [0, -1], [2, 0]]) img.set(84 + dx, 77 + dy, L.wood[(dx + 3) % 5]);
	// Hollow end: bark rim, tan cut wood with growth rings, dark cavity.
	const ex = lx1;
	const ey = yc(lx1);
	img.ellipse(ex, ey, 5.6, lr + 0.6, L.logBark[2]);
	img.ellipse(ex + 0.3, ey, 4.9, lr - 0.3, L.wood[4]);
	img.ellipse(ex + 0.3, ey, 4.3, lr - 1.4, L.wood[3]);
	img.ellipse(ex + 0.3, ey, 3.8, lr - 2.6, L.wood[1]);
	img.ellipse(ex + 0.3, ey, 3.4, lr - 3.6, L.wood[3]);
	img.ellipse(ex + 0.4, ey, 2.9, lr - 4.8, L.wood[1]);
	img.ellipse(ex + 0.5, ey, 2.5, lr - 5.6, hex("#24150C"));
	img.ellipse(ex + 0.8, ey + 0.5, 1.7, lr - 7, hex("#0E0805"));
	for (let y = Math.floor(ey - lr - 1); y < ey - lr + 3; y++) for (let x = ex - 5; x <= ex + 3; x++) if (img.alpha(x, y) && noise(x, y, 2, 0, 95) > 0.42) img.set(x, y, pick(L.mossE, 0.75, x, y));
	// Two toadstools on the mossy log (with the two behind it and one by the arch: five accents in all).
	mushroom(img, 94, Math.floor(yc(94) - lr), 4);
	mushroom(img, 101, Math.floor(yc(101) - lr) + 1, 3);
	for (const [tx, ty] of [[97, 118], [107, 118], [117, 119], [127, 119]]) tuft(img, tx, ty, 3, 2320 + tx, 0.1);

	// Mushroom beside the archway's lower-right base.
	mushroom(img, 290, 89, 3);

	// Meadow tufts and flowers away from the water and the log.
	for (const [fx, fy, len, sd] of [[86, 132, 10, 2330], [104, 140, 9, 2331], [118, 128, 7, 2332], [330, 120, 9, 2333], [314, 138, 8, 2334]]) fern(img, fx, fy, len, sd, L.fern, { tone: 0.04 });
	for (let i = 0; i < 160; i++) {
		const x = Math.floor(r() * w);
		const y = Math.floor(GL + 10 + r() * (h - GL - 12));
		if (inWater(x, y + 3) || inWater(x - 4, y + 3) || inWater(x + 4, y + 3) || (POOL_TOP[x] !== undefined && y > POOL_TOP[x] - 9 && y < POOL_BOT[x] + 3)) continue;
		if (x > lx0 - 4 && x < lx1 + 6 && y > yc(x) - lr - 3 && y < yc(x) + lr + 2) continue;
		if (x > ax - 45 && x < ax + 45 && y < base + 9) continue;
		tuft(img, x, y, 2 + r() * 3, 2100 + i, 0.15);
		if (i % 9 === 0) flower(img, x, y - 4, "#FFE15A");
	}
	return img;
}

// ---------- ancient framing trees ----------
const TRUNK = 66;
function coarseBark(i, y, u, seed) {
	let v = 0.18 + Math.max(0, 1 - Math.abs(u - 0.62) * 2.1) * 0.66;
	if (u > 0.94) v -= 0.24;
	if (u < 0.06) v -= 0.08;
	const wander = (noise(0, y, 23, 0, seed + 3) - 0.5) * 4;
	const f = noise(i + wander, y / 9, 2.6, 0, seed);
	if (f < 0.32) v -= 0.46;
	else if (f < 0.4) v -= 0.18;
	else if (f > 0.72) v += 0.14;
	if (y % 11 === 0 && hash2(Math.floor((i + wander) / 3), Math.floor(y / 11), seed + 5) > 0.8) v -= 0.3;
	return v + (hash2(i, y, seed + 7) - 0.5) * 0.12;
}
// Moss: thick blankets on the lit side plus streaks, so the trunk reads green and alive.
function barkMoss(i, y, u, seed) {
	if (u > 0.62 || u < 0.05) return false;
	if (u < 0.5 && noise(i / 2, y / 12, 3, 0, seed + 17) > 0.7) return true;
	return noise(i, y / 3, 4, 0, seed + 11) > 0.69 || noise(i, y / 1.5, 3, 0, seed + 13) > 0.84;
}
// One bark pixel of a framing trunk (shared by the shaft and its root flare so the two never seam):
// moss blankets get a sunlit lime top edge and cast a dark shadow line onto the bark below them.
function barkPixel(img, i, y, u, ty) {
	const v = coarseBark(i, ty, u, 515);
	if (barkMoss(i, ty, u, 515)) {
		if (!barkMoss(i, ty - 1, u, 515)) img.set(i, y, L.mossE[5]);
		else if (!barkMoss(i, ty - 2, u, 515)) img.set(i, y, pick(L.mossE, 0.82, i, y));
		else img.set(i, y, pick(L.mossE, v * 0.7 + 0.12 + (noise(i, ty, 2, 0, 519) - 0.5) * 0.25, i, y));
		return;
	}
	if (barkMoss(i, ty - 1, u, 515)) {
		img.set(i, y, L.frame[0]);
		return;
	}
	img.set(i, y, pick(L.frame, v, i, y));
}
// Epiphyte: a fern sprouting from a bark crevice on the trunk's inner edge, with a moss cushion.
function trunkFern(img, x, y, len, seed, lean) {
	outlined(img, (t) => {
		blob(t, x - 1, y + 1, 3.5, L.mossE, { seed, lobes: 8, bump: 0.3, base: 0.12, squash: 0.6 });
		fern(t, x, y, len, seed, L.fern, { fronds: 6, lean, leaf: 4, tone: 0.04 });
	});
}
// Twig with a leafy tuft jutting from the trunk's inner edge.
function sideTwig(img, x, y, len, seed) {
	outlined(img, (t) => {
		tube(t, [[x - 2, y], [x + len * 0.35, y - len * 0.12], [x + len * 0.7, y - len * 0.3], [x + len, y - len * 0.42]], 2.2, 0.8, L.frame, { tone: 0.15, grain: seed });
		leafMass(t, x + len, y - len * 0.45, 6, seed + 1, { base: 0.04, squash: 0.7 });
		leafMass(t, x + len * 0.6, y - len * 0.42, 4.5, seed + 2, { base: -0.06, squash: 0.7 });
		leafMass(t, x + len * 0.85, y - len * 0.2, 4, seed + 3, { base: -0.14, squash: 0.7 });
	});
}
function barkShaft(w, h) {
	const img = new Img(w, h);
	for (let y = 0; y < h; y++)
		for (let i = 0; i < TRUNK; i++) barkPixel(img, i, y, (i + 0.5) / TRUNK, y);
	vine(img, TRUNK + 1, 0, h - 2, 61, { sway: 0.25, leafP: L.canopy });
	vine(img, TRUNK - 20, 40, 70, 62, { sway: 0.2, leafP: L.canopy });
	vine(img, TRUNK - 9, h - 90, 60, 63, { sway: 0.2, leafP: L.canopy });
	vine(img, TRUNK - 32, 150, 46, 64, { sway: 0.2, leafP: L.canopy });
	for (const [y, len, sd, lean] of [[h - 34, 17, 671, 0.55], [h - 118, 15, 672, 0.6], [h - 205, 16, 673, 0.5], [h - 290, 14, 674, 0.6]]) trunkFern(img, TRUNK - 3, y, len, sd, lean);
	sideTwig(img, TRUNK, h - 52, 18, 640);
	sideTwig(img, TRUNK, h - 14, 13, 650);
	sideTwig(img, TRUNK, h - 160, 20, 660);
	sideTwig(img, TRUNK, h - 248, 17, 665);
	sideTwig(img, TRUNK, h - 330, 19, 668);
	return img;
}
// Trunk flare with buttress roots growing out of it: the same bark palette and lengthwise grain ridges
// as the trunk, moss along their tops, diving into a mossy grass floor (no dark soil slab).
function gnarlRoot(w, h, shaftH) {
	const img = new Img(w, h);
	for (let x = 0; x < w; x++) {
		const top = Math.round(h - 4 - Math.max(0, 1 - x / 130) * 12 + (noise(x, 0, 7, 0, 91) - 0.5) * 4);
		for (let y = top; y < h; y++) img.set(x, y, pick(L.grass, 0.14 + (y - top) * 0.03 + (noise(x, y, 3, 0, 93) - 0.5) * 0.25 + (y === top ? 0.3 : 0), x, y));
	}
	for (let y = 0; y < h; y++) {
		const t = y / h;
		const tw = Math.round(TRUNK + Math.pow(t, 2.2) * 30);
		for (let i = 0; i < tw; i++) barkPixel(img, i, y, (i + 0.5) / tw, shaftH + y);
	}
	const roots = [
		{ pts: [[50, 34], [64, 52], [78, 74], [90, 102]], r0: 9, r1: 3, seed: 1 },
		{ pts: [[58, 58], [78, 72], [100, 90], [126, 108]], r0: 8, r1: 2.4, seed: 2 },
		{ pts: [[40, 70], [56, 88], [74, 102], [98, 115]], r0: 9, r1: 3, seed: 3 },
		{ pts: [[66, 84], [90, 94], [116, 102], [148, 110]], r0: 5, r1: 1.6, seed: 4 },
		{ pts: [[14, 86], [24, 98], [36, 106], [52, 116]], r0: 7, r1: 2.2, seed: 5 },
	];
	for (const rt of roots) tube(img, rt.pts, rt.r0, rt.r1, L.frame, { ridges: 2.2, grain: 96 + rt.seed, moss: 97 + rt.seed, mossP: L.mossE, mossAmt: 0.5, mossDepth: 0.45, tone: 0.06 });
	// Where each root dives into the floor: grass tufts over the tip.
	for (const [x, y] of [[90, 102], [124, 107], [97, 112], [146, 109], [51, 112]]) for (let k = -1; k <= 1; k++) tuft(img, x + k * 3, y + 2, 3 + Math.abs(k), 2600 + x + k, 0.05);
	return img;
}
// Lush plants for a root flare: a moss blanket over the roots, a leafy shrub and big outlined ferns.
function rootPlants(img, h, ferns, shrubs) {
	for (const [x, y, rad, sd] of shrubs) outlined(img, (t) => {
		leafMass(t, x, y, rad, sd, { p: L.leaf, base: -0.04, squash: 0.72 });
		leafMass(t, x + rad * 0.8, y + rad * 0.3, rad * 0.75, sd + 1, { p: L.leaf, base: 0.04, squash: 0.72 });
	});
	for (const [x, y, len, sd, o] of ferns) outlined(img, (t) => fern(t, x, y, len, sd, L.fern, o));
}
function rootLeft(w, h, shaftH) {
	const img = gnarlRoot(w, h, shaftH);
	rootPlants(
		img,
		h,
		[
			[26, h + 1, 34, 2201, { tone: -0.04, leaf: 5, fronds: 7 }],
			[60, h + 2, 24, 2203, { tone: 0.02, leaf: 4, fronds: 6 }],
			[8, h - 20, 20, 2205, { tone: -0.08, leaf: 4, fronds: 5, lean: 0.4 }],
			[84, 86, 15, 2207, { tone: 0.06, leaf: 3.5, fronds: 5, lean: 0.3 }],
			[118, h + 1, 18, 2209, { tone: 0.04, leaf: 4, fronds: 6 }],
		],
		[[104, 104, 6, 2211]],
	);
	return img;
}
function rootRight(w, h, shaftH) {
	const img = gnarlRoot(w, h, shaftH).mirror();
	rootPlants(
		img,
		h,
		[
			[64, h + 2, 28, 2202, { tone: -0.02, leaf: 4, fronds: 6 }],
			[100, h + 1, 34, 2204, { tone: -0.06, leaf: 5, fronds: 7 }],
			[132, h + 2, 26, 2206, { tone: 0.02, leaf: 4, fronds: 5 }],
			[66, 86, 15, 2208, { tone: 0.06, leaf: 3.5, fronds: 5, lean: -0.3 }],
			[30, h + 1, 18, 2210, { tone: 0.04, leaf: 4, fronds: 6 }],
		],
		[[42, 104, 6, 2212]],
	);
	return img;
}
// An open bough curving inward from the left trunk: dense, high-reaching foliage by the trunk that
// thins to a few leafy tips (never a bar across the screen), a gnarled limb, hanging vines, all with
// crisp dark outlines. Mirrored for the right.
function bough(w, h, o = {}) {
	const img = new Img(w, h);
	const seed = o.seed ?? 733;
	const r = rng(seed);
	const y0 = o.y0 ?? h * 0.78;
	const tipX = o.tipX ?? w * 0.84;
	const tipY = o.tipY ?? h * 0.5;
	const rad = o.rad ?? 9;
	const limb = [[-8, y0], [w * 0.3, y0 - 3], [w * 0.62, (y0 + tipY) / 2 + 2], [tipX, tipY]];
	const leafAt = (t, lift, size, base, sd) => {
		const p = bez(limb, t);
		return [p[0] + (r() - 0.5) * 10, p[1] - lift, size, base, sd];
	};
	const back = [];
	const front = [];
	const n = o.n ?? 54;
	for (let i = 0; i < n; i++) {
		const t = Math.pow(r(), 1.3);
		const reach = 1 - t;
		back.push(leafAt(t, (4 + r() * 12) * (0.3 + reach * 1.7), rad * (0.55 + reach * 0.85) + r() * 3, -0.2 + r() * 0.08, seed * 10 + i));
	}
	for (let i = 0; i < n * 0.8; i++) {
		const t = Math.pow(r(), 1.2) * 0.98;
		const reach = 1 - t;
		front.push(leafAt(t, (2 + r() * 10) * (0.3 + reach * 1.5), rad * (0.45 + reach * 0.6) + r() * 3, -0.02 + r() * 0.12, seed * 10 + 100 + i));
	}
	const under = [];
	for (let i = 0; i < n * 0.4; i++) {
		const t = 0.05 + r() * 0.8;
		under.push(leafAt(t, -(3 + r() * 5), rad * 0.4 + r() * 2.5, -0.26, seed * 10 + 200 + i));
	}
	outlined(
		img,
		(t) => {
			for (const [x, y, s, b, sd] of back) leafMass(t, x, y, s, sd, { base: b, sprigs: 0.9 });
			for (const [x, y, s, b, sd] of under) leafMass(t, x, y, s, sd, { base: b, sprigs: 0.6 });
			tube(t, limb, o.limbR ?? 7, 2.4, L.frame, { ridges: 1.6, grain: seed + 2, moss: seed + 3, mossP: L.mossE, tone: 0.12 });
			const m = bez(limb, 0.45);
			tube(t, [m, [m[0] + w * 0.08, m[1] - h * 0.12], [m[0] + w * 0.16, m[1] - h * 0.24], [m[0] + w * 0.2, m[1] - h * 0.34]], 2.6, 1, L.frame, { grain: seed + 4, tone: 0.12 });
			leafMass(t, m[0] + w * 0.2, m[1] - h * 0.36, rad * 0.75, seed + 9, { base: 0.04, sprigs: 1.4 });
			leafMass(t, m[0] + w * 0.13, m[1] - h * 0.26, rad * 0.55, seed + 10, { base: -0.06 });
			const q = bez(limb, 0.7);
			tube(t, [q, [q[0] + w * 0.06, q[1] + h * 0.05], [q[0] + w * 0.12, q[1] + h * 0.1], [q[0] + w * 0.16, q[1] + h * 0.16]], 2, 0.9, L.frame, { grain: seed + 5, tone: 0.1 });
			leafMass(t, q[0] + w * 0.16, q[1] + h * 0.16, rad * 0.55, seed + 6, { base: -0.02 });
			for (const [x, y, s, b, sd] of front) leafMass(t, x, y, s, sd, { base: b, sprigs: 1.4 });
			leafMass(t, tipX, tipY - 2, rad * 0.6, seed + 7, { base: 0.06, sprigs: 1.6 });
			leafMass(t, tipX - rad * 0.7, tipY + 2, rad * 0.5, seed + 8, { base: -0.08 });
		},
		INK,
		(x) => x > 1,
	);
	// Vines draping from the inner two thirds of the limb.
	const nv = o.vines ?? 9;
	for (let k = 0; k < nv; k++) {
		const p = bez(limb, 0.08 + (k / Math.max(1, nv - 1)) * 0.62);
		const len = Math.min(h - p[1] - 4, (o.vineLen ?? 10) + ((k * 5) % 7) * 3 + r() * 8);
		if (len > 3) vine(img, p[0] + (r() - 0.5) * 4, p[1] + 5, len, seed + 30 + k, { leafP: L.canopy });
	}
	return img;
}

// ---------- atmosphere ----------
// Quantised, dithered alpha so soft light still reads as pixel art.
function ditherAlpha(a, x, y, levels = 8) {
	const t = BAYER[((y % 4) + 4) % 4][((x % 4) + 4) % 4];
	return Math.floor(clamp(a, 0, 1) * levels + t) / levels;
}
// Soft pastel mint/sage mist: light cream-aqua behind the title and pet, deeper sage-teal at the sides.
function mist(w, h) {
	const img = new Img(w, h);
	const core = hex("#CCEEE0");
	const mint = hex("#9FD3BE");
	const sage = hex("#6FA898");
	const warm = hex("#E4F2D6");
	const mix = (a, b, t) => a.map((v, k) => v + (b[k] - v) * t);
	for (let y = 0; y < h; y++)
		for (let x = 0; x < w; x++) {
			const dx = Math.abs(x + 0.5 - w / 2) / 100; // 1 ~ 28 % of a 356 px view from the centre
			const t = y / h;
			const gx = Math.exp(-Math.pow(dx / 0.92, 2));
			const gy = clamp((h - y) / 22, 0, 1) * clamp((y + 1) / 34, 0, 1) * (0.78 + 0.22 * clamp(t / 0.5, 0, 1)); // soft top and bottom: no ruled edge as it lifts
			const a = ditherAlpha(0.52 * gx * gy * (0.9 + noise(x, y, 16, 0, 31) * 0.2), x, y);
			if (a <= 0) continue;
			let c = dx < 0.55 ? mix(core, mint, dx / 0.55) : mix(mint, sage, clamp((dx - 0.55) / 0.6, 0, 1));
			c = mix(c, warm, 0.2 * Math.exp(-((dx / 0.35) ** 2)) * clamp(1 - Math.abs(t - 0.35) / 0.35, 0, 1));
			img.set(x, y, c, Math.round(a * 255));
		}
	return img;
}
// Diagonal golden-cream sunbeams slanting down from the canopy (top right to bottom left).
function sunbeams(w, h, beams) {
	const img = new Img(w, h);
	const cream = hex("#FFF0B5");
	const slope = 0.42;
	for (let y = 0; y < h; y++)
		for (let x = 0; x < w; x++) {
			let a = 0;
			for (const [x0, bw, peak] of beams) {
				const d = Math.abs(x + 0.5 - (x0 - y * slope)) / (bw / 2);
				if (d < 1) a = Math.max(a, peak * (1 - d * d));
			}
			const fade = Math.pow(clamp((h - 30 - y) / (h - 60), 0, 1), 0.7) * clamp(y / 45, 0, 1);
			const q = ditherAlpha(a * fade, x, y, 12);
			if (q > 0) img.set(x, y, cream, Math.round(q * 255));
		}
	return img;
}

const POND_RIPPLE = { x: 226, y: 116, rx: 64, ry: 15 };

module.exports = { L, MIST, glade, barkShaft, rootLeft, rootRight, bough, mist, sunbeams, TRUNK, POND_RIPPLE, helpers: { bez, tube, vine, fern, tuft, leafMass, outlined, ditherAlpha, INK } };
