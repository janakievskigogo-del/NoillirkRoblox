// Painters for every Noillirk world layer. Each returns an Img (wrap = tiles horizontally).
// Sizes are in art pixels; the runtime scales them by an integer factor with Pixelated sampling.
"use strict";
const { Img, pal, hex, rng, clamp, pick, noise, hash2, blob, BAYER } = require("./raster");

// ---------- palettes ----------
const P = {
	leafDeep: pal("#0F3325", "#164530", "#1D5A37", "#26703D", "#338A45", "#4BA54C", "#74C25A", "#A9E07A"),
	jade: pal("#123A35", "#18503F", "#20664B", "#2C7E57", "#3E9866", "#5CB27A"),
	bark: pal("#20140E", "#331F14", "#4A2E1B", "#623E23", "#7C522E", "#99693D"),
	moss: pal("#2E5A22", "#3F762B", "#589436", "#7DB548"),
	grass: pal("#1F4F24", "#2B6A2C", "#3C8A34", "#53A73E", "#76C24C", "#A6DD69"),
	water: pal("#0C5C66", "#127A82", "#1B9C9F", "#2BBDB6", "#57DACB", "#A7F2E2"),
	stone: pal("#3E4744", "#56605C", "#727C77", "#919993", "#B6BDB6", "#D6DBD3"),
	farTrunk: pal("#3E857F", "#4A968D", "#58A79A", "#69B6A6", "#7FC4B3"),
	farLeaf: pal("#3F8C76", "#4D9C80", "#5DAC89", "#71BC93", "#8ACB9F"),
	midTrunk: pal("#173E36", "#1F5045", "#296254", "#357563", "#448872"),
	midLeaf: pal("#123E30", "#19523A", "#216844", "#2D7F4D", "#3F9858", "#5BB266"),
	hillFar: pal("#4F8796", "#5C97A2", "#6CA8AE", "#82BBB8", "#9CCDC3"),
	ridgeHaze: pal("#8FA6C9", "#A2B6D3", "#B7C7DD"),
	gold: pal("#8C5E1A", "#B07B24", "#CF9A35", "#E6BA4E", "#F5D576"),
	field: pal("#2F6A2A", "#3F8532", "#55A23B", "#73BC48", "#9AD461"),
	roof: pal("#5A221C", "#7C3024", "#9E402E", "#BC5A3A"),
	wall: pal("#9C7F5A", "#BFA27A", "#DCC49B", "#EEDCB6"),
	rock: pal("#35314A", "#463F5C", "#585070", "#6B6283", "#817797", "#998FAD"),
	rockFar: pal("#6A6A93", "#7C7CA3", "#9090B4", "#A6A6C4"),
	snow: pal("#8E9FCB", "#AFC0E3", "#CFDCF2", "#E9F0FA", "#FFFFFF"),
	cloud: pal("#8F87AE", "#ABA4C8", "#C9C4DE", "#E3E0EF", "#F6F5FB", "#FFFFFF"),
	pine: pal("#123A26", "#1A4F30", "#24663A"),
	timber: hex("#3B2618"),
	window: hex("#FFD66B"),
	windowDim: hex("#C98F3A"),
};

// ---------- forest ----------
// One rounded trunk: cylindrical light from the upper left, thin wandering bark grooves, moss
// patches on the lit side, and a slight flare at the foot. `tone` shifts the whole trunk.
function trunkColumn(img, x0, w, p, seed, o = {}) {
	const r = rng(seed);
	const grooves = [];
	for (let i = 0; i < Math.max(1, Math.floor(w / 5)); i++) grooves.push({ u: 0.15 + r() * 0.7, ph: r() * 9 });
	const tone = o.tone ?? 0;
	for (let y = 0; y < img.h; y++) {
		const flare = o.flare ? Math.max(0, (y - (img.h - 14)) / 14) * 3 : 0;
		const left = x0 - Math.round(flare);
		const width = w + Math.round(flare * 2);
		for (let i = 0; i < width; i++) {
			const u = (i + 0.5) / width;
			let v = 0.82 - Math.pow(Math.abs(u - 0.33) * 1.7, 1.4) + tone;
			if (u > 0.86) v -= 0.18;
			for (const g of grooves) {
				const gu = g.u + Math.sin(y * 0.11 + g.ph) * 0.04;
				if (Math.abs(u - gu) * width < 0.6) v -= 0.22;
			}
			if (hash2(Math.floor(i / 2), Math.floor(y / 3), seed) > 0.86) v -= 0.12;
			if (o.moss && u < 0.5 && noise(i, y, 6, 0, seed + 7) > 0.66) {
				img.set(left + i, y, pick(P.moss, v + 0.15, left + i, y));
				continue;
			}
			img.set(left + i, y, pick(p, v, left + i, y));
		}
	}
	// A couple of branch stubs.
	for (let b = 0; b < 2; b++) {
		const by = Math.floor(10 + r() * (img.h - 30));
		const dir = r() < 0.5 ? -1 : 1;
		const bl = 3 + Math.floor(r() * 5);
		for (let i = 0; i < bl; i++) img.rect(x0 + (dir > 0 ? w + i : -1 - i), by - Math.floor(i * 0.6), 1, 2, pick(p, 0.45 + tone, i, by));
	}
}

// Tileable field of trunks; nearer-looking trunks are darker and wider, farther ones paler (mist).
function forestTrunks(w, h, p, count, wmin, wmax, seed, mossy) {
	const img = new Img(w, h, true);
	const r = rng(seed);
	const trunks = [];
	for (let n = 0; n < count; n++) {
		const depth = r();
		trunks.push({ x: Math.floor((n + r() * 0.7) * (w / count)), w: Math.round(wmin + (1 - depth) * (wmax - wmin)), depth });
	}
	trunks.sort((a, b) => b.depth - a.depth);
	for (const [n, t] of trunks.entries()) trunkColumn(img, t.x, t.w, p, seed + n * 13, { moss: mossy && t.depth < 0.6, tone: t.depth * 0.25, flare: true });
	return img;
}

function crowns(w, h, p, seed, o = {}) {
	const img = new Img(w, h, true);
	const r = rng(seed);
	const n = o.count ?? Math.round(w / 5);
	const items = [];
	for (let i = 0; i < n; i++) {
		const rad = (o.rmin ?? 9) + r() * ((o.rmax ?? 18) - (o.rmin ?? 9));
		// Evenly spread along x so the crown line is continuous, with jitter.
		items.push({ x: ((i + r() * 0.8) / n) * w, y: (o.top ?? 0.35) * h + r() * (h * (o.spread ?? 0.45)) + rad * 0.3, r: rad });
	}
	items.sort((a, b) => a.y - b.y);
	for (const it of items) blob(img, it.x, Math.min(it.y, h - it.r * 0.6), it.r, p, { seed: seed + Math.floor(it.x), squash: 0.85, lobes: 7 });
	// Solid fill below the clumps so the band meets the trunk layer without holes.
	for (let x = 0; x < w; x++) {
		let y = h - 1;
		while (y > 0 && img.alpha(x, y) > 0) y--;
		for (let yy = y; yy < h; yy++) if (img.alpha(x, yy) === 0 && yy > h * 0.7) img.set(x, yy, pick(p, 0.25 + hash2(x, yy, seed) * 0.2, x, yy));
	}
	return img;
}

function bushBase(w, h, p, seed) {
	const img = new Img(w, h, true);
	const r = rng(seed);
	for (let i = 0; i < w / 6; i++) blob(img, r() * w, h * 0.55 + r() * h * 0.35, 6 + r() * 9, p, { seed: seed + i, lobes: 9, bump: 0.25 });
	for (let x = 0; x < w; x++) for (let y = Math.floor(h * 0.8); y < h; y++) if (!img.alpha(x, y)) img.set(x, y, pick(p, 0.2, x, y));
	return img;
}

// Hanging vine strands drawn downward from (x, y).
function vine(img, x, y, len, seed) {
	const r = rng(seed);
	let cx = x;
	for (let i = 0; i < len; i++) {
		cx += Math.sin((i + seed) * 0.35) * 0.35;
		img.set(Math.round(cx), y + i, pick(P.moss, 0.3 + r() * 0.3, cx, y + i));
		if (i % 4 === 0) img.set(Math.round(cx) + (i % 8 === 0 ? 1 : -1), y + i, pick(P.leafDeep, 0.55 + r() * 0.3, cx, y + i));
	}
}

// Foreground redwood: root flare (bottom) + seamless shaft tile, with moss and vines.
function redwoodRoot(w, h) {
	const img = new Img(w, h);
	const trunkW = 54;
	for (let y = 0; y < h; y++) {
		const t = y / h;
		const flare = Math.round(trunkW + Math.pow(t, 2.4) * (w - trunkW - 4));
		trunkColumnRow(img, 0, flare, y, 4242);
	}
	// Two buttress roots bulging out over the ground.
	for (const [rx, ry, rr] of [[58, h - 10, 12], [80, h - 4, 8]]) {
		img.shade(rx - rr * 2, ry - rr, rx + rr * 2, ry + rr, (x, y) => {
			const dx = (x + 0.5 - rx) / (rr * 2);
			const dy = (y + 0.5 - ry) / rr;
			if (dx * dx + dy * dy > 1 || dy > 0.5) return null;
			return pick(P.bark, 0.75 - dy * 0.5 - dx * 0.2 + (hash2(x, y, 5) - 0.5) * 0.2, x, y);
		});
	}
	for (let y = 10; y < h - 10; y++) if (noise(0, y, 6, 0, 3) > 0.55) img.rect(4, y, 6, 1, pick(P.moss, 0.6, 4, y));
	return img;
}
function trunkColumnRow(img, x0, w, y, seed) {
	for (let i = 0; i < w; i++) {
		const u = (i + 0.5) / w;
		let v = 0.25 + Math.max(0, 1 - Math.abs(u - 0.7) * 2.6) * 0.65 - (u > 0.93 ? 0.3 : 0);
		const groove = noise(i, 0, 2.3, 0, seed) > 0.68;
		if (groove) v -= 0.28;
		v += (noise(i, y, 4, 0, seed + 1) - 0.5) * 0.35;
		if (u < 0.5 && noise(i, y, 6, 0, seed + 9) > 0.6) {
			img.set(x0 + i, y, pick(P.moss, v + 0.15, x0 + i, y));
		} else img.set(x0 + i, y, pick(P.bark, v, x0 + i, y));
	}
}
function redwoodShaft(w, h) {
	const img = new Img(w, h);
	// Periodic in y: noise cells use period via modulo of y.
	for (let y = 0; y < h; y++) {
		for (let i = 0; i < w - 6; i++) {
			const u = (i + 0.5) / (w - 6);
			let v = 0.25 + Math.max(0, 1 - Math.abs(u - 0.7) * 2.6) * 0.65 - (u > 0.93 ? 0.3 : 0);
			if (noise(i, 0, 2.3, 0, 4242) > 0.68) v -= 0.28;
			v += (noise(i, y % h, 4, 0, 4243) - 0.5) * 0.3 * Math.min(1, Math.min(y, h - y) / 6 + 0.5);
			const mossy = u < 0.5 && noise(i, Math.min(y, h - 1 - y), 6, 0, 4251) > 0.6;
			img.set(i, y, mossy ? pick(P.moss, v + 0.15, i, y) : pick(P.bark, v, i, y));
		}
	}
	vine(img, w - 9, 0, h, 11);
	return img;
}
// A big leafy mass that caps the foreground trunk and reaches inward with a bough.
function redwoodLeaves(w, h) {
	const img = new Img(w, h);
	const r = rng(919);
	// Bough
	for (let x = 20; x < w * 0.8; x++) {
		const y = Math.round(h * 0.62 - (x - 20) * 0.18 + Math.sin(x * 0.08) * 3);
		img.rect(x, y, 1, Math.max(2, 7 - x / 18), pick(P.bark, 0.45, x, y));
	}
	const items = [];
	for (let i = 0; i < 26; i++) items.push({ x: r() * w * 0.95, y: h * 0.15 + r() * h * 0.55, r: 10 + r() * 16 });
	items.push({ x: 18, y: h * 0.75, r: 26 });
	items.sort((a, b) => a.y - b.y);
	for (const it of items) blob(img, it.x, it.y, it.r, P.leafDeep, { seed: Math.floor(it.x * 7), lobes: 8, bump: 0.22, range: 0.85 });
	for (let k = 0; k < 7; k++) vine(img, Math.floor(10 + r() * (w - 30)), Math.floor(h * 0.6), Math.floor(18 + r() * 30), 50 + k);
	return img;
}

// Opening scene: pond, mossy log, stone arch, ferns. Ground line at row GL; above it only props.
const POND = { w: 400, h: 176, GL: 70 };
function pondScene() {
	const { w, h, GL } = POND;
	const img = new Img(w, h);
	const r = rng(2024);
	// Back bank bushes along the ground line.
	for (let i = 0; i < 46; i++) blob(img, r() * w, GL - 2 + r() * 6, 5 + r() * 8, P.midLeaf, { seed: i + 400, range: 0.9, lobes: 9 });
	// Ground.
	for (let y = GL; y < h; y++)
		for (let x = 0; x < w; x++) {
			const depth = (y - GL) / (h - GL);
			let v = 0.25 + depth * 0.45 + (noise(x, y, 7, 0, 5) - 0.5) * 0.45 + (noise(x, y, 2, 0, 6) - 0.5) * 0.2;
			img.set(x, y, pick(P.grass, v, x, y));
		}
	// Stone arch (behind the pond, right of centre), rising above the ground line.
	const ax = 282;
	const base = GL + 12;
	const arch = (x, y) => {
		const dx = x + 0.5 - ax;
		const dy = y + 0.5 - (base - 44);
		const d = Math.sqrt(dx * dx + dy * dy);
		const inArc = dy < 0 && d >= 15 && d <= 23;
		const inPillar = dy >= 0 && y < base && ((dx >= -23 && dx <= -15) || (dx >= 15 && dx <= 23));
		return inArc || inPillar;
	};
	img.shade(ax - 26, base - 70, ax + 26, base + 2, (x, y) => {
		if (!arch(x, y)) return null;
		const dx = x + 0.5 - ax;
		let v = 0.6 + (dx < 0 ? 0.12 : -0.12) + (noise(x, y, 3, 0, 31) - 0.5) * 0.5;
		if ((y + (Math.floor(x / 5) % 2) * 2) % 5 === 0) v -= 0.35; // masonry joints
		if (noise(x, y, 5, 0, 33) > 0.64) return pick(P.moss, v, x, y);
		return pick(P.stone, v, x, y);
	});
	for (let k = 0; k < 6; k++) vine(img, ax - 22 + k * 9, base - 66 + (k % 3) * 4, 12 + (k * 7) % 22, 70 + k);
	img.rect(ax - 27, base, 54, 3, P.stone[2]);
	img.rect(ax - 24, base + 3, 48, 2, P.stone[1]);
	// Pond.
	const pcx = 196;
	const pcy = GL + 50;
	const prx = 118;
	const pry = 30;
	img.shade(pcx - prx - 6, pcy - pry - 6, pcx + prx + 6, pcy + pry + 6, (x, y) => {
		const dx = (x + 0.5 - pcx) / prx;
		const dy = (y + 0.5 - pcy) / pry;
		const wob = 1 + (noise(x, y, 9, 0, 12) - 0.5) * 0.12;
		const d = Math.sqrt(dx * dx + dy * dy) / wob;
		if (d > 1.06) return null;
		if (d > 1.0) return pick(pal("#3A2E1A", "#54432A"), 0.4, x, y);
		let v = 0.85 - d * 0.55 + (dy < -0.4 ? 0.12 : 0);
		if (noise(x, y * 3, 6, 0, 14) > 0.7 && (y % 3 === 0)) v += 0.3;
		return pick(P.water, v, x, y);
	});
	// Rim grass overhang.
	for (let x = pcx - prx; x < pcx + prx; x++) {
		const dx = (x - pcx) / prx;
		const top = Math.round(pcy - pry * Math.sqrt(Math.max(0, 1 - dx * dx)));
		if (hash2(x, 1, 8) > 0.45) img.rect(x, top - 1, 1, 2 + Math.floor(hash2(x, 2, 8) * 3), pick(P.grass, 0.75, x, top));
	}
	// Lily pads + blossoms.
	for (let i = 0; i < 11; i++) {
		const lx = pcx - 95 + r() * 190;
		const ly = pcy - 18 + r() * 34;
		if (Math.abs(lx - pcx) / prx + Math.abs(ly - pcy) / pry > 1.05) continue;
		img.ellipse(lx, ly, 6, 2.6, P.grass[3]);
		img.ellipse(lx - 0.5, ly - 0.6, 4.5, 1.6, P.grass[4]);
		img.rect(Math.round(lx), Math.round(ly) - 1, 3, 1, P.water[2]);
		if (i % 3 === 0) {
			img.rect(Math.round(lx) - 1, Math.round(ly) - 3, 3, 2, hex("#F59AC2"));
			img.set(Math.round(lx), Math.round(ly) - 4, hex("#FFD3E6"));
			img.set(Math.round(lx), Math.round(ly) - 3, hex("#FFE08A"));
		}
	}
	// Stepping stones.
	for (const [sx, sy] of [[150, pcy + 6], [175, pcy + 14], [228, pcy - 4], [254, pcy + 10]]) {
		img.ellipse(sx, sy, 7, 3, P.stone[1]);
		img.ellipse(sx - 1, sy - 1, 5.5, 2, P.stone[3]);
		img.rect(sx - 3, sy - 2, 4, 1, P.moss[2]);
	}
	// Fallen log on the left bank.
	const lx0 = 48;
	const lx1 = 140;
	const ly = GL + 46;
	const lr = 11;
	for (let x = lx0; x <= lx1; x++) {
		const yc = ly - (x - lx0) * 0.12;
		for (let y = Math.floor(yc - lr); y <= yc + lr; y++) {
			const v = 0.85 - ((y - (yc - lr)) / (2 * lr)) * 0.75 + (noise(x, y * 4, 3, 0, 41) - 0.5) * 0.3;
			const top = y < yc - lr + 4 && noise(x, y, 4, 0, 43) > 0.35;
			img.set(x, y, top ? pick(P.moss, v + 0.1, x, y) : pick(P.bark, v, x, y));
		}
	}
	const ex = lx1;
	const ey = ly - (lx1 - lx0) * 0.12;
	img.ellipse(ex, ey, 5, lr, P.bark[4]);
	img.ellipse(ex, ey, 3.6, lr - 2.5, P.bark[0]);
	img.ellipse(ex + 0.5, ey, 2.4, lr - 5, hex("#140C08"));
	const shroom = (x, y, s) => {
		img.rect(x, y - s, 2, s, hex("#F2E6CC"));
		img.ellipse(x + 1, y - s - 1, s + 1.2, s * 0.75, hex("#D8392F"));
		img.set(x, y - s - 2, hex("#FFFFFF"));
		img.set(x + 2, y - s - 1, hex("#FFFFFF"));
	};
	shroom(46, ly - 9, 3);
	shroom(56, ly - 10, 2);
	shroom(96, ly + 11, 3);
	shroom(330, GL + 30, 3);
	shroom(338, GL + 31, 2);
	shroom(28, GL + 22, 2);
	// Grass tufts + flowers.
	for (let i = 0; i < 160; i++) {
		const x = Math.floor(r() * w);
		const y = Math.floor(GL + 4 + r() * (h - GL - 6));
		const dx = (x - pcx) / prx;
		const dy = (y - pcy) / pry;
		if (dx * dx + dy * dy < 1.15) continue;
		const c = pick(P.grass, 0.85 + r() * 0.2, x, y);
		img.set(x, y, c);
		img.set(x, y - 1, c);
		img.set(x + 1, y - 2, pick(P.grass, 0.95, x, y));
		if (i % 9 === 0) img.set(x, y - 3, hex(i % 2 ? "#FFE36E" : "#E98BD6"));
	}
	// Foreground ferns in the corners.
	const fern = (fx, fy, len, dir, seed) => {
		const fr = rng(seed);
		for (let s = 0; s < 4; s++) {
			const ang = -Math.PI / 2 + dir * (0.5 + s * 0.28) + (fr() - 0.5) * 0.2;
			for (let i = 0; i < len; i++) {
				const t = i / len;
				const x = fx + Math.cos(ang + dir * t * 0.6) * i;
				const y = fy + Math.sin(ang + dir * t * 0.6) * i;
				img.set(x, y, pick(P.leafDeep, 0.35 + t * 0.2, x, y));
				const leaf = Math.round((1 - t) * 4);
				for (let l = 1; l <= leaf; l++) {
					img.set(x + l * 0.6, y + l, pick(P.leafDeep, 0.45 + t * 0.3, x, y));
					img.set(x - l * 0.6, y + l * 0.4, pick(P.leafDeep, 0.3, x, y));
				}
			}
		}
	};
	fern(8, h - 2, 40, 1, 1);
	fern(30, h, 34, 1, 2);
	fern(w - 8, h - 2, 40, -1, 3);
	fern(w - 34, h, 32, -1, 4);
	return img;
}

// Emerald canopy band (tileable): vines below, dense layered clumps, sunlit crowns on top.
function canopy(w, h) {
	const img = new Img(w, h, true);
	const r = rng(606);
	const rows = [
		{ y: 0.72, n: 26, rmin: 12, rmax: 20, p: P.jade, range: 0.8 },
		{ y: 0.52, n: 30, rmin: 13, rmax: 22, p: P.leafDeep, range: 0.85 },
		{ y: 0.3, n: 22, rmin: 12, rmax: 22, p: P.leafDeep, range: 1, base: 0.08 },
	];
	for (const row of rows)
		for (let i = 0; i < row.n; i++) {
			const rad = row.rmin + r() * (row.rmax - row.rmin);
			blob(img, r() * w, row.y * h + (r() - 0.5) * h * 0.16, rad, row.p, { seed: Math.floor(r() * 9999), lobes: 8, bump: 0.2, range: row.range, base: row.base ?? 0 });
		}
	// Fill holes in the core.
	for (let x = 0; x < w; x++)
		for (let y = Math.floor(h * 0.4); y < h * 0.8; y++) if (!img.alpha(x, y)) img.set(x, y, pick(P.jade, 0.2, x, y));
	for (let k = 0; k < 18; k++) vine(img, Math.floor(r() * w), Math.floor(h * 0.78), Math.floor(10 + r() * (h * 0.22 - 2)), 300 + k);
	// Occasional blossoms in the crowns.
	for (let i = 0; i < 26; i++) {
		const x = Math.floor(r() * w);
		const y = Math.floor(h * 0.12 + r() * h * 0.3);
		if (img.alpha(x, y) && img.alpha(x, y - 2)) img.set(x, y, hex(i % 2 ? "#FFE9A0" : "#FFB8D0"));
	}
	return img;
}

// ---------- valley ----------
function cottage(img, x, y, s, seed) {
	// x,y = bottom-left; s = scale (1 small, 2 big)
	const w = 9 * s;
	const hW = 5 * s;
	img.rect(x, y - hW, w, hW, P.wall[2]);
	img.rect(x + w - s, y - hW, s, hW, P.wall[1]);
	img.rect(x, y - hW, w, s >= 2 ? 1 : 0, P.timber);
	if (s >= 2) {
		img.rect(x, y - 1, w, 1, P.timber);
		img.rect(x + Math.floor(w / 2), y - hW, 1, hW, P.timber);
	}
	for (let i = 0; i < 2; i++) img.rect(x + 2 * s + i * 4 * s - (i ? s : 0), y - hW + 2 * s - (s >= 2 ? 1 : 1), Math.max(1, s), Math.max(1, s), P.window);
	img.rect(x + Math.floor(w / 2) - Math.floor(s / 2) - (s >= 2 ? 1 : 0), y - Math.ceil(2.5 * s), Math.max(1, s), Math.ceil(2.5 * s), P.timber);
	// Roof
	const roofH = Math.ceil(4 * s);
	for (let j = 0; j < roofH; j++) {
		const inset = Math.round((j / roofH) * (w / 2 - s));
		const ry = y - hW - 1 - (roofH - j) + 1;
		for (let i = -s + inset; i < w + s - inset; i++) img.set(x + i, ry, pick(P.roof, 0.85 - (i / w) * 0.5, x + i, ry));
	}
	// Chimney
	const cx = x + w - 3 * s;
	img.rect(cx, y - hW - roofH - s, Math.max(1, s), roofH, P.stone[1]);
	return { x: cx + s / 2, y: y - hW - roofH - s };
}

function roundTree(img, x, y, r, seed) {
	img.rect(x, y - r, 2, r + 1, P.bark[2]);
	blob(img, x + 1, y - r - r * 0.6, r, P.field, { seed, lobes: 6, range: 0.9 });
}
function pineTree(img, x, y, hgt) {
	for (let j = 0; j < hgt; j++) {
		const half = Math.round((j / hgt) * (hgt / 3.2));
		for (let i = -half; i <= half; i++) img.set(x + i, y - hgt + j, pick(P.pine, 0.6 - (i / (half + 1)) * 0.4 + (j % 3 === 0 ? -0.15 : 0), x + i, j));
	}
	img.rect(x, y, 1, 2, P.bark[1]);
}

// Far blue-green rolling hills with faint distant ridges (tileable).
function hillsFar(w, h) {
	const img = new Img(w, h, true);
	const ridge = (x) => h * 0.25 + Math.sin((x / w) * Math.PI * 2 * 3) * 6 + Math.sin((x / w) * Math.PI * 2 * 7 + 1) * 3 + (noise(x, 0, 6, w / 6, 3) - 0.5) * 8;
	const hill = (x) => h * 0.55 + Math.sin((x / w) * Math.PI * 2 * 2 + 2) * 8 + Math.sin((x / w) * Math.PI * 2 * 5) * 4;
	for (let x = 0; x < w; x++) {
		for (let y = Math.floor(ridge(x)); y < h; y++) img.set(x, y, pick(P.ridgeHaze, 0.5 - (y - ridge(x)) / 30 + hash2(x, y, 1) * 0.15, x, y));
		for (let y = Math.floor(hill(x)); y < h; y++) {
			const d = y - hill(x);
			img.set(x, y, pick(P.hillFar, 0.9 - d / 26 + (noise(x, y, 5, w / 5, 4) - 0.5) * 0.3, x, y));
		}
	}
	return img;
}

// Terraced valley with a winding river, stone bridge, cottages and a rail line (tileable).
const TERRACE = { w: 480, h: 150, rail: 58 };
function terraces() {
	const { w, h } = TERRACE;
	const img = new Img(w, h, true);
	const TAU = Math.PI * 2;
	const hillA = (x) => 32 + Math.sin((x / w) * TAU * 2) * 14 + Math.sin((x / w) * TAU * 3 + 1) * 6;
	const hillB = (x) => 78 + Math.sin((x / w) * TAU * 2 + 2.4) * 12 + Math.sin((x / w) * TAU * 5) * 4;
	// Contour terraces: each band follows the hill top; whole fields (band x patch) are gold or green.
	const paintHill = (top, seed, tone) => {
		for (let x = 0; x < w; x++) {
			const t = top(x);
			for (let y = Math.floor(t); y < h; y++) {
				const d = y - t;
				const bandH = 6 + d * 0.08;
				const band = Math.floor(d / bandH);
				const inBand = d - band * bandH;
				const patch = Math.floor((x + band * 37) / 60);
				const goldField = hash2(((patch % 8) + 8) % 8, band, seed) > 0.58;
				const p = goldField ? P.gold : P.field;
				let v = 0.72 + tone - d / 300 + (hash2(x, y, seed) - 0.5) * 0.12;
				if (inBand > bandH - 1.2) v -= 0.38; // terrace lip shadow
				else if (inBand < 1.2) v += 0.18; // sunlit edge
				if (d < 2) v = 0.95;
				img.set(x, y, pick(p, v, x, y));
			}
		}
	};
	paintHill(hillA, 1, -0.05);
	// Rail line along the far slope.
	const rail = TERRACE.rail;
	for (let x = 0; x < w; x++) {
		img.set(x, rail, P.bark[1]);
		img.set(x, rail + 1, P.stone[1]);
		if (x % 3 === 0) img.set(x, rail + 2, P.bark[2]);
	}
	paintHill(hillB, 4, 0.08);
	// River meandering across the valley floor (in front of hill B).
	const river = (x) => 118 + Math.sin((x / w) * TAU * 2 + 0.6) * 12 + Math.sin((x / w) * TAU * 3) * 4;
	for (let x = 0; x < w; x++) {
		const c = river(x);
		const half = 4.5 + Math.sin((x / w) * TAU * 4) * 0.8;
		for (let y = Math.floor(c - half - 1); y <= c + half + 1; y++) {
			const d = Math.abs(y - c);
			if (d > half + 0.6) img.set(x, y, pick(P.grass, 0.25, x, y));
			else img.set(x, y, pick(P.water, 0.95 - d / half * 0.45 + (hash2(x, y, 3) > 0.9 ? 0.2 : 0), x, y));
		}
	}
	// Bridge
	const bx = 238;
	const by = Math.round(river(bx));
	for (let i = -12; i <= 12; i++) {
		const arc = Math.round(Math.sqrt(Math.max(0, 81 - i * i * 0.6)) * 0.6);
		img.rect(bx + i, by - 5, 1, 3, pick(P.stone, 0.75 - (i < 0 ? 0 : 0.2), bx + i, by));
		img.rect(bx + i, by - 2, 1, Math.max(0, 6 - arc), P.stone[2]);
	}
	img.rect(bx - 12, by - 6, 25, 1, P.stone[4]);
	// Trees, cottages.
	const r = rng(4040);
	const chimneys = [];
	for (let i = 0; i < 40; i++) {
		const x = Math.floor(r() * w);
		const y = Math.floor(hillB(x) + 6 + r() * 22);
		if (Math.abs(y - river(x)) < 9) continue;
		if (i % 3) roundTree(img, x, y, 3 + Math.floor(r() * 2), i);
		else pineTree(img, x, y, 8 + Math.floor(r() * 4));
	}
	for (let i = 0; i < 24; i++) {
		const x = Math.floor(r() * w);
		const y = Math.floor(hillA(x) + 5 + r() * 14);
		if (y > rail - 3 && y < rail + 6) continue;
		pineTree(img, x, y, 6 + Math.floor(r() * 3));
	}
	for (const [x, dy] of [[60, 16], [150, 10], [330, 20], [410, 12]]) {
		const y = Math.round(hillB(x) + dy);
		chimneys.push(cottage(img, x, y, 1, x));
	}
	return { img, chimneys, rail };
}

// Near green ridge with windmills, cottages and pines (tileable). Returns hub & chimney points.
const RIDGE = { w: 480, h: 150 };
function ridge() {
	const { w, h } = RIDGE;
	const img = new Img(w, h, true);
	const TAU = Math.PI * 2;
	const top = (x) => 60 + Math.sin((x / w) * TAU * 2 + 0.3) * 14 + Math.sin((x / w) * TAU * 5 + 2) * 5;
	for (let x = 0; x < w; x++) {
		const t = top(x);
		for (let y = Math.floor(t); y < h; y++) {
			const d = y - t;
			let v = 0.92 - d / 70 + (noise(x, y, 5, w / 5, 21) - 0.5) * 0.35;
			if (d < 2) v = 1;
			img.set(x, y, pick(P.grass, v, x, y));
		}
	}
	// Dirt cliff patches (as in the reference ridge).
	for (const cx of [100, 290, 430]) {
		for (let x = cx - 18; x < cx + 18; x++) {
			const t = top(x) + 8;
			const depth = 10 + Math.round(Math.cos(((x - cx) / 18) * Math.PI / 2) * 10);
			for (let y = Math.floor(t); y < t + depth; y++) img.set(x, y, pick(pal("#5A3A22", "#7A5232", "#9A6C42"), 0.7 - (y - t) / depth * 0.5 + hash2(x, y, 4) * 0.2, x, y));
		}
	}
	const r = rng(888);
	for (let i = 0; i < 34; i++) {
		const x = Math.floor(r() * w);
		const y = Math.floor(top(x) + 10 + r() * 50);
		if (i % 2) pineTree(img, x, y, 9 + Math.floor(r() * 6));
		else roundTree(img, x, y, 4 + Math.floor(r() * 3), i + 90);
	}
	const hubs = [];
	for (const x of [70, 205, 372]) {
		const base = Math.round(top(x + 6)) + 4;
		const tw = 12;
		const th = 30;
		for (let j = 0; j < th; j++) {
			const inset = Math.round((1 - j / th) * 3);
			for (let i = inset; i < tw - inset; i++) img.set(x + i, base - th + j, pick(P.wall, 0.85 - i / tw * 0.6 + (j % 6 === 0 ? -0.2 : 0), x + i, j));
		}
		img.rect(x + 5, base - 8, 3, 8, P.timber);
		img.rect(x + 5, base - 20, 2, 2, P.window);
		// Cap roof
		for (let j = 0; j < 7; j++) img.rect(x + 3 - Math.max(0, 3 - j) + j * 0 - 1 + Math.floor(j / 2) * 0, base - th - 7 + j, 0, 1, P.roof[1]);
		for (let j = 0; j < 7; j++) {
			const half = Math.round(j * 1.1);
			img.rect(x + 6 - half, base - th - 7 + j, half * 2 + 1, 1, pick(P.roof, 0.8 - j / 10, x, j));
		}
		hubs.push({ x: x + 6.5, y: base - th - 3 });
	}
	const chimneys = [];
	for (const [x, dy] of [[130, 20], [252, 14], [320, 26], [452, 18]]) chimneys.push(cottage(img, x, Math.round(top(x + 9) + dy), 2, x));
	// Fence
	for (let x = 0; x < w; x++) {
		const y = Math.round(top(x) + 44);
		if (y < h - 2 && x % 6 === 0) img.rect(x, y - 4, 1, 5, P.bark[3]);
		if (y < h - 2) img.set(x, y - 3, P.bark[4]);
	}
	return { img, hubs, chimneys };
}

function windmillBlades(s) {
	const img = new Img(s, s);
	const c = s / 2;
	const sail = P.wall;
	for (let arm = 0; arm < 4; arm++) {
		for (let i = 2; i < c - 1; i++) {
			for (let j = 0; j < 6; j++) {
				const lattice = j === 0 || j === 5 || i % 3 === 0;
				const col = lattice ? P.bark[2] : pick(sail, 0.8 - j / 10, i, j);
				let x = c + i;
				let y = c - 1 + (j - 0.5) * 0;
				let px, py;
				const along = i;
				const across = j - 0.5;
				if (arm === 0) (px = c + along), (py = c - 1 - across);
				if (arm === 1) (px = c + across), (py = c + along);
				if (arm === 2) (px = c - 1 - along), (py = c + across);
				if (arm === 3) (px = c - 1 - across), (py = c - 1 - along);
				img.set(px, py, col);
			}
		}
		// Spar through the sail
		for (let i = 0; i < c - 1; i++) {
			if (arm === 0) img.set(c + i, c - 1, P.bark[1]);
			if (arm === 1) img.set(c, c + i, P.bark[1]);
			if (arm === 2) img.set(c - 1 - i, c, P.bark[1]);
			if (arm === 3) img.set(c - 1, c - 1 - i, P.bark[1]);
		}
	}
	img.rect(c - 2, c - 2, 4, 4, P.bark[0]);
	img.rect(c - 1, c - 1, 2, 2, P.bark[3]);
	return img;
}

function train() {
	const img = new Img(46, 12);
	// Locomotive (right) + three carriages.
	const car = (x, col) => {
		img.rect(x, 3, 10, 6, col);
		img.rect(x, 3, 10, 1, P.stone[4]);
		for (let i = 1; i < 10; i += 3) img.rect(x + i, 5, 2, 2, P.window);
		img.rect(x + 1, 9, 2, 2, P.stone[0]);
		img.rect(x + 7, 9, 2, 2, P.stone[0]);
	};
	car(0, hex("#7A2E34"));
	car(11, hex("#7A2E34"));
	car(22, hex("#2F4F7A"));
	img.rect(33, 4, 11, 5, hex("#2B2B33"));
	img.rect(35, 1, 3, 4, hex("#2B2B33"));
	img.rect(40, 2, 4, 3, hex("#5B3A2A"));
	img.rect(43, 5, 2, 2, hex("#FFE38A"));
	img.rect(34, 9, 2, 2, P.stone[0]);
	img.rect(40, 9, 2, 2, P.stone[0]);
	return img;
}

// Cumulus sprite (white; tinted at runtime).
function cumulus(w, h, seed) {
	const img = new Img(w, h);
	const r = rng(seed);
	const parts = [];
	const n = Math.round(w / 9);
	for (let i = 0; i < n; i++) {
		const t = (i + 0.5) / n;
		const rad = (h * 0.32) * (0.55 + Math.sin(t * Math.PI) * 0.65) * (0.8 + r() * 0.4);
		parts.push({ x: w * (0.08 + t * 0.84), y: h - rad * 0.75 - 3, r: rad });
	}
	for (const p of parts) blob(img, p.x, p.y, p.r, P.cloud, { seed: seed + Math.floor(p.x), bump: 0.12, lobes: 5, grain: 0.06, lx: -0.3, ly: -1, base: 0.05 });
	// Flat shaded base.
	for (let x = 0; x < w; x++)
		for (let y = h - 6; y < h - 2; y++)
			if (img.alpha(x, y - 1) && img.alpha(x, y)) img.set(x, y, pick(P.cloud, 0.15 + (h - 2 - y) * 0.05, x, y));
	return img;
}

// Tileable cloud bank: bumpy lit top, solid body, dithered fade-out toward the bottom edge.
function cloudBank(w, h, seed, tone) {
	const img = new Img(w, h, true);
	const r = rng(seed);
	const items = [];
	for (let i = 0; i < w / 8; i++) items.push({ x: ((i + r() * 0.8) / (w / 8)) * w, y: h * 0.3 + r() * h * 0.3, r: 9 + r() * 15 });
	items.sort((a, b) => a.y - b.y);
	for (const it of items) blob(img, it.x, it.y, it.r, P.cloud, { seed: seed + Math.floor(it.x), bump: 0.1, lobes: 6, grain: 0.06, lx: -0.25, ly: -1, base: tone });
	for (let x = 0; x < w; x++)
		for (let y = Math.floor(h * 0.45); y < h; y++) if (!img.alpha(x, y)) img.set(x, y, pick(P.cloud, 0.3 + tone + (noise(x, y, 6, w / 6, seed) - 0.5) * 0.2, x, y));
	fadeBottom(img, 0.4);
	return img;
}
// Ordered-dither the lower `frac` of an image to transparent (haze / dissipating base).
function fadeBottom(img, frac) {
	const start = img.h * (1 - frac);
	for (let y = Math.floor(start); y < img.h; y++)
		for (let x = 0; x < img.w; x++) {
			const t = (y - start) / (img.h - start);
			if (t > BAYER[y % 4][x % 4]) img.clear(x, y);
		}
}

// ---------- mountains ----------
// Jagged snow-capped range: each column belongs to the peak that defines its ridge; the face left
// of that peak's wandering spine is sunlit, the right is in shadow. Diagonal facets, snow caps
// that follow the faces, a hazier back range, and a dissolving base.
function mountains(w, h) {
	const img = new Img(w, h, true);
	const r = rng(5555);
	const wrapDx = (a, b) => {
		let d = a - b;
		if (d > w / 2) d -= w;
		if (d < -w / 2) d += w;
		return d;
	};
	const range = (peaks) => {
		const top = new Float64Array(w);
		const owner = new Int32Array(w);
		for (let x = 0; x < w; x++) {
			let best = Infinity;
			for (let i = 0; i < peaks.length; i++) {
				const p = peaks[i];
				const dx = wrapDx(x, p.x);
				const s = dx < 0 ? p.sl : p.sr;
				const jag = (noise(x, i * 50, 3, w / 3, 7) - 0.5) * 5 * Math.min(1, Math.abs(dx) / 8);
				const y = p.y + Math.abs(dx) * s + jag;
				if (y < best) (best = y), (owner[x] = i);
			}
			top[x] = best;
		}
		return { top, owner };
	};
	const paint = (peaks, rockP, snowP, haze) => {
		const { top, owner } = range(peaks);
		for (let x = 0; x < w; x++) {
			const p = peaks[owner[x]];
			for (let y = Math.max(0, Math.floor(top[x])); y < h; y++) {
				const dy = y - p.y;
				const dx = wrapDx(x, p.x);
				const spine = Math.sin(dy * 0.13 + p.x) * 3 + (noise(0, dy, 5, 0, p.x) - 0.5) * 6;
				const lit = dx < spine;
				// Secondary ridges: diagonal facet bands down each face.
				const facet = Math.floor((Math.abs(dx - spine) - dy * 0.55) / 9);
				const facetShade = hash2(facet, owner[x], 3) * 0.22;
				const snowLine = p.snow + (noise(x, 0, 5, w / 5, 19) - 0.5) * 14 - Math.abs(dx) * 0.15;
				const below = y - top[x];
				let v = (lit ? 0.72 : 0.3) + facetShade - dy / 260 + haze + (hash2(x, y, 9) - 0.5) * 0.1;
				if (below < 1) v += 0.2;
				if (dy < snowLine && hash2(x, y, 11) > Math.max(0, (dy - snowLine + 6) / 6)) img.set(x, y, pick(snowP, v + 0.1, x, y));
				else img.set(x, y, pick(rockP, v, x, y));
			}
		}
	};
	const back = [];
	for (let i = 0; i < 6; i++) back.push({ x: (i + 0.5 + (r() - 0.5) * 0.4) * (w / 6), y: 26 + r() * 26, sl: 0.9 + r() * 0.4, sr: 0.9 + r() * 0.4, snow: 34 + r() * 12 });
	const front = [];
	for (let i = 0; i < 4; i++) front.push({ x: (i + 0.1 + r() * 0.3) * (w / 4), y: 8 + r() * 30, sl: 1.0 + r() * 0.35, sr: 0.95 + r() * 0.4, snow: 40 + r() * 14 });
	paint(back, P.rockFar, pal("#9FA9D2", "#BFC8E6", "#DCE2F4"), 0.05);
	paint(front, P.rock, P.snow, 0);
	fadeBottom(img, 0.42);
	return img;
}


// ---------- space ----------
function starTile(s, seed, n, sparkles) {
	const img = new Img(s, s, true);
	const r = rng(seed);
	const cols = [hex("#FFFFFF"), hex("#CFE9FF"), hex("#FFE9B0"), hex("#F2C4FF"), hex("#A8F0FF")];
	for (let i = 0; i < n; i++) {
		const x = Math.floor(r() * s);
		const y = Math.floor(r() * s);
		img.set(x, y, cols[Math.floor(r() * cols.length)], 90 + Math.floor(r() * 165));
	}
	for (let i = 0; i < sparkles; i++) {
		const x = Math.floor(r() * s);
		const y = Math.floor(r() * s);
		const c = cols[i % cols.length];
		const big = i % 3 === 0;
		img.set(x, y, hex("#FFFFFF"));
		for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) img.set(x + dx, y + dy, c, 220);
		if (big) for (const [dx, dy] of [[2, 0], [-2, 0], [0, 2], [0, -2]]) img.set(x + dx, y + dy, c, 120);
	}
	return img;
}

// Aurora ribbon: a wavy band with a bright green lower hem, vertical rays rising and fading, and a
// magenta upper fringe. Stepped alpha keeps it pixel-art.
function aurora(w, h, seed) {
	const img = new Img(w, h);
	const green = pal("#1E9C72", "#33D493", "#7BF7BF", "#D2FFE9");
	const pink = pal("#7B2F9E", "#B046C2", "#E57BDB");
	for (let x = 0; x < w; x++) {
		const t = x / w;
		const hem = h * 0.62 + Math.sin(t * Math.PI * 2 * 1.3 + seed) * h * 0.2 + Math.sin(t * Math.PI * 7 + seed * 2) * 3;
		const taper = Math.pow(Math.sin(t * Math.PI), 0.7);
		const rays = 0.55 + 0.45 * noise(x, 0, 2, 0, seed + 3);
		const len = h * (0.28 + 0.22 * noise(x, 0, 9, 0, seed));
		for (let y = 0; y < h; y++) {
			const d = hem - y;
			if (d < -2 || d > len) continue;
			const u = Math.max(0, d) / len;
			let c;
			let a;
			if (d < 0) (c = green[2]), (a = 90);
			else if (d < 1.5) (c = green[3]), (a = 190);
			else if (u < 0.7) (c = pick(green, 0.85 - u, x, y)), (a = 160 * (1 - u * 0.9) * rays);
			else (c = pick(pink, (1 - u) * 3, x, y)), (a = 120 * (1 - u) * 2.5 * rays);
			a = Math.round((a * taper) / 42) * 42;
			if (a > 0) img.set(x, y, c, clamp(a, 0, 255));
		}
	}
	return img;
}

function planet() {
	const img = new Img(48, 28);
	const p = pal("#7C6FB0", "#9B8FCB", "#BDB3E2", "#E3DDF6");
	const cx = 24;
	const cy = 14;
	const ring = (front) => {
		for (let a = 0; a < Math.PI * 2; a += 0.01) {
			const x = cx + Math.cos(a) * 22;
			const y = cy + Math.sin(a) * 5 - Math.cos(a) * 2;
			const isFront = Math.sin(a) > 0;
			if (isFront === front) {
				img.set(x, y, hex("#F1E7FF"));
				img.set(x, y + 1, hex("#B5A6DE"));
			}
		}
	};
	ring(false);
	img.shade(cx - 11, cy - 11, cx + 11, cy + 11, (x, y) => {
		const dx = (x + 0.5 - cx) / 10.5;
		const dy = (y + 0.5 - cy) / 10.5;
		if (dx * dx + dy * dy > 1) return null;
		const band = Math.sin((dy + dx * 0.3) * 9) * 0.12;
		return pick(p, 0.6 - dx * 0.45 - dy * 0.35 + band, x, y);
	});
	ring(true);
	return img;
}
function moon() {
	const img = new Img(18, 18);
	img.shade(0, 0, 17, 17, (x, y) => {
		const d1 = Math.hypot(x + 0.5 - 9, y + 0.5 - 9);
		const d2 = Math.hypot(x + 0.5 - 12.5, y + 0.5 - 7);
		if (d1 > 8 || d2 < 7) return null;
		return d1 > 6.8 ? hex("#CFE2FF") : hex("#F6FAFF");
	});
	return img;
}

// Earth's curved limb: deep-blue globe with soft cloud swirls, a gold-white rim, cyan atmosphere
// glow above it, and dark storm-cloud silhouettes in the lower corners.
function earth(w, h) {
	const img = new Img(w, h);
	const R = w * 1.4;
	const cx = w / 2;
	const cy = R + 30;
	const ocean = pal("#06173A", "#0A2552", "#10356E", "#18508F", "#2470AE", "#3B93C8");
	const glowCols = [hex("#FFF4C2"), hex("#C6FAFF"), hex("#78E6FF"), hex("#3FAEEA"), hex("#2C63C4")];
	for (let y = 0; y < h; y++)
		for (let x = 0; x < w; x++) {
			const d = Math.hypot(x + 0.5 - cx, y + 0.5 - cy) - R;
			if (d < 0) {
				const depth = -d;
				let v = 0.95 - depth / 55;
				const swirl = noise(x + Math.sin(y * 0.2) * 8, y * 3, 18, 0, 61);
				if (swirl > 0.72) v += 0.2;
				img.set(x, y, pick(ocean, v + (hash2(x, y, 2) - 0.5) * 0.08, x, y));
				if (depth < 1.5) img.set(x, y, glowCols[0]);
				else if (depth < 3) img.set(x, y, glowCols[1], 210);
			} else if (d < 24) {
				const i = Math.min(glowCols.length - 1, 1 + Math.floor(d / 5));
				const a = Math.round((255 * Math.pow(1 - d / 24, 1.7)) / 36) * 36;
				if (a > 0) img.set(x, y, glowCols[i], a);
			}
		}
	const dark = pal("#161830", "#222644", "#32385E", "#474F80", "#6971A6");
	const r = rng(71);
	for (const side of [0, 1]) {
		for (let i = 0; i < 10; i++) {
			const x = side ? w - 8 - r() * 130 : 8 + r() * 130;
			blob(img, x, h - 4 - r() * 20 - (side ? (w - x) : x) * -0.0, 9 + r() * 14, dark, { seed: i + side * 20, bump: 0.12, lobes: 6, grain: 0.05, lx: side ? 0.3 : -0.3, ly: -1 });
		}
	}
	for (let i = 0; i < 5; i++) blob(img, w * (0.26 + i * 0.12), h - 2 - r() * 4, 5 + r() * 6, dark, { seed: 90 + i, bump: 0.12, grain: 0.05, ly: -1 });
	return img;
}


module.exports = {
	P,
	POND,
	TERRACE,
	RIDGE,
	pondScene,
	forestTrunks,
	crowns,
	bushBase,
	redwoodRoot,
	redwoodShaft,
	redwoodLeaves,
	canopy,
	hillsFar,
	terraces,
	ridge,
	windmillBlades,
	train,
	cumulus,
	cloudBank,
	mountains,
	starTile,
	aurora,
	planet,
	moon,
	earth,
};
