// Tiny raster toolkit for Noillirk's pixel-art world layers: an RGBA canvas with horizontal wrap,
// ordered dithering, periodic value noise, shaded foliage/cloud blobs and a dependency-free PNG
// encoder (zlib from Node core). Everything is deterministic (seeded) so re-running gen.js
// reproduces the exact same atlases.
"use strict";
const zlib = require("zlib");

// ---------- PNG ----------
const CRC = new Uint32Array(256);
for (let n = 0; n < 256; n++) {
	let c = n;
	for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
	CRC[n] = c >>> 0;
}
function crc32(buf) {
	let c = 0xffffffff;
	for (let i = 0; i < buf.length; i++) c = CRC[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
	return (c ^ 0xffffffff) >>> 0;
}
function chunk(type, data) {
	const len = Buffer.alloc(4);
	len.writeUInt32BE(data.length);
	const td = Buffer.concat([Buffer.from(type, "ascii"), data]);
	const crc = Buffer.alloc(4);
	crc.writeUInt32BE(crc32(td));
	return Buffer.concat([len, td, crc]);
}
function encodePNG(w, h, rgba) {
	const ihdr = Buffer.alloc(13);
	ihdr.writeUInt32BE(w, 0);
	ihdr.writeUInt32BE(h, 4);
	ihdr[8] = 8;
	ihdr[9] = 6;
	const raw = Buffer.alloc((w * 4 + 1) * h);
	for (let y = 0; y < h; y++) {
		raw[y * (w * 4 + 1)] = 0;
		Buffer.from(rgba.buffer, rgba.byteOffset + y * w * 4, w * 4).copy(raw, y * (w * 4 + 1) + 1);
	}
	return Buffer.concat([
		Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
		chunk("IHDR", ihdr),
		chunk("IDAT", zlib.deflateSync(raw, { level: 9 })),
		chunk("IEND", Buffer.alloc(0)),
	]);
}

// ---------- helpers ----------
function hex(h) {
	h = h.replace("#", "");
	return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16)];
}
const pal = (...hs) => hs.map(hex);
function rng(seed) {
	let a = seed >>> 0;
	return function () {
		a = (a + 0x6d2b79f5) >>> 0;
		let t = a;
		t = Math.imul(t ^ (t >>> 15), t | 1);
		t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
}
const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
const BAYER = [
	[0, 8, 2, 10],
	[12, 4, 14, 6],
	[3, 11, 1, 9],
	[15, 7, 13, 5],
].map((r) => r.map((v) => (v + 0.5) / 16));
// Palette pick with ordered dither between neighbouring shades.
function pick(p, v, x, y) {
	x = Math.floor(x);
	y = Math.floor(y);
	v = clamp(v, 0, 0.9999) * (p.length - 1);
	const i = Math.floor(v);
	const f = v - i;
	return p[Math.min(p.length - 1, i + (f > BAYER[((y % 4) + 4) % 4][((x % 4) + 4) % 4] ? 1 : 0))];
}
function hash2(x, y, s) {
	let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 2147483647)) | 0;
	h = Math.imul(h ^ (h >>> 13), 1274126177);
	return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}
// Value noise, periodic in x with period `px` cells (so wrapped layers tile seamlessly).
function noise(x, y, cell, px, seed) {
	const gx = x / cell;
	const gy = y / cell;
	const x0 = Math.floor(gx);
	const y0 = Math.floor(gy);
	const fx = gx - x0;
	const fy = gy - y0;
	const sx = fx * fx * (3 - 2 * fx);
	const sy = fy * fy * (3 - 2 * fy);
	const w = (i) => (px ? ((i % px) + px) % px : i);
	const a = hash2(w(x0), y0, seed);
	const b = hash2(w(x0 + 1), y0, seed);
	const c = hash2(w(x0), y0 + 1, seed);
	const d = hash2(w(x0 + 1), y0 + 1, seed);
	return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy;
}

class Img {
	constructor(w, h, wrap) {
		this.w = w;
		this.h = h;
		this.wrap = !!wrap;
		this.d = new Uint8ClampedArray(w * h * 4);
	}
	idx(x, y) {
		x = Math.floor(x);
		y = Math.floor(y);
		if (this.wrap) x = ((x % this.w) + this.w) % this.w;
		if (x < 0 || y < 0 || x >= this.w || y >= this.h) return -1;
		return (y * this.w + x) * 4;
	}
	set(x, y, c, a = 255) {
		const i = this.idx(x, y);
		if (i < 0 || !c) return;
		if (a >= 255) {
			this.d[i] = c[0];
			this.d[i + 1] = c[1];
			this.d[i + 2] = c[2];
			this.d[i + 3] = 255;
			return;
		}
		const sa = a / 255;
		const da = this.d[i + 3] / 255;
		const oa = sa + da * (1 - sa);
		if (oa <= 0) return;
		for (let k = 0; k < 3; k++) this.d[i + k] = (c[k] * sa + this.d[i + k] * da * (1 - sa)) / oa;
		this.d[i + 3] = oa * 255;
	}
	alpha(x, y) {
		const i = this.idx(x, y);
		return i < 0 ? 0 : this.d[i + 3];
	}
	get(x, y) {
		const i = this.idx(x, y);
		return i < 0 ? null : [this.d[i], this.d[i + 1], this.d[i + 2], this.d[i + 3]];
	}
	clear(x, y) {
		const i = this.idx(x, y);
		if (i >= 0) this.d[i + 3] = 0, (this.d[i] = this.d[i + 1] = this.d[i + 2] = 0);
	}
	rect(x, y, w, h, c, a) {
		for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) this.set(x + i, y + j, c, a);
	}
	// Fill any pixel set by shader(x, y) -> colour | null inside the bounding box.
	shade(x0, y0, x1, y1, fn) {
		for (let y = Math.floor(y0); y <= y1; y++)
			for (let x = Math.floor(x0); x <= x1; x++) {
				const c = fn(x, y);
				if (c) this.set(x, y, c.c || c, c.a);
			}
	}
	ellipse(cx, cy, rx, ry, c, a) {
		this.shade(cx - rx, cy - ry, cx + rx, cy + ry, (x, y) => {
			const dx = (x + 0.5 - cx) / rx;
			const dy = (y + 0.5 - cy) / ry;
			return dx * dx + dy * dy <= 1 ? (a !== undefined ? { c, a } : c) : null;
		});
	}
	line(x0, y0, x1, y1, c, a) {
		const n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1);
		for (let i = 0; i <= n; i++) this.set(Math.round(x0 + ((x1 - x0) * i) / n), Math.round(y0 + ((y1 - y0) * i) / n), c, a);
	}
	poly(points, c) {
		let y0 = Infinity;
		let y1 = -Infinity;
		for (const [, y] of points) (y0 = Math.min(y0, y)), (y1 = Math.max(y1, y));
		for (let y = Math.floor(y0); y <= y1; y++) {
			const xs = [];
			for (let i = 0; i < points.length; i++) {
				const [ax, ay] = points[i];
				const [bx, by] = points[(i + 1) % points.length];
				if (ay <= y + 0.5 !== by <= y + 0.5) xs.push(ax + ((y + 0.5 - ay) / (by - ay)) * (bx - ax));
			}
			xs.sort((a, b) => a - b);
			for (let i = 0; i + 1 < xs.length; i += 2)
				for (let x = Math.round(xs[i]); x < Math.round(xs[i + 1]); x++) this.set(x, y, typeof c === "function" ? c(x, y) : c);
		}
	}
	// Darken the transparent-adjacent rim (1px outline) with `c`, only where `test` passes.
	outline(c, test) {
		const add = [];
		for (let y = 0; y < this.h; y++)
			for (let x = 0; x < this.w; x++) {
				if (this.alpha(x, y) > 0) continue;
				for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
					if (this.alpha(x + dx, y + dy) > 200 && (!test || test(x, y))) {
						add.push([x, y]);
						break;
					}
				}
			}
		for (const [x, y] of add) this.set(x, y, c);
	}
	mirror() {
		const m = new Img(this.w, this.h, this.wrap);
		for (let y = 0; y < this.h; y++)
			for (let x = 0; x < this.w; x++) {
				const s = (y * this.w + x) * 4;
				const t = (y * this.w + (this.w - 1 - x)) * 4;
				for (let k = 0; k < 4; k++) m.d[t + k] = this.d[s + k];
			}
		return m;
	}
	blit(src, dx, dy, opts = {}) {
		for (let y = 0; y < src.h; y++)
			for (let x = 0; x < src.w; x++) {
				const s = (y * src.w + x) * 4;
				let a = src.d[s + 3] * (opts.alpha ?? 1);
				if (a <= 0) continue;
				let c = [src.d[s], src.d[s + 1], src.d[s + 2]];
				if (opts.tint) c = c.map((v, k) => (v * opts.tint[k]) / 255);
				if (opts.clip && (dy + y < opts.clip[0] || dy + y >= opts.clip[1])) continue;
				this.set(dx + x, dy + y, c, a);
			}
	}
	png() {
		return encodePNG(this.w, this.h, this.d);
	}
}

// A soft, leafy, lit blob: shade index from a top-left light, bumpy rim, speckled texture.
function blob(img, cx, cy, r, p, o = {}) {
	const lx = o.lx ?? -0.45;
	const ly = o.ly ?? -0.9;
	const bump = o.bump ?? 0.18;
	const seed = o.seed ?? 1;
	const ry = r * (o.squash ?? 1);
	img.shade(cx - r - 2, cy - ry - 2, cx + r + 2, cy + ry + 2, (x, y) => {
		const dx = (x + 0.5 - cx) / r;
		const dy = (y + 0.5 - cy) / ry;
		const ang = Math.atan2(dy, dx);
		const edge = 1 - bump + bump * hash2(Math.floor((ang + 4) * (o.lobes ?? 5)), seed, 9);
		const d2 = dx * dx + dy * dy;
		if (d2 > edge * edge) return null;
		if (o.flatBottom !== undefined && dy > o.flatBottom) return null;
		let v = 0.55 + 0.5 * -(dx * lx + dy * ly) - 0.25 * Math.max(0, d2 - 0.55);
		v += (hash2(x, y, seed) - 0.5) * (o.grain ?? 0.22);
		v = v * (o.range ?? 1) + (o.base ?? 0);
		return pick(p, v, x, y);
	});
}

module.exports = { Img, hex, pal, rng, clamp, pick, noise, hash2, blob, BAYER, encodePNG };
