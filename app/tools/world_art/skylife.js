// Painters for the living sky over the Sunlit Windmill & Waterfall Valley (~280 m - 1,050 m):
//   balloon - striped 16-bit hot-air balloons (ink outline, upper-left light, ropes and a wicker basket)
//   biplane - a red double-wing propeller biplane, two frames (spinning propeller), flying right
//   kite    - diamond kites with cross spars, two-tone panels
//   bird    - a tiny soaring bird, two frames (wings up / wings down)
// Everything is lit from the upper left like the valley and outlined with a dark ink.
"use strict";
const { Img, hex, pal, clamp, pick, hash2 } = require("./raster");

const INK = hex("#2A1E2E");
const ROPE = hex("#6B4E3A");
const WICKER = pal("#5A3A22", "#7E5530", "#A87440", "#C99A5C");

// Outline every transparent pixel that touches a painted one (4-neighbour), in ink.
function ink(img, colour = INK) {
	const add = [];
	for (let y = 0; y < img.h; y++)
		for (let x = 0; x < img.w; x++) {
			if (img.alpha(x, y)) continue;
			if (img.alpha(x - 1, y) || img.alpha(x + 1, y) || img.alpha(x, y - 1) || img.alpha(x, y + 1)) add.push([x, y]);
		}
	for (const [x, y] of add) img.set(x, y, colour);
	return img;
}

// stripes: array of 4-tone palettes (dark -> light) cycled across the envelope.
function balloon(stripes, ew, eh, seed) {
	const w = ew + 2;
	const basketW = Math.max(3, Math.round(ew * 0.34));
	const h = eh + Math.round(eh * 0.26) + 3;
	const img = new Img(w, h);
	const cx = w / 2;
	const cy = 1 + eh * 0.45;
	const rx = ew / 2;
	const ry = eh * 0.47;
	const pals = stripes.map((s) => pal(...s));
	const n = pals.length * 2;
	const env = new Img(w, h);
	env.shade(0, 0, w - 1, eh + 1, (x, y) => {
		const dx = (x + 0.5 - cx) / rx;
		const dy = (y + 0.5 - cy) / ry;
		const taper = dy > 0 ? 1 - dy * 0.5 : 1;
		if (dx * dx + dy * dy > 1 || Math.abs(dx) > taper) return null;
		const a = Math.asin(clamp(dx / Math.max(0.2, taper), -1, 1)) / Math.PI + 0.5;
		const s = Math.floor(a * n) % pals.length;
		// Upper-left sun: brighter on the left, a little toward the crown.
		const nz = Math.sqrt(Math.max(0, 1 - dx * dx - dy * dy));
		let v = 0.55 - dx * 0.34 - dy * 0.22 + nz * 0.12 + (hash2(x, y, seed) - 0.5) * 0.05;
		if (dx < -0.35 && dy < -0.2 && dx * dx + dy * dy > 0.55) v += 0.18; // rim highlight
		return pick(pals[s], v, x, y);
	});
	for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const c = env.get(x, y); if (c[3]) img.set(x, y, c); }
	ink(img);
	// Mouth band, ropes, basket.
	const mouthY = Math.round(cy + ry * 0.98);
	const bx0 = Math.round(cx - basketW / 2);
	const by = h - 4;
	for (let x = bx0; x < bx0 + basketW; x++) img.set(x, mouthY, pick(pals[0], 0.15, x, mouthY));
	for (let y = mouthY + 1; y < by; y++) {
		img.set(bx0, y, ROPE);
		img.set(bx0 + basketW - 1, y, ROPE);
	}
	for (let y = by; y < h - 1; y++) for (let x = bx0; x < bx0 + basketW; x++) img.set(x, y, WICKER[y === by ? 3 : x === bx0 + basketW - 1 ? 0 : 2]);
	for (let x = bx0 - 1; x <= bx0 + basketW; x++) img.set(x, h - 1, INK);
	img.set(bx0 - 1, by, INK);
	img.set(bx0 - 1, by + 1, INK);
	img.set(bx0 + basketW, by, INK);
	img.set(bx0 + basketW, by + 1, INK);
	return img;
}

// A red biplane flying right; frame 0/1 differ in the propeller blade. Two separate wings (open sky
// between them, crossed by struts), a slim fuselage, tail fin, pilot, cream cowling and wheels.
const PLANE = { w: 32, h: 17 };
function biplaneFrame(f) {
	const img = new Img(PLANE.w, PLANE.h);
	const red = pal("#6E1420", "#9C2028", "#C8323A", "#E8524C", "#FF8270");
	const cream = pal("#B8A070", "#E2CC98", "#FFF0CC");
	const dark = hex("#3A2A30");
	// Upper wing (rows 2-3) and lower wing (rows 11-12).
	for (let x = 9; x <= 24; x++) { img.set(x, 2, red[4]); img.set(x, 3, red[2]); }
	for (let x = 11; x <= 23; x++) { img.set(x, 11, red[3]); img.set(x, 12, red[1]); }
	// Slim fuselage (rows 7-9) tapering to the tail.
	for (let x = 4; x <= 26; x++) {
		const t = (x - 4) / 22;
		const top = t < 0.3 ? 8 : 7;
		for (let y = top; y <= (t < 0.2 ? 8 : 9); y++) img.set(x, y, pick(red, y === 7 || (top === 8 && y === 8) ? 0.9 : y === 8 ? 0.6 : 0.3, x, y));
	}
	// Tail fin and stabiliser.
	for (let y = 4; y <= 7; y++) for (let x = 3; x <= 5 - (y - 4) * 0.3; x++) img.set(x, y, pick(red, 0.75, x, y));
	for (let x = 2; x <= 7; x++) img.set(x, 9, red[1]);
	// Interplane struts and cabane.
	for (const sx of [12, 21]) for (let y = 4; y <= 10; y++) img.set(sx, y, dark);
	// Pilot in the cockpit.
	img.set(16, 6, cream[2]);
	img.set(17, 6, cream[1]);
	img.set(16, 5, hex("#5A3A22"));
	img.set(17, 5, hex("#5A3A22"));
	// Cream cowling.
	for (let y = 7; y <= 9; y++) { img.set(27, y, cream[2]); img.set(28, y, cream[0]); }
	// Landing gear.
	img.set(18, 13, dark);
	img.set(19, 14, dark);
	img.set(18, 15, dark);
	img.set(19, 15, dark);
	ink(img);
	// Propeller over the ink: a long blade or a short blurred one.
	const px = 30;
	if (f === 0) for (let y = 3; y <= 13; y++) img.set(px, y, y === 8 ? dark : hex("#8C7E70"));
	else for (let y = 6; y <= 10; y++) img.set(px, y, y === 8 ? dark : hex("#D8CEC0"));
	img.set(px - 1, 8, dark);
	return img;
}
function biplane() {
	const strip = new Img(PLANE.w * 2, PLANE.h);
	for (let f = 0; f < 2; f++) strip.blit(biplaneFrame(f), f * PLANE.w, 0);
	return strip;
}

// Diamond kite (10 x 13): four panels in two tones, dark cross spars, ink rim.
function kite(a, b) {
	const w = 11;
	const h = 14;
	const img = new Img(w, h);
	const pa = pal(...a);
	const pb = pal(...b);
	const cx = 5;
	const cy = 5;
	for (let y = 0; y < h; y++)
		for (let x = 0; x < w; x++) {
			const dx = x - cx;
			const dy = y - cy;
			const reach = dy < 0 ? 5 + dy : 5 - dy * (5 / 8);
			if (Math.abs(dx) > reach || y > 13 || dy < -5) continue;
			const left = dx < 0;
			const top = dy < 0;
			const p = left === top ? pa : pb;
			img.set(x, y, pick(p, (left ? 0.72 : 0.42) + (top ? 0.1 : -0.05), x, y));
		}
	for (let y = 0; y <= 12; y++) img.set(cx, y, hex("#4A3A3A"));
	for (let x = 1; x <= 9; x++) img.set(x, cy, hex("#4A3A3A"));
	return ink(img);
}

// A tiny bird, 2 frames (7 x 4 each): wings up (a soft V) and wings down.
function bird() {
	const strip = new Img(14, 4);
	const c = hex("#2E3048");
	const up = [[0, 0], [1, 1], [2, 2], [3, 2], [4, 2], [5, 1], [6, 0], [3, 3]];
	const down = [[0, 2], [1, 1], [2, 1], [3, 1], [4, 1], [5, 1], [6, 2], [3, 2]];
	for (const [x, y] of up) strip.set(x, y, c);
	for (const [x, y] of down) strip.set(7 + x, y, c);
	return strip;
}

// A distant bird, 2 frames (5 x 3 each), a cooler hazy ink: the far flocks read smaller and further away.
function birdFar() {
	const strip = new Img(10, 3);
	const c = hex("#4C5272");
	const up = [[0, 0], [1, 1], [2, 2], [3, 1], [4, 0]];
	const down = [[0, 1], [1, 1], [2, 1], [3, 1], [4, 1], [2, 2]];
	for (const [x, y] of up) strip.set(x, y, c);
	for (const [x, y] of down) strip.set(5 + x, y, c);
	return strip;
}

module.exports = { balloon, biplane, PLANE, kite, bird, birdFar };
