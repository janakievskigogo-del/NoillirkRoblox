// Painters for the 0 m Fernhollow lobby (the forest-pond glade the player hovers in before the
// climb). These sprites pack into their own atlas (atlas3) so the higher-zone atlases stay
// byte-identical. Sizes are art pixels; the runtime scales them by an integer factor.
"use strict";
const { Img, pal, hex, rng, clamp, pick, noise, hash2, blob, BAYER } = require("./raster");
const { P, POND } = require("./art");

const L = {
	bark: pal("#160D08", "#24160D", "#352113", "#4A2F1B", "#634024", "#7E552F", "#9C6E3D"),
	moss: pal("#1D4017", "#2C5B21", "#407A2B", "#5A9A36", "#7FBA48", "#AAD866"),
	stone: pal("#2A312E", "#3F4844", "#57615C", "#727D77", "#909A93", "#B1B9B0", "#D3D8CE"),
	bush: pal("#09251B", "#0E3222", "#14402A", "#1B5132", "#25633B", "#337744"),
	fern: pal("#15411D", "#205A26", "#2F7630", "#44933A", "#62B048", "#8FCE63"),
	leaf: pal("#0D3021", "#13432B", "#1A5734", "#236C3B", "#2F8443", "#459D4B", "#66B757", "#93D26C"),
	cap: pal("#681311", "#921F1A", "#BF3128", "#DF4C39", "#F27759"),
	stem: pal("#B3A285", "#D8CBAF", "#F1E8D6", "#FFFBF0"),
	wood: pal("#5A391D", "#7B5128", "#9D6C38", "#BF8B50", "#DCAE77"),
	water: P.water,
	grass: P.grass,
};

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
			if (o.moss && q < -0.5 && noise(t * len, 0, 5, 0, o.moss) > 0.6) {
				img.set(x, y, pick(L.moss, v - 0.05, x, y));
				continue;
			}
			img.set(x, y, pick(p, v, x, y));
		}
	}
}

// Hanging vine strand with alternating little leaves.
function vine(img, x, y, len, seed, o = {}) {
	const r = rng(seed);
	let cx = x;
	for (let i = 0; i < len; i++) {
		cx += Math.sin((i + seed * 3) * 0.3) * (o.sway ?? 0.3);
		const yy = y + i;
		img.set(cx, yy, pick(L.moss, 0.22 + r() * 0.22, cx, yy));
		if (i % 3 === 1) {
			const side = i % 6 === 1 ? 1 : -1;
			img.set(cx + side, yy, pick(L.leaf, 0.5 + r() * 0.35, cx + side, yy));
			if (r() < 0.45) img.set(cx + side * 2, yy - 1, pick(L.leaf, 0.7, cx, yy));
		}
	}
	img.set(cx, y + len, pick(L.leaf, 0.65, cx, y + len));
	img.set(cx - 1, y + len - 1, pick(L.leaf, 0.5, cx, y + len));
}

// A fern: fronds fanning upward from (fx, fy), outer fronds arching over, pinnae on both sides.
function fern(img, fx, fy, len, seed, p, o = {}) {
	const fr = rng(seed);
	const n = o.fronds ?? 5;
	const spread = o.spread ?? 2.3;
	for (let s = 0; s < n; s++) {
		const k = n > 1 ? s / (n - 1) - 0.5 : 0;
		const base = -Math.PI / 2 + k * spread + (fr() - 0.5) * 0.25;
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
	img.set(x, y, c);
	img.set(x - 1, y, c);
	img.set(x + 1, y, c);
	img.set(x, y - 1, c);
	img.set(x, y, hex("#FFE58A"));
}

function mossRock(img, x, y, rx, ry, seed) {
	img.shade(x - rx - 1, y - ry - 1, x + rx + 1, y + ry, (px, py) => {
		const dx = (px + 0.5 - x) / rx;
		const dy = (py + 0.5 - y) / ry;
		const d = dx * dx + dy * dy;
		if (d > 1 || dy > 0.55) return null;
		const v = 0.66 - dx * 0.22 - dy * 0.38 - d * 0.18 + (hash2(px, py, seed) - 0.5) * 0.16;
		if (dy < -0.2 + (noise(px, 0, 3, 0, seed) - 0.5) * 0.7) return pick(L.moss, v + 0.05, px, py);
		return pick(L.stone, v, px, py);
	});
}

function mushroom(img, x, y, s) {
	x = Math.round(x);
	y = Math.round(y);
	const sh = Math.max(2, Math.round(s * 0.85));
	const sw = s >= 4 ? 3 : 2;
	for (let j = 0; j < sh; j++)
		for (let i = 0; i < sw; i++) img.set(x - Math.floor(sw / 2) + i, y - j, pick(L.stem, 0.8 - i * 0.28 - (j === sh - 1 ? 0.25 : 0), x + i, y - j));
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
	const white = hex("#FFF8EE");
	img.set(x - Math.round(cw * 0.45), cy - Math.round(ch * 0.45), white);
	img.set(x + Math.round(cw * 0.3), cy - Math.round(ch * 0.7), white);
	if (s >= 3) {
		img.set(x + Math.round(cw * 0.62), cy - Math.round(ch * 0.25), white);
		img.set(x - Math.round(cw * 0.05), cy - Math.round(ch * 0.85), white);
		img.set(x - Math.round(cw * 0.75), cy - 1, white);
	}
	if (s >= 4) img.set(x - Math.round(cw * 0.45) + 1, cy - Math.round(ch * 0.45), white);
}

// ---------- the glade: meadow, seam, arch, pond, log, mushrooms ----------
function glade() {
	const { w, h, GL } = POND;
	const img = new Img(w, h);
	const r = rng(7070);
	const pcx = 196;
	const pcy = GL + 50;
	const prx = 118;
	const pry = 30;
	const inPond = (x, y, pad = 1) => ((x - pcx) / prx) ** 2 + ((y - pcy) / pry) ** 2 < pad;

	// Undergrowth behind the clearing: dark, varied bush silhouettes and fern fronds.
	for (let i = 0; i < 34; i++) blob(img, r() * w, GL - 5 + r() * 7, 6 + r() * 9, L.bush, { seed: 900 + i, range: 0.75, lobes: 10, bump: 0.32 });
	for (let i = 0; i < 16; i++) fern(img, 6 + r() * (w - 12), GL + 1, 11 + r() * 9, 300 + i, L.bush, { tone: 0.15, leaf: 4 });
	for (let i = 0; i < 22; i++) blob(img, r() * w, GL - 1 + r() * 4, 4 + r() * 6, L.bush, { seed: 950 + i, range: 0.85, base: 0.1, lobes: 9, bump: 0.3 });

	// Meadow, with an uneven top edge (never a ruled line).
	const top = [];
	for (let x = 0; x < w; x++) top[x] = GL + Math.round((noise(x, 0, 13, 0, 71) - 0.5) * 6 + (noise(x, 0, 4, 0, 72) - 0.5) * 3);
	for (let x = 0; x < w; x++)
		for (let y = top[x]; y < h; y++) {
			const depth = (y - GL) / (h - GL);
			let v = 0.3 + depth * 0.34 + (noise(x, y, 7, 0, 5) - 0.5) * 0.4 + (noise(x, y, 2.5, 0, 6) - 0.5) * 0.18;
			const sun = noise(x * 0.8, y * 1.6, 22, 0, 77);
			if (sun > 0.58) v += (sun - 0.58) * 1.1;
			v -= 0.3 * clamp(1 - (y - top[x]) / 8, 0, 1);
			const stroke = hash2(x, Math.floor(y / 2), 78);
			if (stroke > 0.86) v += 0.16;
			else if (stroke < 0.07) v -= 0.16;
			img.set(x, y, pick(L.grass, v, x, y));
		}
	// Jagged blades along that edge.
	for (let x = 0; x < w; x++) {
		if (hash2(x, 1, 79) < 0.3) continue;
		const bh = 1 + Math.floor(hash2(x, 2, 79) * 5 * (0.4 + noise(x, 0, 6, 0, 80)));
		const lean = hash2(x, 3, 79) < 0.5 ? -0.3 : 0.3;
		for (let j = 1; j <= bh; j++) img.set(x + lean * j, top[x] - j, pick(L.grass, 0.35 + (j / bh) * 0.35, x, top[x] - j));
	}
	// The seam: bushes spilling into the meadow, mossy rocks, ferns and bright tufts in front.
	for (let i = 0; i < 16; i++) {
		const x = r() * w;
		blob(img, x, GL + 1 + r() * 4, 4 + r() * 5, L.bush, { seed: 1200 + i, range: 0.8, base: 0.18, lobes: 9, bump: 0.3, flatBottom: 0.55 });
	}
	for (let i = 0; i < 9; i++) mossRock(img, 8 + r() * (w - 16), GL + 5 + r() * 5, 3 + r() * 3, 2 + r() * 1.5, 1300 + i);
	for (let i = 0; i < 14; i++) fern(img, 4 + r() * (w - 8), GL + 7 + r() * 4, 7 + r() * 6, 1400 + i, L.fern, { tone: -0.05 });
	for (let i = 0; i < 70; i++) tuft(img, r() * w, GL + 4 + r() * 9, 3 + r() * 4, 1500 + i, 0.12);

	// ----- Sculpted stone archway, right of the lobby buttons -----
	const ax = 288;
	const base = GL + 12; // pillar feet
	const sy = base - 36; // spring line (top of the caps)
	const R1 = 15; // intrados
	const R2 = 27; // extrados
	const pillars = [
		[ax - R2, ax - R1],
		[ax + R1 + 1, ax + R2 + 1],
	];
	// Pillars of staggered blocks, lit from the left.
	for (const [p0, p1] of pillars) {
		const pw = p1 - p0;
		for (let y = sy + 2; y < base; y++) {
			const course = Math.floor((base - 1 - y) / 6);
			const cy = (base - 1 - y) % 6;
			const split = p0 + (course % 2 ? 4 : 8);
			for (let x = p0; x < p1; x++) {
				const u = (x - p0 + 0.5) / pw;
				const block = x < split ? 0 : 1;
				let v = 0.62 + (0.5 - u) * 0.42 + (hash2(course, block, 33 + p0) - 0.5) * 0.22;
				v += (noise(x, y, 2.5, 0, 34) - 0.5) * 0.22;
				if (cy === 5) v += 0.14; // block top bevel
				if (cy === 1) v -= 0.08;
				if (cy === 0 || x === split) v = 0.06; // mortar joints
				if (u > 0.88) v -= 0.18;
				if (hash2(x, y, 35) > 0.95) v -= 0.25; // chips
				img.set(x, y, pick(L.stone, v, x, y));
			}
		}
		// Stepped cap: a broad slab over a narrower collar.
		for (let y = sy - 3; y <= sy + 1; y++) {
			const wide = y <= sy - 1;
			const x0 = p0 - (wide ? 3 : 1);
			const x1 = p1 + (wide ? 3 : 1);
			for (let x = x0; x < x1; x++) {
				const u = (x - x0 + 0.5) / (x1 - x0);
				let v = 0.72 + (0.5 - u) * 0.3 + (noise(x, y, 2, 0, 36) - 0.5) * 0.15;
				if (y === sy - 3) v += 0.16;
				if (y === sy - 1 || y === sy + 1) v -= 0.3;
				img.set(x, y, pick(L.stone, v, x, y));
			}
		}
	}
	// Arch ring of voussoirs with a proud keystone.
	const cx = ax + 0.5;
	const cyA = sy - 3;
	img.shade(ax - R2 - 4, cyA - R2 - 5, ax + R2 + 4, cyA, (x, y) => {
		const dx = x + 0.5 - cx;
		const dy = y + 0.5 - cyA;
		if (dy > 0) return null;
		const d = Math.hypot(dx, dy);
		const ang = Math.atan2(dy, dx); // -PI .. 0
		const key = Math.abs(ang + Math.PI / 2) < 0.16;
		const outer = key ? R2 + 3 : R2;
		const inner = key ? R1 - 1 : R1;
		if (d < inner || d > outer) return null;
		const seg = ((ang + Math.PI) / Math.PI) * 9; // 9 voussoirs
		const joint = Math.abs(seg - Math.round(seg)) * (Math.PI / 9) * d < 0.6 && !key;
		const keyEdge = key && Math.abs(Math.abs(ang + Math.PI / 2) - 0.16) * d < 0.7;
		let v = 0.6 + (-dx / d) * 0.18 + (-dy / d) * 0.12 + (hash2(Math.floor(seg), 1, 37) - 0.5) * 0.22;
		v += (noise(x, y, 2.5, 0, 38) - 0.5) * 0.2;
		if (d > outer - 1.2) v += 0.12;
		if (d < inner + 1) v -= 0.22;
		if (key) v += 0.1;
		if (joint || keyEdge) v = 0.06;
		const mossy = noise(x, y, 4, 0, 39) > 0.6 - (-dy / R2) * 0.18;
		if (mossy && d > (R1 + R2) / 2 - 2) return pick(L.moss, v + 0.05, x, y);
		return pick(L.stone, v, x, y);
	});
	// Moss clumps over the crown and shoulders, streaks running down the pillar faces.
	for (let i = 0; i < 15; i++) {
		const a = -Math.PI + 0.25 + (i / 14) * (Math.PI - 0.5) + (r() - 0.5) * 0.15;
		const rr = R2 + 1 + r() * 2;
		blob(img, cx + Math.cos(a) * rr, cyA + Math.sin(a) * rr, 2.5 + r() * 2.5, L.moss, { seed: 1600 + i, lobes: 7, bump: 0.35, base: 0.05 });
	}
	for (const [p0, p1] of pillars)
		for (let x = p0; x < p1; x++) {
			const run = Math.floor(noise(x, 0, 2.5, 0, 41) * 22) - 4;
			for (let y = sy + 2; y < sy + 2 + run; y++) if (hash2(x, y, 42) > 0.25) img.set(x, y, pick(L.moss, 0.55 - (y - sy) * 0.02, x, y));
		}
	// Vines draping inside the opening and over the outside.
	for (let k = 0; k < 9; k++) {
		const a = -Math.PI + 0.35 + (k / 8) * (Math.PI - 0.7);
		const vx = cx + Math.cos(a) * (R1 + 0.5);
		const vy = cyA + Math.sin(a) * (R1 + 0.5);
		vine(img, vx, vy, Math.min(base - vy - 4, 8 + ((k * 7) % 5) * 5 + r() * 6), 1700 + k);
	}
	for (const [vx, len, sd] of [[ax - R2 - 1, 22, 1720], [ax + R2 + 1, 28, 1721], [ax - 20, 10, 1722], [ax + 22, 12, 1723]])
		vine(img, vx, cyA - Math.sqrt(Math.max(0, R2 * R2 - (vx - cx) ** 2)) + 1, len, sd);
	// Two-tier stepped base.
	for (const [y0, y1, half] of [[base, base + 3, 32], [base + 3, base + 7, 38]])
		for (let y = y0; y < y1; y++)
			for (let x = ax - half; x <= ax + half; x++) {
				let v = 0.62 + ((ax - x) / half) * 0.12 + (noise(x, y, 2.5, 0, 43) - 0.5) * 0.2;
				if (y === y0) v += 0.18;
				if (y === y1 - 1) v -= 0.2;
				if ((x - ax + 64 + (y0 === base ? 0 : 5)) % 11 === 0 && y > y0) v = 0.08;
				if (x === ax - half || x === ax + half) v -= 0.2;
				img.set(x, y, pick(L.stone, v, x, y));
			}
	for (let x = ax - 38; x <= ax + 38; x++) if (noise(x, 0, 3, 0, 44) > 0.55) img.set(x, base + 3, pick(L.moss, 0.6, x, base + 3));
	// Ferns and flowers tucked around the base.
	fern(img, ax - 40, base + 8, 13, 1801, L.fern);
	fern(img, ax + 41, base + 8, 14, 1802, L.fern);
	fern(img, ax - 31, base + 9, 9, 1803, L.fern, { tone: 0.08 });
	fern(img, ax + 32, base + 9, 9, 1804, L.fern, { tone: 0.08 });
	for (const [fx, fy, col] of [[ax - 35, base + 2, "#F49AC8"], [ax - 44, base + 4, "#FFFFFF"], [ax + 36, base + 1, "#FFE36E"], [ax + 45, base + 4, "#F49AC8"], [ax - 26, base + 5, "#C7A6FF"], [ax + 28, base + 6, "#FFFFFF"]])
		flower(img, fx, fy, col);

	// ----- Pond -----
	img.shade(pcx - prx - 6, pcy - pry - 6, pcx + prx + 6, pcy + pry + 6, (x, y) => {
		const dx = (x + 0.5 - pcx) / prx;
		const dy = (y + 0.5 - pcy) / pry;
		const wob = 1 + (noise(x, y, 9, 0, 12) - 0.5) * 0.12;
		const d = Math.sqrt(dx * dx + dy * dy) / wob;
		if (d > 1.07) return null;
		if (d > 1.0) return pick(pal("#2A2214", "#3D3220", "#54452C"), 0.3 + (dy < 0 ? 0.3 : 0), x, y);
		let v = 0.86 - d * 0.58 + (dy < -0.4 ? 0.1 : 0);
		if (dy < -0.55 && d > 0.88) v -= 0.25; // bank shadow on the far edge
		if (noise(x, y * 3, 6, 0, 14) > 0.7 && y % 3 === 0) v += 0.3;
		return pick(L.water, v, x, y);
	});
	for (let x = pcx - prx; x < pcx + prx; x++) {
		const dx = (x - pcx) / prx;
		const t = Math.round(pcy - pry * Math.sqrt(Math.max(0, 1 - dx * dx)));
		if (hash2(x, 1, 8) > 0.4) img.rect(x, t - 1, 1, 2 + Math.floor(hash2(x, 2, 8) * 3), pick(L.grass, 0.72, x, t));
	}
	// Rim stones.
	for (let i = 0; i < 16; i++) {
		const a = -Math.PI * 0.95 + r() * Math.PI * 1.9;
		if (Math.sin(a) > 0.6) continue;
		mossRock(img, pcx + Math.cos(a) * prx * 1.01, pcy + Math.sin(a) * pry * 1.03, 2.5 + r() * 2.5, 1.6 + r(), 1900 + i);
	}
	// Reeds at both ends of the pond.
	for (const [rx0, n] of [[pcx - prx + 6, 5], [pcx + prx - 14, 6]])
		for (let i = 0; i < n; i++) {
			const x = rx0 + i * 2 + Math.round(r() * 2);
			const y = pcy - 4 + Math.round(r() * 8);
			const hh = 9 + Math.floor(r() * 8);
			for (let j = 0; j < hh; j++) img.set(x + (j > hh * 0.6 ? 1 : 0), y - j, pick(L.fern, 0.35 + j / hh * 0.4, x, y - j));
			if (i % 2 === 0) img.rect(x + 1, y - hh - 1, 2, 4, hex("#6B3F1F"));
		}
	// Lily pads and blossoms.
	for (let i = 0; i < 13; i++) {
		const lx = pcx - 95 + r() * 190;
		const ly = pcy - 18 + r() * 34;
		if (!inPond(lx, ly, 0.8)) continue;
		img.ellipse(lx, ly, 6, 2.6, L.grass[2]);
		img.ellipse(lx - 0.5, ly - 0.6, 4.5, 1.6, L.grass[4]);
		img.rect(Math.round(lx), Math.round(ly) - 1, 3, 1, L.water[2]);
		if (i % 3 === 0) {
			img.rect(Math.round(lx) - 1, Math.round(ly) - 3, 3, 2, hex("#F59AC2"));
			img.set(Math.round(lx), Math.round(ly) - 4, hex("#FFD3E6"));
			img.set(Math.round(lx), Math.round(ly) - 3, hex("#FFE08A"));
		}
	}
	for (const [sx, sy2] of [[160, pcy + 8], [182, pcy + 16], [232, pcy - 2], [258, pcy + 12]]) mossRock(img, sx, sy2, 6.5, 3, 2000 + sx);

	// ----- Fallen log on the left bank -----
	const lx0 = 48;
	const lx1 = 130;
	const lr = 12;
	const yc = (x) => GL + 34 - (x - lx0) * 0.06;
	img.ellipse((lx0 + lx1) / 2, yc((lx0 + lx1) / 2) + lr - 1, (lx1 - lx0) / 2 + 6, 4, L.grass[0]); // contact shadow
	for (let x = lx0; x <= lx1; x++) {
		const c = yc(x);
		const mossT = 3 + noise(x, 0, 6, 0, 82) * 5 + (hash2(x, 0, 84) > 0.86 ? 3 : 0);
		for (let y = Math.floor(c - lr); y <= c + lr; y++) {
			// Splintered left end.
			if (x - lx0 < Math.floor(hash2(0, y, 85) * 5)) continue;
			const s = (y + 0.5 - (c - lr)) / (2 * lr);
			let v = 0.82 - s * 0.72;
			const g = s * 8 + (noise(x, 0, 12, 0, 81) - 0.5) * 1.6;
			if (g - Math.floor(g) < 0.2) v -= 0.38; // grooves along the length
			else if (g - Math.floor(g) > 0.8) v += 0.1;
			if (x % 13 === Math.floor(hash2(Math.floor(g), 0, 83) * 13) && hash2(x, Math.floor(g), 86) > 0.4) v -= 0.3; // plate breaks
			v += (hash2(x, y, 87) - 0.5) * 0.12;
			if (x - lx0 < 6) v += 0.18; // fresh wood at the broken end
			if (y < c - lr + mossT) img.set(x, y, pick(L.moss, 0.85 - (y - (c - lr)) * 0.09 + (noise(x, y, 3, 0, 88) - 0.5) * 0.3, x, y));
			else img.set(x, y, pick(x - lx0 < 4 ? L.wood : L.bark, v, x, y));
		}
		// Moss lumps above the silhouette.
		if (noise(x, 0, 4, 0, 89) > 0.55) img.set(x, Math.floor(c - lr) - 1, pick(L.moss, 0.75, x, c));
	}
	// Broken branch stub rising from the top.
	tube(img, [[86, yc(86) - lr + 3], [84, yc(86) - lr - 4], [80, yc(86) - lr - 9], [77, yc(86) - lr - 14]], 2.6, 1.3, L.bark, { tone: 0.1, moss: 91 });
	for (const [dx, dy] of [[0, 0], [1, -1], [-1, 1], [1, 1]]) img.set(77 + dx, yc(86) - lr - 15 + dy, L.wood[3]);
	// Hollow end: bark rim, growth rings, dark cavity.
	const ex = lx1;
	const ey = yc(lx1);
	img.ellipse(ex, ey, 5.5, lr + 0.5, L.bark[2]);
	img.ellipse(ex + 0.3, ey, 4.6, lr - 0.8, L.wood[3]);
	img.ellipse(ex + 0.3, ey, 3.9, lr - 2.4, L.wood[1]);
	img.ellipse(ex + 0.3, ey, 3.3, lr - 3.6, L.wood[2]);
	img.ellipse(ex + 0.5, ey, 2.6, lr - 5, hex("#24150C"));
	img.ellipse(ex + 0.8, ey + 0.5, 1.8, lr - 6.5, hex("#0E0805"));
	for (let y = Math.floor(ey - lr); y < ey - lr + 4; y++) for (let x = ex - 4; x <= ex + 3; x++) if (img.alpha(x, y) && noise(x, y, 2, 0, 92) > 0.45) img.set(x, y, pick(L.moss, 0.7, x, y));
	// Mushrooms: two on the log, two in the grass beside it.
	mushroom(img, 96, yc(96) - lr + 1, 4);
	mushroom(img, 116, yc(116) - lr + 2, 3);
	mushroom(img, 142, GL + 21, 4);
	mushroom(img, 150, GL + 20, 3);
	tuft(img, 146, GL + 22, 3, 2301, 0.1);

	// Meadow tufts and flowers away from the water.
	for (let i = 0; i < 150; i++) {
		const x = Math.floor(r() * w);
		const y = Math.floor(GL + 14 + r() * (h - GL - 16));
		if (inPond(x, y, 1.2)) continue;
		if (x > lx0 - 4 && x < lx1 + 6 && y > yc(x) - lr - 2 && y < yc(x) + lr + 2) continue;
		tuft(img, x, y, 2 + r() * 3, 2100 + i, 0.15);
		if (i % 8 === 0) img.set(x, y - 4, hex(i % 3 === 0 ? "#FFE36E" : i % 3 === 1 ? "#F49AC8" : "#FFFFFF"));
	}
	// Foreground ferns in the bottom corners.
	fern(img, 10, h - 1, 34, 2201, L.fern, { tone: -0.1, leaf: 5, fronds: 6 });
	fern(img, w - 10, h - 1, 34, 2202, L.fern, { tone: -0.1, leaf: 5, fronds: 6 });
	fern(img, 40, h + 2, 26, 2203, L.fern, { tone: 0, leaf: 4 });
	fern(img, w - 42, h + 2, 26, 2204, L.fern, { tone: 0, leaf: 4 });
	return img;
}

// ---------- ancient framing trees ----------
const TRUNK = 54;
function coarseBark(i, y, u, seed) {
	let v = 0.16 + Math.max(0, 1 - Math.abs(u - 0.66) * 2.2) * 0.64;
	if (u > 0.93) v -= 0.22;
	if (u < 0.07) v -= 0.08;
	const wander = (noise(0, y, 23, 0, seed + 3) - 0.5) * 4;
	const f = noise(i + wander, y / 9, 2.6, 0, seed);
	if (f < 0.32) v -= 0.42;
	else if (f < 0.4) v -= 0.16;
	else if (f > 0.72) v += 0.12;
	if (y % 11 === 0 && hash2(Math.floor((i + wander) / 3), Math.floor(y / 11), seed + 5) > 0.8) v -= 0.3;
	return v + (hash2(i, y, seed + 7) - 0.5) * 0.12;
}
function barkMoss(i, y, u, seed) {
	if (u > 0.58 || u < 0.08) return false;
	return noise(i, y / 15, 3.2, 0, seed + 11) > 0.71 || noise(i, y, 5, 0, seed + 13) > 0.82;
}
function barkShaft(w, h) {
	const img = new Img(w, h);
	for (let y = 0; y < h; y++)
		for (let i = 0; i < TRUNK; i++) {
			const u = (i + 0.5) / TRUNK;
			const v = coarseBark(i, y, u, 515);
			img.set(i, y, barkMoss(i, y, u, 515) ? pick(L.moss, v + 0.04, i, y) : pick(L.bark, v, i, y));
		}
	vine(img, TRUNK + 1, 0, h - 2, 61, { sway: 0.25 });
	vine(img, TRUNK - 18, 40, 70, 62, { sway: 0.2 });
	return img;
}
function gnarlRoot(w, h, shaftH) {
	const img = new Img(w, h);
	// Trunk flaring into the soil.
	for (let y = 0; y < h; y++) {
		const t = y / h;
		const tw = Math.round(TRUNK + Math.pow(t, 2.2) * 24);
		for (let i = 0; i < tw; i++) {
			const u = (i + 0.5) / tw;
			const v = coarseBark(i, shaftH + y, u, 515);
			img.set(i, y, barkMoss(i, shaftH + y, u, 515) ? pick(L.moss, v + 0.04, i, y) : pick(L.bark, v, i, y));
		}
	}
	// Mossy soil the roots grip.
	for (let x = 0; x < w; x++) {
		const top = Math.round(h - 3 - (1 - x / w) * 9 + (noise(x, 0, 7, 0, 91) - 0.5) * 4);
		for (let y = top; y < h; y++) {
			const m = y < top + 2 + noise(x, y, 4, 0, 93) * 2;
			img.set(x, y, m ? pick(L.moss, 0.5 - (y - top) * 0.1, x, y) : pick(L.bark, 0.15 + noise(x, y, 3, 0, 95) * 0.25, x, y));
		}
	}
	// Twisting roots, back to front.
	const roots = [
		{ pts: [[52, 58], [70, 74], [86, 96], [126, 104]], r0: 7, r1: 1.5, seed: 1 },
		{ pts: [[46, 70], [62, 92], [92, 104], [148, 108]], r0: 8, r1: 1.6, seed: 2 },
		{ pts: [[58, 90], [74, 98], [94, 108], [116, 112]], r0: 6, r1: 1.6, seed: 3 },
		{ pts: [[26, 92], [38, 104], [54, 108], [74, 113]], r0: 7, r1: 2, seed: 4 },
	];
	for (const rt of roots) tube(img, rt.pts, rt.r0, rt.r1, L.bark, { twist: 10, grain: 96 + rt.seed, moss: 97 + rt.seed, tone: 0.05 });
	// Small rootlets diving into the soil from each root.
	for (const [x, y, sd] of [[104, 104, 1], [128, 107, 2], [86, 108, 3], [66, 111, 4]])
		tube(img, [[x, y], [x + 2, y + 2], [x + 3, y + 4], [x + 5, y + 6]], 1.6, 0.8, L.bark, { tone: -0.05, grain: sd });
	fern(img, 112, h - 3, 12, 98, L.fern, { tone: -0.05 });
	return img;
}
// An overhanging bough with layered leaves and hanging vines, growing from the trunk at the left.
function bough(w, h) {
	const img = new Img(w, h);
	const r = rng(733);
	const limb = [[-6, 70], [40, 56], [104, 52], [w + 2, 70]];
	// Dark back foliage mass toward the trunk and the top edge.
	for (let i = 0; i < 18; i++) {
		const x = r() * w * 0.95;
		const y = r() * h * 0.42 + (x / w) * 10;
		blob(img, x, y, 10 + r() * 12, L.leaf, { seed: 800 + i, lobes: 9, bump: 0.26, range: 0.55, lx: 0.45, ly: -0.85 });
	}
	tube(img, limb, 7, 3, L.bark, { twist: 9, grain: 735, moss: 736, tone: 0.05 });
	tube(img, [[70, 54], [84, 42], [96, 34], [110, 30]], 3, 1.2, L.bark, { grain: 737 });
	tube(img, [[120, 56], [132, 64], [146, 74], [158, 80]], 2.6, 1, L.bark, { grain: 738 });
	// Lit foliage clumps above and around the limb.
	for (let i = 0; i < 24; i++) {
		const p = bez(limb, 0.08 + r() * 0.9);
		blob(img, p[0] + (r() - 0.5) * 16, p[1] - 8 - r() * 22, 6 + r() * 9, L.leaf, { seed: 900 + i, lobes: 9, bump: 0.26, range: 0.9, base: 0.06, lx: 0.4, ly: -0.9 });
	}
	for (let i = 0; i < 14; i++) {
		const p = bez(limb, 0.1 + r() * 0.85);
		blob(img, p[0] + (r() - 0.5) * 10, p[1] + 3 + r() * 9, 5 + r() * 6, L.leaf, { seed: 950 + i, lobes: 8, bump: 0.3, range: 0.7, base: 0.02 });
	}
	for (let k = 0; k < 12; k++) {
		const p = bez(limb, 0.15 + (k / 11) * 0.8 + (r() - 0.5) * 0.04);
		const len = Math.min(h - p[1] - 2, 10 + r() * 30);
		vine(img, p[0], p[1] + 3, len, 1000 + k);
	}
	return img;
}

// ---------- background forest: varied trunks with branches and foliage (tileable) ----------
function bgTree(img, x0, tw, p, leafP, seed, o) {
	const r = rng(seed);
	const tone = o.tone;
	for (let y = 0; y < img.h; y++) {
		const flare = Math.max(0, (y - (img.h - 12)) / 12) * Math.max(1, tw * 0.22);
		const left = x0 - Math.round(flare);
		const width = tw + Math.round(flare * 2);
		for (let i = 0; i < width; i++) {
			const u = (i + 0.5) / width;
			let v = 0.76 - Math.pow(Math.abs(u - 0.35) * 1.6, 1.5) + tone;
			if (u > 0.86) v -= 0.14;
			if (tw >= 6) {
				const f = noise(i * (tw > 12 ? 1 : 1.6), y / 7, 2.2, 0, seed);
				if (f < 0.3) v -= 0.24;
				else if (f > 0.74) v += 0.08;
			}
			if (o.mossy && u < 0.5 && noise(i, y / 10, 4, 0, seed + 3) > 0.68) {
				img.set(left + i, y, pick(P.moss, v + 0.08 - tone * 0.5, left + i, y));
				continue;
			}
			img.set(left + i, y, pick(p, v, left + i, y));
		}
	}
	// Spreading branches ending in layered foliage.
	for (const b of o.branches) {
		const dir = b.dir;
		const sx = x0 + (dir > 0 ? tw - 1 : 0);
		const len = b.len;
		const th = b.th;
		const pts = [[sx, b.y], [sx + dir * len * 0.35, b.y - len * 0.1], [sx + dir * len * 0.7, b.y - len * 0.35], [sx + dir * len, b.y - len * 0.55]];
		tube(img, pts, th, Math.max(0.8, th * 0.35), p, { tone: tone - 0.05, grain: seed + b.y });
		const mid = bez(pts, 0.55);
		tube(img, [mid, [mid[0] + dir * len * 0.1, mid[1] - len * 0.2], [mid[0] + dir * len * 0.15, mid[1] - len * 0.35], [mid[0] + dir * len * 0.12, mid[1] - len * 0.5]], th * 0.55, 0.7, p, { tone: tone - 0.05 });
		const tip = pts[3];
		const fs = b.leaf;
		const clumps = [
			[tip[0], tip[1] - fs * 0.2, fs, -0.05],
			[tip[0] - dir * fs * 0.8, tip[1] + fs * 0.15, fs * 0.8, -0.1],
			[mid[0] + dir * len * 0.12, mid[1] - len * 0.5, fs * 0.75, 0],
			[tip[0] + dir * fs * 0.5, tip[1] - fs * 0.7, fs * 0.65, 0.08],
		];
		for (const [cx, cy, rr, bs] of clumps) blob(img, cx, cy, rr, leafP, { seed: Math.floor(cx * 13 + cy), lobes: 8, bump: 0.28, squash: 0.75, range: 0.85, base: bs + tone * 0.6 });
		r();
	}
}
function bgForest(w, h, p, leafP, specs, seed, mossy) {
	const img = new Img(w, h, true);
	const sorted = [...specs].sort((a, b) => b.depth - a.depth);
	for (const [n, s] of sorted.entries()) bgTree(img, s.x, s.w, p, leafP, seed + n * 17, { tone: s.depth * 0.24, mossy: mossy && s.depth < 0.5, branches: s.branches || [] });
	return img;
}
function farTrees() {
	return bgForest(160, 150, P.farTrunk, P.farLeaf, [
		{ x: 4, w: 4, depth: 0.9, branches: [{ y: 70, dir: 1, len: 10, th: 1.2, leaf: 5 }] },
		{ x: 20, w: 9, depth: 0.45, branches: [{ y: 96, dir: -1, len: 14, th: 2, leaf: 7 }, { y: 58, dir: 1, len: 12, th: 1.6, leaf: 6 }] },
		{ x: 40, w: 3, depth: 1 },
		{ x: 54, w: 6, depth: 0.7, branches: [{ y: 80, dir: 1, len: 12, th: 1.5, leaf: 6 }] },
		{ x: 74, w: 11, depth: 0.3, branches: [{ y: 104, dir: 1, len: 16, th: 2.2, leaf: 8 }, { y: 66, dir: -1, len: 13, th: 1.8, leaf: 7 }] },
		{ x: 97, w: 4, depth: 0.95 },
		{ x: 110, w: 7, depth: 0.6, branches: [{ y: 88, dir: -1, len: 11, th: 1.5, leaf: 6 }] },
		{ x: 128, w: 5, depth: 0.8, branches: [{ y: 62, dir: 1, len: 10, th: 1.2, leaf: 5 }] },
		{ x: 143, w: 8, depth: 0.5, branches: [{ y: 100, dir: 1, len: 13, th: 1.8, leaf: 7 }] },
	], 2101, false);
}
function midTrees() {
	return bgForest(200, 250, P.midTrunk, P.midLeaf, [
		{ x: 6, w: 12, depth: 0.55, branches: [{ y: 186, dir: 1, len: 22, th: 3, leaf: 10 }, { y: 120, dir: -1, len: 18, th: 2.5, leaf: 9 }] },
		{ x: 46, w: 26, depth: 0.1, branches: [{ y: 176, dir: -1, len: 30, th: 4.5, leaf: 13 }, { y: 206, dir: 1, len: 26, th: 4, leaf: 12 }, { y: 96, dir: 1, len: 24, th: 3.5, leaf: 11 }] },
		{ x: 96, w: 8, depth: 0.75, branches: [{ y: 196, dir: 1, len: 16, th: 2.2, leaf: 8 }] },
		{ x: 124, w: 17, depth: 0.35, branches: [{ y: 168, dir: 1, len: 26, th: 3.5, leaf: 11 }, { y: 140, dir: -1, len: 20, th: 3, leaf: 9 }] },
		{ x: 168, w: 10, depth: 0.65, branches: [{ y: 202, dir: -1, len: 18, th: 2.5, leaf: 9 }, { y: 110, dir: 1, len: 16, th: 2.2, leaf: 8 }] },
	], 2201, true);
}

// ---------- atmosphere ----------
// Quantised, dithered alpha so soft light still reads as pixel art.
function ditherAlpha(a, x, y, levels = 8) {
	const t = BAYER[((y % 4) + 4) % 4][((x % 4) + 4) % 4];
	return Math.floor(clamp(a, 0, 1) * levels + t) / levels;
}
// Warm emerald-gold haze that softens the trees behind the pet (centre) and leaves the edges crisp.
function mist(w, h) {
	const img = new Img(w, h);
	const gold = hex("#F4E3A2");
	const jade = hex("#BFE6C4");
	for (let y = 0; y < h; y++)
		for (let x = 0; x < w; x++) {
			const dx = (x + 0.5 - w / 2) / (w * 0.3);
			const t = y / h;
			const gx = Math.exp(-dx * dx);
			const gy = Math.pow(clamp(t / 0.75, 0, 1), 1.3) * (1 - 0.25 * clamp((t - 0.85) / 0.15, 0, 1));
			const a = ditherAlpha(0.58 * gx * gy * (0.85 + noise(x, y, 14, 0, 31) * 0.3), x, y);
			if (a <= 0) continue;
			const c = jade.map((v, k) => v + (gold[k] - v) * clamp(t * 1.2 - 0.1, 0, 1));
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
			const q = ditherAlpha(a * fade, x, y, 10);
			if (q > 0) img.set(x, y, cream, Math.round(q * 255));
		}
	return img;
}

module.exports = { L, glade, barkShaft, gnarlRoot, bough, farTrees, midTrees, mist, sunbeams, TRUNK };
