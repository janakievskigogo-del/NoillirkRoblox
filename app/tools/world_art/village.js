// Painters for the Quilted Vale village zone (250 m - 1,000 m). These pack into their own atlas
// (atlas4) so the uploaded atlases 1-3 never change. Composition, back to front:
//   sideRidges: high hills framing the far left and right, windmills on their crests
//   vale:       the centred valley - contour terraces, small trees, a far rail line, and a turquoise
//               river that winds from a thin far end to a wide foreground, crossed by a stone bridge
//   ledges:     the closest left and right hill ledges with large detailed cottages
"use strict";
const { Img, pal, hex, rng, clamp, pick, noise, hash2, blob, BAYER } = require("./raster");
const { P } = require("./art");

const V = {
	grass: pal("#2A5F2A", "#357434", "#438B3B", "#55A244", "#6EB94F", "#93D065"),
	field: pal("#2F6A2A", "#3F8532", "#55A23B", "#73BC48", "#9AD461"),
	gold: pal("#8C5E1A", "#B07B24", "#CF9A35", "#E6BA4E", "#F5D576"),
	dirt: pal("#4A2F1A", "#62401F", "#7E5530", "#9C6E42"),
	water: pal("#0E6E78", "#13898F", "#1DA7A8", "#33C3BC", "#64DDD0", "#B4F4EA"),
	stone: pal("#3B3F44", "#555A5F", "#71767A", "#8F9396", "#AEB1B1", "#CDCFCB"),
	rock: pal("#4A3424", "#5F4330", "#77553C", "#8E6A4C", "#A9825F"),
	leaf: pal("#173F22", "#1F5329", "#2A6A31", "#38823A", "#4E9C45", "#6FB654", "#98CF6A"),
	pine: pal("#123A26", "#1A4F30", "#24663A", "#2F7A43"),
	roof: pal("#4A1C14", "#6A271B", "#8A3422", "#A8462C", "#C25E3A"),
	plaster: pal("#B9A685", "#D4C29E", "#E6D8B8", "#F3EAD2"),
	timber: pal("#2A1A10", "#3E2716", "#56371F", "#6E4829"),
	plank: pal("#4A3020", "#6B4A30", "#8A6442", "#A98158"),
	glass: pal("#C9762A", "#E99B3A", "#FFC45C", "#FFE08E", "#FFF3C4"),
	shutter: pal("#24442F", "#2F5A3C", "#3D704A"),
};

// ---------- small props ----------
function roundTree(img, x, y, r, seed, tone = 0) {
	img.rect(Math.round(x) - 1, Math.round(y), 2, Math.max(2, Math.round(r * 0.8)), V.timber[2]);
	blob(img, x, y - r * 0.2, r, V.leaf, { seed, lobes: 7, bump: 0.25, base: tone, range: 0.9 });
}
function pine(img, x, y, hgt, seed) {
	x = Math.round(x);
	for (let j = 0; j < hgt; j++) {
		const w = Math.max(0, Math.round((j / hgt) * hgt * 0.32));
		for (let i = -w; i <= w; i++) img.set(x + i, y - hgt + j, pick(V.pine, 0.75 - (i + w) / (2 * w + 1) * 0.6 + (j % 3 === 0 ? -0.15 : 0), x + i, j + seed));
	}
	img.rect(x, y, 1, 2, V.timber[1]);
}
function fence(img, x0, x1, y, slope = 0) {
	for (let x = x0; x <= x1; x++) {
		const yy = Math.round(y + (x - x0) * slope);
		img.set(x, yy - 3, V.plank[2]);
		img.set(x, yy - 1, V.plank[1]);
		if ((x - x0) % 5 === 0) for (let j = -5; j <= 0; j++) img.set(x, yy + j, j === -5 ? V.plank[3] : V.plank[1]);
	}
}
function bush(img, x, y, r, seed) {
	blob(img, x, y, r, V.leaf, { seed, lobes: 8, bump: 0.3, squash: 0.75, range: 0.85, base: 0.05 });
}

// ---------- cottage ----------
// A large timber-framed cottage seen from the front: stone ground floor, plaster-and-timber upper
// floor, shingled side-gable roof with eaves and a front cross gable, stone chimney, multi-pane
// glowing windows with shutters and flower boxes, an arched plank door. Returns the chimney top.
function window(img, x, y, w, h) {
	// Shutters
	for (let j = 0; j < h; j++) {
		img.set(x - 2, y + j, pick(V.shutter, 0.6 - (j % 3 === 0 ? 0.3 : 0), x - 2, y + j));
		img.set(x - 1, y + j, pick(V.shutter, 0.35, x - 1, y + j));
		img.set(x + w, y + j, pick(V.shutter, 0.35, x + w, y + j));
		img.set(x + w + 1, y + j, pick(V.shutter, 0.6 - (j % 3 === 0 ? 0.3 : 0), x + w + 1, y + j));
	}
	// Frame + panes (2x2) with a warm glow brightest low-centre.
	img.rect(x, y, w, h, V.timber[1]);
	const mx = x + Math.floor(w / 2);
	const my = y + Math.floor(h / 2);
	for (let j = 1; j < h - 1; j++)
		for (let i = 1; i < w - 1; i++) {
			if (x + i === mx || y + j === my) continue;
			const d = Math.hypot((i - w / 2) / w, (j - h * 0.6) / h);
			img.set(x + i, y + j, pick(V.glass, 0.95 - d * 1.1, x + i, y + j));
		}
	img.set(x + 1, y + 1, V.glass[4]);
	// Sill + flower box.
	img.rect(x - 1, y + h, w + 2, 1, V.plank[2]);
	img.rect(x, y + h + 1, w, 2, V.plank[1]);
	for (let i = 0; i < w; i += 2) img.set(x + i, y + h, hex(i % 4 === 0 ? "#F06A8A" : "#FFD34E"));
	for (let i = 1; i < w; i += 2) img.set(x + i, y + h, V.leaf[4]);
}
function cottage(img, x, y, W, seed, o = {}) {
	// (x, y) = bottom-left of the front wall.
	const r = rng(seed);
	const stoneH = Math.round(W * 0.2);
	const upperH = Math.round(W * 0.26);
	const wallTop = y - stoneH - upperH;
	// Stone ground floor.
	img.shade(x, y - stoneH, x + W - 1, y - 1, (px, py) => {
		const row = Math.floor((y - 1 - py) / 3);
		const off = row % 2 ? 2 : 0;
		const col = Math.floor((px - x + off) / 5);
		let v = 0.58 + (hash2(col, row, seed) - 0.5) * 0.35 - (px - x) / W * 0.12;
		if ((y - 1 - py) % 3 === 2 || (px - x + off) % 5 === 0) v = 0.12;
		return pick(V.stone, v, px, py);
	});
	// Plaster upper floor with timber frame.
	img.shade(x, wallTop, x + W - 1, y - stoneH - 1, (px, py) => pick(V.plaster, 0.68 - (px - x) / W * 0.2 + (hash2(px, py, 7) - 0.5) * 0.12, px, py));
	const posts = [];
	for (let px = x; px < x + W; px += Math.round(W / 4)) posts.push(px);
	posts.push(x + W - 2);
	for (const px of posts) img.rect(px, wallTop, 2, upperH, V.timber[2]);
	img.rect(x, wallTop, W, 2, V.timber[2]);
	img.rect(x, y - stoneH - 2, W, 2, V.timber[1]);
	for (let k = 1; k + 1 < posts.length; k += 2) {
		const a = posts[k] + 2;
		const b = posts[k + 1];
		img.line(a, y - stoneH - 2, b - 1, wallTop + 2, V.timber[2]);
	}
	// Windows: upper floor between the posts, ground floor beside the door.
	const ww = Math.max(6, Math.round(W * 0.15));
	const wh = Math.max(6, Math.round(upperH * 0.55));
	for (let k = 0; k + 1 < posts.length; k++) {
		if (k % 2 === 1 || posts[k + 1] - posts[k] < ww + 4) continue;
		const cx = Math.round((posts[k] + 2 + posts[k + 1]) / 2 - ww / 2);
		window(img, cx, wallTop + Math.round(upperH * 0.22), ww, wh);
	}
	const doorX = x + Math.round(W * (o.doorAt ?? 0.62));
	const dw = Math.max(6, Math.round(W * 0.13));
	const dh = Math.round(stoneH * 0.85);
	img.shade(doorX - 1, y - dh - 1, doorX + dw, y - 1, (px, py) => {
		const top = y - dh + Math.round(Math.pow(Math.abs(px + 0.5 - (doorX + dw / 2)) / (dw / 2 + 1), 2) * 3);
		if (py < top - 1) return null;
		if (py === top - 1 || px === doorX - 1 || px === doorX + dw) return V.stone[4];
		return pick(V.plank, 0.55 - ((px - doorX) % 3 === 0 ? 0.3 : 0), px, py);
	});
	img.set(doorX + dw - 2, y - Math.round(dh / 2), hex("#E8C060"));
	img.rect(doorX - 2, y, dw + 4, 1, V.stone[3]);
	window(img, x + Math.round(W * 0.16), y - stoneH + Math.round(stoneH * 0.22), ww, Math.max(5, Math.round(stoneH * 0.5)));
	// Shingled roof: eaves overhang, staggered courses, lit ridge.
	const ov = Math.max(3, Math.round(W * 0.07));
	const roofH = Math.round(W * 0.42);
	const rx0 = x - ov;
	const rx1 = x + W + ov;
	const inset = Math.round(roofH * 0.55);
	img.poly([[rx0, wallTop + 1], [rx1, wallTop + 1], [rx1 - inset, wallTop - roofH], [rx0 + inset, wallTop - roofH]], (px, py) => {
		const course = Math.floor((wallTop + 1 - py) / 3);
		const sub = (wallTop + 1 - py) % 3;
		const off = course % 2 ? 2 : 0;
		let v = 0.6 - (px - rx0) / (rx1 - rx0) * 0.25 + (hash2(Math.floor((px + off) / 4), course, seed) - 0.5) * 0.25;
		if (sub === 0) v -= 0.3;
		if ((px + off) % 4 === 0 && sub !== 0) v -= 0.18;
		return pick(V.roof, v, px, py);
	});
	img.rect(rx0 + inset, wallTop - roofH, rx1 - rx0 - 2 * inset, 1, V.roof[4]);
	img.rect(rx0, wallTop + 1, rx1 - rx0, 1, V.timber[1]); // eave shadow
	// Front cross gable with a window.
	const gx = x + Math.round(W * (o.gableAt ?? 0.36));
	const gw = Math.round(W * 0.32);
	const gh = Math.round(roofH * 0.75);
	img.poly([[gx - 2, wallTop + 1], [gx + gw + 2, wallTop + 1], [gx + gw / 2, wallTop + 1 - gh - 3]], (px, py) => {
		const d = Math.abs(px + 0.5 - (gx + gw / 2)) - (wallTop + 1 - py) * (gw / 2 + 2) / (gh + 3);
		return pick(V.roof, d > -2.5 ? 0.85 : 0.5, px, py);
	});
	img.poly([[gx, wallTop + 1], [gx + gw, wallTop + 1], [gx + gw / 2, wallTop + 1 - gh]], (px, py) => pick(V.plaster, 0.62 + (hash2(px, py, 3) - 0.5) * 0.12, px, py));
	img.rect(gx, wallTop, gw, 1, V.timber[2]);
	img.line(gx + 1, wallTop, gx + gw / 2, wallTop + 1 - gh, V.timber[2]);
	img.line(gx + gw - 1, wallTop, gx + gw / 2, wallTop + 1 - gh, V.timber[2]);
	window(img, Math.round(gx + gw / 2 - ww / 2 + 0.5), wallTop - Math.round(gh * 0.55), ww, Math.max(5, Math.round(wh * 0.85)));
	// Stone chimney on the right of the roof.
	const cxh = x + Math.round(W * (o.chimneyAt ?? 0.78));
	const ctop = wallTop - roofH - Math.round(W * 0.12);
	const cw = Math.max(5, Math.round(W * 0.09));
	img.shade(cxh, ctop, cxh + cw - 1, wallTop - Math.round(roofH * 0.3), (px, py) => {
		const row = Math.floor((py - ctop) / 2);
		let v = 0.55 + (hash2(Math.floor((px - cxh + (row % 2)) / 2), row, seed + 1) - 0.5) * 0.4 - (px - cxh) / cw * 0.2;
		if ((py - ctop) % 2 === 1 && hash2(px, py, 9) > 0.5) v -= 0.25;
		return pick(V.stone, v, px, py);
	});
	img.rect(cxh - 1, ctop, cw + 2, 2, V.stone[4]);
	img.rect(cxh, ctop + 2, cw, 1, V.stone[0]);
	r();
	return { x: cxh + cw / 2, y: ctop - 1 };
}

// ---------- the vale ----------
function riverX(y, h) {
	const t = y / h;
	return 240 + Math.sin(t * 7.2 + 0.6) * (8 + t * 26) + Math.sin(t * 3.1) * 10;
}
function riverW(y, h) {
	const t = y / h;
	return 2 + Math.pow(t, 1.5) * 58;
}
const VALE = { w: 480, h: 160, rail: 20 };
function vale() {
	const { w, h, rail } = VALE;
	const img = new Img(w, h);
	const r = rng(4810);
	// Far hill silhouette at the top, then terraces that follow the valley's contours.
	const skyline = [];
	for (let x = 0; x < w; x++) skyline[x] = Math.round(6 + (noise(x, 0, 40, 0, 11) - 0.5) * 10 + Math.abs(x - 240) / 240 * -4);
	for (let x = 0; x < w; x++)
		for (let y = skyline[x]; y < h; y++) {
			const t = y / h;
			const rx = riverX(y, h);
			const dx = Math.abs(x - rx);
			// Terrace "height": rises away from the river and toward the far distance.
			const hgt = dx * (0.55 - t * 0.25) + (h - y) * 0.9 + (noise(x, y, 26, 0, 12) - 0.5) * 22;
			const step = 7 + t * 7;
			const band = Math.floor(hgt / step);
			const f = hgt / step - band;
			const golden = hash2(band, x < rx ? 1 : 2, 13) > 0.55 && dx > 14 + t * 30;
			const p = golden ? V.gold : V.field;
			let v = 0.35 + f * 0.45 + t * 0.12;
			if (f < 0.12) v = 0.08; // contour edge
			else if (f > 0.9) v += 0.15;
			// Crop rows on golden bands.
			if (golden && (x + y * 2) % 4 === 0) v -= 0.12;
			// Atmospheric haze into the distance.
			let c = pick(p, v, x, y);
			const haze = clamp(1 - t * 2.2, 0, 1) * 0.55;
			if (haze > 0) c = c.map((ch, k) => ch + ([196, 222, 214][k] - ch) * haze);
			img.set(x, y, c);
		}
	// Far rail line with a little trestle over the river.
	for (let x = 0; x < w; x++) {
		const y = rail + Math.round(Math.sin(x * 0.01) * 1);
		img.set(x, y, V.dirt[1]);
		img.set(x, y + 1, V.dirt[0]);
		if (x % 3 === 0) img.set(x, y - 1, V.stone[2]);
	}
	// River: thin far end, wide foreground, brown dirt banks, sparkles.
	for (let y = skyline[240] + 2; y < h; y++) {
		const cx = riverX(y, h);
		const half = riverW(y, h) / 2;
		const bank = 1 + Math.round((y / h) * 2.2);
		for (let x = Math.floor(cx - half - bank); x <= cx + half + bank; x++) {
			const d = Math.abs(x + 0.5 - cx);
			if (d > half) {
				img.set(x, y, pick(V.dirt, 0.65 - (d - half) / bank * 0.5 + (x < cx ? 0.1 : -0.1), x, y));
				continue;
			}
			const u = d / Math.max(half, 0.5);
			let v = 0.78 - u * 0.45 + (y / h) * 0.05;
			if (noise(x * 0.6, y * 3, 5, 0, 14) > 0.72 && y % 2 === 0) v += 0.28;
			if (u > 0.82) v -= 0.18;
			let c = pick(V.water, v, x, y);
			const haze = clamp(1 - (y / h) * 2.2, 0, 1) * 0.45;
			if (haze > 0) c = c.map((ch, k) => ch + ([196, 232, 226][k] - ch) * haze);
			img.set(x, y, c);
		}
	}
	// Trestle where the rail crosses the river.
	{
		const cx = Math.round(riverX(rail, h));
		for (let x = cx - 5; x <= cx + 5; x++) img.set(x, rail + 2, V.timber[2]);
		for (let x = cx - 4; x <= cx + 4; x += 2) img.set(x, rail + 3, V.timber[1]);
	}
	// Small trees and hedges across the fields (no buildings).
	for (let i = 0; i < 90; i++) {
		const y = 26 + r() * (h - 50);
		const x = r() * w;
		const t = y / h;
		if (Math.abs(x - riverX(y, h)) < riverW(y, h) / 2 + 6 + t * 6) continue;
		const s = 1.5 + t * 4.5;
		if (r() < 0.4) pine(img, x, y, Math.round(3 + t * 9), i);
		else roundTree(img, x, y, s, 600 + i, 0.05);
	}
	// A distant stone bridge, then the hero arched cobblestone bridge in the foreground.
	stoneBridge(img, 64, h, 0.45);
	stoneBridge(img, 128, h, 1);
	return { img, rail };
}
function stoneBridge(img, y, h, s) {
	const cx = riverX(y, h);
	const half = riverW(y, h) / 2 + 3 + 6 * s;
	const deck = Math.round(5 * s + 2);
	const archH = Math.round(9 * s + 2);
	const x0 = Math.floor(cx - half);
	const x1 = Math.ceil(cx + half);
	for (let x = x0; x <= x1; x++) {
		const u = (x + 0.5 - cx) / half; // -1..1
		const hump = Math.round((1 - u * u) * 3 * s);
		const top = y - deck - hump;
		// Arch opening (one main arch, two side arches on the big bridge).
		const archCenters = s > 0.8 ? [[0, 0.42, 1], [-0.72, 0.2, 0.6], [0.72, 0.2, 0.6]] : [[0, 0.5, 1]];
		let archTop = Infinity;
		for (const [ac, aw, ah] of archCenters) {
			const du = (u - ac) / aw;
			if (Math.abs(du) < 1) archTop = Math.min(archTop, y + 2 - Math.round(Math.sqrt(1 - du * du) * archH * ah));
		}
		for (let yy = top; yy <= y + 2; yy++) {
			if (yy >= archTop) {
				// Shadowed underside of the arch.
				if (yy === archTop) img.set(x, yy, V.stone[0]);
				continue;
			}
			const row = Math.floor((yy - top) / 2);
			const off = row % 2 ? 1 : 0;
			let v = 0.6 + (hash2(Math.floor((x + off) / 3), row, 77) - 0.5) * 0.35 - u * 0.12;
			if ((yy - top) % 2 === 1 && s > 0.8) v -= 0.12;
			if ((x + off) % 3 === 0 && s > 0.8) v -= 0.15;
			if (yy === top) v = 0.92;
			if (yy === top + 1 && s > 0.8) v = 0.3; // parapet line
			if (yy === archTop - 1) v += 0.2; // voussoir rim
			img.set(x, yy, pick(V.stone, v, x, yy));
		}
	}
	// Moss tufts on the parapet.
	for (let x = x0; x <= x1; x += 4) if (hash2(x, y, 78) > 0.5) img.set(x, y - deck - Math.round((1 - ((x - cx) / half) ** 2) * 3 * s) - 1, V.grass[4]);
}

// ---------- side ridges with windmills ----------
const RIDGES = { w: 480, h: 130 };
function sideRidges() {
	const { w, h } = RIDGES;
	const img = new Img(w, h);
	const hubs = [];
	const towers = [];
	// Crest profile: high on the outer edges, falling steeply toward the centre.
	const crest = (x) => {
		const left = x < w / 2;
		const u = left ? x / (w / 2) : (w - x) / (w / 2); // 0 at edge, 1 at centre
		const base = 12 + Math.pow(u / 0.92, 3) * 150 + (noise(x, 0, 14, 0, left ? 21 : 22) - 0.5) * 6;
		return Math.round(base);
	};
	for (let x = 0; x < w; x++) {
		const top = crest(x);
		if (top >= h) continue;
		const left = x < w / 2;
		const u = left ? x / (w / 2) : (w - x) / (w / 2);
		for (let y = top; y < h; y++) {
			const depth = y - top;
			// Inner face: a brown cliff below a grassy lip; outer/top: terraced grass.
			const lip = 3 + noise(x, y, 6, 0, 23) * 3;
			const cliff = u > 0.42 && depth > lip && depth < lip + 9 + noise(x, 0, 9, 0, 28) * 6;
			if (cliff) {
				let v = 0.55 - depth * 0.006 + (noise(x, y, 3, 0, 24) - 0.5) * 0.4 + (left ? 0.08 : -0.08);
				if (noise(x * 2, y * 0.6, 4, 0, 25) > 0.7) v -= 0.25; // strata
				img.set(x, y, pick(V.rock, v, x, y));
			} else {
				const band = (y - top * 0.6) / 6;
				const f = band - Math.floor(band);
				let v = 0.45 + f * 0.35 - depth * 0.004 + (noise(x, y, 5, 0, 26) - 0.5) * 0.25;
				if (f < 0.1) v -= 0.25;
				img.set(x, y, pick(V.grass, v, x, y));
			}
		}
		// Grass lip with tufts.
		img.set(x, top - 1, pick(V.grass, 0.85, x, top));
		if (hash2(x, 1, 27) > 0.7) img.set(x, top - 2, V.grass[4]);
	}
	// Pines along the outer slopes.
	const r = rng(2727);
	for (let i = 0; i < 26; i++) {
		const left = i % 2 === 0;
		const x = left ? r() * 120 : w - r() * 120;
		const top = crest(x);
		if (top > h - 8) continue;
		pine(img, x, top + 4 + r() * 18, 6 + Math.round(r() * 6), i);
	}
	// Windmills on the high crests: two each side, inside the visible width.
	for (const x of [82, 128, 352, 398]) {
		const top = crest(x);
		const hgt = 24;
		const bw = 10;
		const tw = 6;
		const by = top + 3;
		for (let j = 0; j < hgt; j++) {
			const t = j / hgt;
			const half = (tw + (bw - tw) * t) / 2;
			for (let i = -Math.ceil(half); i <= Math.ceil(half); i++) {
				if (Math.abs(i) > half) continue;
				const u = (i + half) / (2 * half);
				let v = 0.75 - u * 0.5;
				if ((by - hgt + j) % 4 === 0) v -= 0.15;
				img.set(x + i, by - hgt + j, pick(V.plank, v, x + i, j));
			}
		}
		// Conical cap
		for (let j = 0; j < 6; j++) for (let i = -4 + Math.floor(j * 0.3); i <= 4 - Math.floor(j * 0.3); i++) if (Math.abs(i) <= j + 1) img.set(x + i, by - hgt - 5 + j, pick(V.roof, 0.7 - (i + 4) / 8 * 0.5, x + i, j));
		img.rect(x - 1, by - 6, 3, 5, V.timber[0]); // door
		img.rect(x - 1, by - 15, 2, 2, V.glass[2]); // window
		img.rect(x - 6, by, 13, 1, V.dirt[1]);
		hubs.push({ x: x + 0.5, y: by - hgt + 1 });
		towers.push(x);
	}
	return { img, hubs };
}

// ---------- foreground ledges with cottages ----------
const LEDGES = { w: 480, h: 120 };
function ledges() {
	const { w, h } = LEDGES;
	const img = new Img(w, h);
	const chimneys = [];
	const r = rng(919);
	// Two grassy hill ledges; the middle stays open for the vale's river and bridge.
	const top = (x) => {
		const left = x < w / 2;
		const u = left ? x / (w / 2) : (w - x) / (w / 2);
		return Math.round(44 + Math.pow(Math.max(0, u - 0.25) / 0.75, 2.2) * 140 + (noise(x, 0, 12, 0, 31) - 0.5) * 5);
	};
	for (let x = 0; x < w; x++) {
		const t0 = top(x);
		for (let y = t0; y < h; y++) {
			const depth = y - t0;
			let v = 0.55 - depth * 0.004 + (noise(x, y, 6, 0, 32) - 0.5) * 0.35 + (noise(x, y, 2, 0, 33) - 0.5) * 0.15;
			const sun = noise(x, y, 20, 0, 34);
			if (sun > 0.6) v += (sun - 0.6) * 0.8;
			img.set(x, y, pick(V.grass, v, x, y));
		}
		// Inner edge: thin dirt bank where the ledge drops toward the river.
		const u = x < w / 2 ? x / (w / 2) : (w - x) / (w / 2);
		if (u > 0.55) for (let j = 0; j < 3; j++) img.set(x, t0 + 1 + j, pick(V.dirt, 0.55 - j * 0.15, x, t0 + j));
		if (hash2(x, 2, 35) > 0.5) img.set(x, t0 - 1, V.grass[4]);
	}
	// Dirt paths from the cottages toward the bridge.
	const path = (x0, y0, x1, y1) => {
		for (let i = 0; i <= 60; i++) {
			const t = i / 60;
			const x = x0 + (x1 - x0) * t;
			const y = y0 + (y1 - y0) * t + Math.sin(t * Math.PI) * 4;
			for (let k = -2; k <= 2; k++) if (img.alpha(x + k, y)) img.set(x + k, y, pick(V.dirt, 0.7 + (Math.abs(k) === 2 ? -0.25 : 0), x + k, y));
		}
	};
	path(130, 92, 200, 112);
	path(352, 92, 282, 112);
	// Trees at the outer edges (behind the cottages).
	roundTree(img, 64, 64, 15, 41);
	roundTree(img, 44, 84, 12, 42, 0.05);
	roundTree(img, 418, 64, 15, 43);
	roundTree(img, 440, 86, 12, 44, 0.05);
	roundTree(img, 198, 74, 7, 45, 0.08);
	// Left: a big cottage and a smaller one behind it.
	chimneys.push(cottage(img, 150, 74, 34, 51, { doorAt: 0.58, gableAt: 0.3 }));
	chimneys.push(cottage(img, 82, 92, 56, 52, { doorAt: 0.66, gableAt: 0.12, chimneyAt: 0.8 }));
	// Right: a smaller cottage, then the big one.
	chimneys.push(cottage(img, 298, 74, 34, 53, { doorAt: 0.2, gableAt: 0.34, chimneyAt: 0.1 }));
	chimneys.push(cottage(img, 342, 92, 56, 54, { doorAt: 0.2, gableAt: 0.56, chimneyAt: 0.08 }));
	// Woodpile + well, fences, bushes and flowers.
	for (let j = 0; j < 4; j++) for (let i = 0; i < 6 - j; i++) img.ellipse(140 + i * 3 + j * 1.5, 90 - j * 2.5, 1.5, 1.2, j % 2 ? V.plank[3] : V.plank[2]);
	img.shade(400, 88, 410, 95, (x, y) => pick(V.stone, 0.6 - (x - 400) / 10 * 0.3 + ((y + (x % 2)) % 2 ? -0.15 : 0), x, y));
	img.rect(399, 80, 1, 8, V.timber[2]);
	img.rect(410, 80, 1, 8, V.timber[2]);
	img.rect(397, 79, 16, 2, V.roof[2]);
	fence(img, 60, 120, 104, 0.05);
	fence(img, 360, 420, 107, -0.05);
	fence(img, 186, 210, 92, 0.2);
	fence(img, 270, 294, 97, -0.2);
	for (const [x, y, s] of [[124, 98, 4], [214, 100, 4], [262, 103, 4], [334, 98, 5], [30, 110, 6], [452, 110, 6], [176, 82, 3], [312, 84, 3]]) bush(img, x, y, s, x);
	for (let i = 0; i < 40; i++) {
		const x = r() * w;
		const y = 80 + r() * 38;
		if (!img.alpha(x, y)) continue;
		img.set(x, y, hex(["#F06A8A", "#FFD34E", "#FFFFFF", "#C7A6FF"][i % 4]));
	}
	return { img, chimneys };
}

// Soft diagonal golden sunbeams over the valley (top right to bottom left, dithered alpha).
function valeBeams(w, h) {
	const img = new Img(w, h);
	const gold = hex("#FFE3A0");
	const beams = [[120, 18, 0.16], [205, 10, 0.13], [262, 26, 0.17], [340, 12, 0.13], [420, 20, 0.15]];
	for (let y = 0; y < h; y++)
		for (let x = 0; x < w; x++) {
			let a = 0;
			for (const [x0, bw, peak] of beams) {
				const d = Math.abs(x + 0.5 - (x0 - y * 0.38)) / (bw / 2);
				if (d < 1) a = Math.max(a, peak * (1 - d * d));
			}
			const fade = clamp(y / 30, 0, 1) * Math.pow(clamp((h - y) / (h * 0.7), 0, 1), 0.8);
			const t = BAYER[y % 4][x % 4];
			const q = Math.floor(clamp(a * fade, 0, 1) * 10 + t) / 10;
			if (q > 0) img.set(x, y, gold, Math.round(q * 255));
		}
	return img;
}

// A smaller distant train (the valley train runs along the far rail line).
function smallTrain() {
	const img = new Img(26, 7);
	const car = (x, col) => {
		img.rect(x, 2, 6, 4, hex(col));
		img.rect(x, 2, 6, 1, V.stone[4]);
		img.set(x + 1, 3, V.glass[3]);
		img.set(x + 4, 3, V.glass[3]);
		img.set(x + 1, 6, V.stone[0]);
		img.set(x + 4, 6, V.stone[0]);
	};
	car(0, "#7A2E34");
	car(7, "#2F4F7A");
	img.rect(14, 2, 9, 4, hex("#2B2B33"));
	img.rect(15, 0, 2, 2, hex("#2B2B33"));
	img.rect(19, 1, 3, 1, hex("#5B3A2A"));
	img.set(23, 4, hex("#FFE38A"));
	img.set(15, 6, V.stone[0]);
	img.set(20, 6, V.stone[0]);
	return img;
}

module.exports = { V, vale, VALE, sideRidges, RIDGES, ledges, LEDGES, valeBeams, smallTrain };
