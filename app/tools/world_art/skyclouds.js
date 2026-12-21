// Painters for the climb from the Sunlit Windmill & Waterfall Valley up to the sunset mountains
// (~650 m - 1,150 m). They replace the old full-screen cloud deck with a gradual build-up:
//   wisp     - small, light cumulus wisps high in the valley sky (the first few clouds)
//   cumulus  - medium multi-lump 16-bit cumulus (cream-gold sunlit tops, lavender-slate undersides)
//   ribbon   - a thin, horizontally tiling cloud ribbon (~20 - 24% of the screen) under the mountains.
// Every one of them has a fluffy, multi-puff scalloped underside (scallop / paintPuffs): no flat bottoms.
//              Its opaque core is the seam where the valley below hands over to the sunset world above.
// Everything is lit from the upper left like the valley. The clouds reuse the sunset painter's cel-shaded
// cumulus masses, so they match the mountain zone's cloud sea.
"use strict";
const { Img, pal, rng, clamp, pick, noise } = require("./raster");
const { mass } = require("./sunset");

// Lavender-slate underside -> pale lilac -> warm cream -> gold-cream sunlit rim.
const SKY = pal("#5F5D8E", "#77739F", "#908AB4", "#AAA2C6", "#C6BAD4", "#DECFDA", "#F0DFD8", "#F9E8D2", "#FFEFC8", "#FFF6E0");
const LIGHT = [-0.6, -0.8];

function bounds(img) {
	let x0 = img.w, y0 = img.h, x1 = -1, y1 = -1;
	for (let y = 0; y < img.h; y++)
		for (let x = 0; x < img.w; x++)
			if (img.alpha(x, y)) {
				x0 = Math.min(x0, x), x1 = Math.max(x1, x), y0 = Math.min(y0, y), y1 = Math.max(y1, y);
			}
	return { x0, y0, x1, y1 };
}
// Crop to the painted pixels plus a 1 px margin, so a sprite's bottom edge is its cloud's base.
function trim(img) {
	const b = bounds(img);
	const out = new Img(b.x1 - b.x0 + 3, b.y1 - b.y0 + 3);
	for (let y = b.y0; y <= b.y1; y++) for (let x = b.x0; x <= b.x1; x++) {
		const c = img.get(x, y);
		if (c[3]) out.set(x - b.x0 + 1, y - b.y0 + 1, c);
	}
	return out;
}

// Fluffy undersides: the masses sit on a flat base, so a row of round puffs is hung beneath every
// stretch of that base (no straight horizontal cut ever shows). Each puff is a sphere lit from the upper
// left in the cloud's lavender shadow tones (cel bands, like the masses): soft light on its sun side,
// deepening toward its lower right; a faint arc crease marks its top inside the body, and where a front
// puff overlaps its neighbour a darker crease separates them, so the underside reads as separate billows.
// o: { min, max } puff radii, hang: share of a puff's radius below the base, drop: rows added below,
// dark / light: shadow tone and sun-side lift of a puff, lift: how much lighter its dome is inside the body.
function scallop(src, seed, o) {
	const r = rng(seed);
	const img = new Img(src.w, src.h + o.drop);
	img.blit(src, 0, 0);
	const bottom = bottoms(src);
	const base = Math.max(...bottom);
	// The flat stretches: every run of columns whose cloud comes down to (within 3 rows of) the base, so
	// masses that sit a row or two higher than the front one get their own hanging puffs too.
	const runs = [];
	for (let x = 0; x < src.w; x++) {
		if (bottom[x] < base - 3) continue;
		const x0 = x;
		while (x + 1 < src.w && bottom[x + 1] >= base - 3) x++;
		runs.push([x0, x]);
	}
	paintPuffs(img, src, base, runs, r, o);
	return img;
}
// Each column's lowest painted row (-1 where it is empty).
function bottoms(src) {
	const b = [];
	for (let x = 0; x < src.w; x++) {
		b[x] = -1;
		for (let y = 0; y < src.h; y++) if (src.alpha(x, y)) b[x] = y;
	}
	return b;
}
// Hang a row of shaded puffs under each run [x0, x1] of a flat base row (o.wrap: one seamless tiling row).
// A puff hangs from the lowest body row over its own width, so each one meets the body it sits under.
function paintPuffs(img, src, base, runs, r, o) {
	const bottom = bottoms(src);
	const localBase = (pf) => {
		let b = -1;
		for (let x = Math.floor(pf.x - pf.rad * 0.7); x <= pf.x + pf.rad * 0.7; x++) b = Math.max(b, bottom[((x % src.w) + src.w) % src.w]);
		return b < 0 ? base : b;
	};
	const puffs = [];
	if (o.wrap) {
		const n = Math.round(img.w / (((o.min + o.max) / 2) * 1.55));
		for (let i = 0; i < n; i++) {
			const rad = o.min + r() * (o.max - o.min);
			const x = ((i + (r() - 0.5) * 0.25) * img.w) / n;
			puffs.push({ x, rad, y: base + 1 - rad * (1 - o.hang * (i % 2 ? 0.7 + r() * 0.25 : 1 + r() * 0.25)), front: i % 2 === 0 });
		}
		runs = [];
	}
	for (const [x0, x1] of runs) {
		const span = x1 - x0 + 1;
		const list = [];
		let x = x0;
		while (x < x1) {
			const rad = Math.min(o.min + r() * (o.max - o.min), Math.max(o.min * 0.8, span / 2));
			list.push({ x: x + rad * 0.85, rad });
			x += rad * (1.45 + r() * 0.25);
		}
		// Re-space the row to fit the stretch exactly (its outer puffs stay just inside its ends).
		const first = list[0];
		const last = list[list.length - 1];
		const from = x0 + first.rad * 0.8;
		const to = x1 + 1 - last.rad * 0.8;
		list.forEach((pf, i) => {
			pf.x = list.length === 1 ? (x0 + x1 + 1) / 2 : from + ((to - from) * i) / (list.length - 1);
			// Outer puffs hang a little less, so each end curls up into the body's side.
			const end = i === 0 || i === list.length - 1;
			pf.y = localBase(pf) + 1 - pf.rad * (1 - (o.hang * (end ? 0.8 : 1) * (0.9 + r() * 0.2)));
			pf.front = i % 2 === 0;
			puffs.push(pf);
		});
	}
	const L = [-0.5, -0.55, 0.67];
	const steps = SKY.length - 1;
	const tone = (v) => SKY[clamp(Math.round(clamp(v, 0, 1) * steps), 0, steps)];
	// With wrap, a puff is drawn at its own x and one tile left and right, so the row tiles seamlessly.
	const inside = (pf, x, y) => (x + 0.5 - pf.x) ** 2 + (y + 0.5 - pf.y) ** 2 <= pf.rad * pf.rad;
	if (o.wrap) for (const pf of puffs.slice()) puffs.push({ ...pf, x: pf.x - img.w }, { ...pf, x: pf.x + img.w });
	// Back puffs first, then the front ones over them.
	for (const front of [false, true])
		for (const pf of puffs) {
			if (pf.front !== front) continue;
			for (let y = Math.floor(pf.y - pf.rad); y <= Math.ceil(pf.y + pf.rad); y++)
				for (let x = Math.floor(pf.x - pf.rad); x <= Math.ceil(pf.x + pf.rad); x++) {
					if (y < 0 || y >= img.h || x < 0 || x >= img.w || !inside(pf, x, y)) continue;
					if (o.floor !== undefined && y < o.floor) continue;
					const nx = (x + 0.5 - pf.x) / pf.rad;
					const ny = (y + 0.5 - pf.y) / pf.rad;
					const nz = Math.sqrt(Math.max(0, 1 - nx * nx - ny * ny));
					const lit = Math.max(0, nx * L[0] + ny * L[1] + nz * L[2]);
					let v = o.dark + lit * o.light;
					const rim = !inside(pf, x, y + 1) || !inside(pf, x + 1, y) || !inside(pf, x - 1, y);
					if (src.alpha(x, y)) {
						// Inside the body the puff's dome only deepens it: a curved shadow, never a ruled line.
						const c = src.get(x, y);
						let body = steps;
						let best = Infinity;
						SKY.forEach((q, i) => {
							const d = Math.abs(q[0] - c[0]) + Math.abs(q[1] - c[1]) + Math.abs(q[2] - c[2]);
							if (d < best) (best = d), (body = i);
						});
						v = Math.min(body / steps, v + o.lift);
					} else if (y <= bottom[x]) continue; // never widen the body's sides
					else if (rim && img.alpha(x, y) && front && ny < 0.6) v -= 0.12; // crease over a back puff
					else if (rim && ny > 0.2) v -= 0.06; // a firmer rounded bottom edge
					img.set(x, y, tone(v));
				}
		}
}

// Build guard: a cloud's bottom edge never runs flat for more than `max` columns (a puff's own rounded
// bottom is a few px wide; a longer straight run would read as a horizontal cut).
function scalloped(img, name, max = 9) {
	const bottom = bottoms(img);
	let run = 1;
	for (let x = 1; x < img.w; x++) {
		run = bottom[x] >= 0 && bottom[x] === bottom[x - 1] ? run + 1 : 1;
		if (run > max) throw new Error(`${name}: flat cloud bottom at x ${x - run + 1}-${x}, row ${bottom[x]}`);
	}
	return img;
}

// A small, flat wisp: one long low mass with a smaller lump riding on it.
function wisp(seed) {
	const r = rng(seed);
	const img = new Img(80, 30);
	const w = 30 + r() * 10;
	mass(img, 40, 22, w, 7 + r() * 2, SKY, seed, { light: LIGHT, tone: 0.1 });
	mass(img, 40 + (r() - 0.5) * w * 0.5, 20, w * 0.45, 6 + r() * 2, SKY, seed + 7, { light: LIGHT, tone: 0.14 });
	return scalloped(trim(scallop(img, seed + 31, { min: 3.6, max: 5.4, hang: 0.6, drop: 6, dark: 0.22, light: 0.46, lift: 0.14 })), "wisp");
}

// A medium cumulus: two or three overlapping masses (back ones first), crown off-centre.
function cumulus(w, h, seed) {
	const r = rng(seed);
	const img = new Img(Math.ceil(w * 1.4) + 20, Math.ceil(h * 1.9) + 10);
	const cx = img.w / 2;
	const base = img.h - 4;
	mass(img, cx - w * 0.22, base - 2, w * 0.55, h * 0.62, SKY, seed + 1, { light: LIGHT, tone: -0.02 });
	mass(img, cx + w * 0.24, base - 1, w * 0.5, h * 0.55, SKY, seed + 2, { light: LIGHT, tone: 0 });
	mass(img, cx + (r() - 0.5) * w * 0.12, base, w * 0.82, h, SKY, seed + 3, { light: LIGHT, tone: 0.06 });
	return scalloped(trim(scallop(img, seed + 31, { min: h * 0.26, max: h * 0.4, hang: 0.56, drop: Math.ceil(h * 0.36), dark: 0.2, light: 0.5, lift: 0.12 })), "cumulus");
}

// The thin ribbon: a row of low cumulus crowns over a solid body, and billowy lavender masses hanging
// underneath. The body rows CORE[0]..CORE[1] are opaque in every column (the valley/mountain seam sits there).
const RIBBON = { w: 400, h: 36, seamFromBottom: 18, core: [11, 26] };
function ribbon() {
	const { w, h } = RIBBON;
	const img = new Img(w, h, true);
	const r = rng(9301);
	// Two staggered rows of billows: the back row's crowns form the skyline, the front row's rounded tops
	// cover its flat bases (no ruled line), and filler lumps close any dip below the core's top.
	const row = (base, h0, h1, tone, seed) => {
		let x = r() * 14;
		while (x < w + 24) {
			const height = h0 + r() * (h1 - h0);
			const width = height * (1.9 + r() * 1.3);
			mass(img, x, base + Math.sin(x * 0.031 + seed) * 1.5, width, height, SKY, seed + Math.floor(x), { light: LIGHT, tone });
			x += width * (0.5 + r() * 0.3);
		}
	};
	row(18, 7, 13, 0.08, 9400);
	for (let pass = 0; pass < 4; pass++)
		for (let xx = 0; xx < w; xx += 3) {
			let top = 0;
			while (top < h && !img.alpha(xx, top)) top++;
			if (top > RIBBON.core[0] - 2) mass(img, xx + 2, 18, 15, 8, SKY, 9500 + xx + pass * 401, { light: LIGHT, tone: 0.06 });
		}
	row(26, 7, 10, 0.0, 9700);
	// Any pixel still empty between the skyline and the underside gets the soft deep body tone.
	for (let xx = 0; xx < w; xx++) {
		let top = 0;
		while (top < h && !img.alpha(xx, top)) top++;
		for (let y = top; y <= RIBBON.core[1]; y++)
			if (!img.alpha(xx, y)) img.set(xx, y, pick(SKY, 0.5 + (noise(xx, y, 7, w / 7, 931) - 0.5) * 0.1, xx, y));
	}
	// Billowy underside: mirrored masses hanging below the body (rounded bottoms, lavender shade).
	const under = new Img(w, 20, true);
	let u = r() * 10;
	while (u < w + 10) {
		const height = 5 + r() * 5;
		const width = height * (2 + r() * 1.4);
		mass(under, u, 18, width, height, SKY, 9600 + Math.floor(u), { light: [0.2, -0.98], tone: -0.12, underside: false });
		u += width * (0.55 + r() * 0.3);
	}
	for (let y = 0; y < 20; y++)
		for (let xx = 0; xx < w; xx++) {
			const c = under.get(xx, 19 - y);
			const yy = RIBBON.core[1] - 6 + y;
			if (c && c[3] > 0 && (y > 5 || !img.alpha(xx, yy))) img.set(xx, yy, [c[0], c[1], c[2]]);
		}
	// Soften the front row's flat-base creases where they meet the underside (no ruled dark line).
	for (let y = RIBBON.core[1] - 5; y <= RIBBON.core[1]; y++)
		for (let xx = 0; xx < w; xx++) {
			const c = img.get(xx, y);
			if (c[3] && c[0] + c[1] + c[2] < 3 * 168) img.set(xx, y, pick(SKY, 0.4, xx, y));
		}
	// Underside: clear the soft fringe below the body and hang a seamless row of shaded round puffs
	// (the same billows as the cumulus), deepening the body's last rows along their domes.
	for (let y = RIBBON.core[1] + 2; y < h; y++) for (let xx = 0; xx < w; xx++) img.d.fill(0, img.idx(xx, y), img.idx(xx, y) + 4);
	const body = new Img(w, h, true);
	body.blit(img, 0, 0);
	paintPuffs(img, body, RIBBON.core[1] + 1, [], rng(9801), { wrap: true, min: 4.6, max: 6.6, hang: 0.62, dark: 0.22, light: 0.5, lift: 0.12, floor: RIBBON.core[1] - 3 });
	// The core is opaque in every column.
	for (let xx = 0; xx < w; xx++)
		for (let y = RIBBON.core[0]; y <= RIBBON.core[1]; y++) if (img.alpha(xx, y) < 255) throw new Error(`ribbon core hole at ${xx},${y}`);
	return scalloped(img, "ribbon");
}

module.exports = { SKY, wisp, cumulus, ribbon, RIBBON, clamp };
