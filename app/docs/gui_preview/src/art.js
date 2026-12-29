// Noillirk GUI art kit: one shape language, five materials. Everything is drawn on a whole-pixel grid (cells), so
// nothing can be blurry or hang loose. Used by index.html; the same data can later be turned into native Luau frames.
'use strict';
const M = 24; // free cells around a piece for its ornaments
let seed = 1;
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const NAVY = '#141e30', NAVY_LO = '#101827', NAVY_HI = '#1a2740';

class Art {
	constructor(w, h) { this.w = w; this.h = h; this.W = w + 2 * M; this.H = h + 2 * M; this.p = Array(this.W * this.H).fill(null); }
	set(x, y, c) { x += M; y += M; if (x >= 0 && y >= 0 && x < this.W && y < this.H) this.p[y * this.W + x] = c; }
	get(x, y) { x += M; y += M; return x < 0 || y < 0 || x >= this.W || y >= this.H ? null : this.p[y * this.W + x]; }
	rect(x, y, w, h, c) { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) this.set(x + i, y + j, typeof c === 'function' ? c(i, j) : c); }
	oct(x, y, w, h, k, c) { for (let j = 0; j < h; j++) { const d = Math.max(0, k - Math.min(j, h - 1 - j)); for (let i = d; i < w - d; i++) this.set(x + i, y + j, typeof c === 'function' ? c(i, j) : c); } }
	sprite(rows, x, y, pal, flip) { const n = rows[0].length; rows.forEach((r, j) => { if (r.length !== n) throw new Error(`row ${j} "${r}" ${r.length}!=${n}`); [...r].forEach((c, i) => { if (c !== '.') { if (!pal[c]) throw new Error('no colour ' + c); this.set(x + (flip ? n - 1 - i : i), y + j, pal[c]); } }); }); }
	canvas() { const c = document.createElement('canvas'); c.width = this.W; c.height = this.H; const g = c.getContext('2d'); for (let y = 0; y < this.H; y++) for (let x = 0; x < this.W;) { const v = this.p[y * this.W + x]; let e = x + 1; while (e < this.W && this.p[y * this.W + e] === v) e++; if (v) { g.fillStyle = v; g.fillRect(x, y, e - x, 1); } x = e; } return c; }
	// Paints soft shapes with a one-cell dark outline around them (never over what the shape itself covers).
	blob(map, line) { for (const k of map.keys()) { const [x, y] = k.split(',').map(Number); for (const [p, q] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (!map.has((x + p) + ',' + (y + q))) this.set(x + p, y + q, line); } for (const [k, c] of map) { const [x, y] = k.split(',').map(Number); this.set(x, y, c); } }
}

const RIVET = ['.KKK.', 'KhyyK', 'KyyoK', 'KyooK', '.KKK.'];
const GOLD = { h: '#fff0a0', y: '#ffd24d', o: '#d48a1c' };
const THEMES = {
	forest: { kind: 'wood', label: 'Forest', K: '#1c0e08', hi: '#e39c3c', lt: '#bd7029', md: '#8d4a1e', dk: '#643117', sh: '#42200f', bp: '#a35826', trim: ['#d58736', '#9b5726', '#733c1a'], stud: GOLD, accent: '#a6e05a', title: '#ffe9b8' },
	village: { kind: 'timber', label: 'Village', K: '#2a160c', hi: '#ffdf97', lt: '#eab25a', md: '#c98336', dk: '#955824', sh: '#643717', bp: '#dc9a48', trim: ['#fff1d6', '#e2c79a', '#a9835a'], stud: { h: '#ffffff', y: '#f0d9b0', o: '#a9835a' }, accent: '#ffc08a', title: '#fff1d6' },
	mountains: { kind: 'stone', label: 'Mountains', K: '#1b1e36', hi: '#dfe7fb', lt: '#a5b0d2', md: '#7f89ad', dk: '#5c6489', sh: '#3f4569', bp: '#939dc1', trim: ['#cfe9ff', '#8db4e2', '#4d6da6'], stud: { h: '#ffffff', y: '#a8e4ff', o: '#4f9fdc' }, accent: '#a8e4ff', title: '#eaf6ff' },
	aurora: { kind: 'crystal', label: 'Aurora sky', K: '#0a0e2c', hi: '#a9b8ff', lt: '#5a6cd6', md: '#36449c', dk: '#262f74', sh: '#191f52', bp: '#4354b4', trim: ['#7df5d6', '#3aa9a8', '#2a4f8c'], stud: { h: '#ffffff', y: '#7df5d6', o: '#2fa39c' }, accent: '#7df5d6', title: '#d9fff4' },
	space: { kind: 'moon', label: 'Space', K: '#0c0c1e', hi: '#fbf7ff', lt: '#cfc8e6', md: '#a49cc6', dk: '#756e9c', sh: '#4d4775', bp: '#b8b0d8', trim: ['#ffe28a', '#e0a93c', '#8d5f1f'], stud: GOLD, accent: '#ffd97a', title: '#fff3cf' },
};
const AUR = ['#5ff0c0', '#4fe3d6', '#58c4f2', '#7f9dff', '#a884ff', '#d07af0'];
const aur = (t, x = 0) => { const v = ((t % 1) + 1) % 1 * (AUR.length * 2 - 2), k = v > AUR.length - 1 ? AUR.length * 2 - 2 - v : v; const i = Math.floor(k), f = k - i; return AUR[Math.min(AUR.length - 1, f > (x % 2 ? .65 : .35) ? i + 1 : i)]; };

// ---- materials -------------------------------------------------------------------------------------------------
function beam(a, x, y, w, h, T, plain) {
	const kind = T.kind;
	a.oct(x, y, w, h, 1, T.K);
	const n = h - 2, row = j => j === 0 ? T.hi : j === 1 && n > 3 ? T.lt : j === n - 1 ? T.sh : j === n - 2 && n > 4 ? T.dk : T.md;
	a.rect(x + 1, y + 1, w - 2, n, (i, j) => row(j));
	if (kind === 'wood' || kind === 'timber') {
		if (n > 3) for (let i = x + 3; i < x + w - 7;) { const l = 3 + (rnd() * 6 | 0), r = y + 3 + (rnd() * Math.max(1, n - 4) | 0); a.rect(i, r, Math.min(l, x + w - 2 - i), 1, rnd() < .55 ? T.dk : T.bp); i += l + 2 + (rnd() * 6 | 0); }
		if (!plain) for (let i = x + 15 + (rnd() * 8 | 0); i < x + w - 9; i += 20 + (rnd() * 10 | 0)) a.rect(i, y + 2, 1, n - 1, T.sh);
	} else if (kind === 'stone') {
		for (let i = x + 1; i < x + w - 1;) { let l = 9 + (rnd() * 8 | 0); if (x + w - 1 - i - l < 6) l = x + w - 1 - i; a.rect(i, y + 1, 1, n, T.lt); if (i + l < x + w - 1) a.rect(i + l - 1, y + 1, 1, n, T.K); a.rect(i + l - 2, y + 2, 1, n - 1, T.dk); if (n > 3) for (let k = 0; k < l / 4; k++) a.set(i + 2 + (rnd() * Math.max(1, l - 5) | 0), y + 3 + (rnd() * Math.max(1, n - 4) | 0), rnd() < .5 ? T.bp : T.dk); i += l; }
	} else if (kind === 'crystal') {
		const m = y + 1 + (n >> 1); a.rect(x + 3, m, w - 6, 1, i => aur(i / 90, i)); if (n > 4) { a.rect(x + 3, m + 1, w - 6, 1, T.sh); }
		for (let i = x + 9 + (rnd() * 8 | 0); i < x + w - 6; i += 16 + (rnd() * 14 | 0)) a.set(i, y + 2, '#ffffff');
	} else {
		for (let i = x + 5 + (rnd() * 8 | 0); i < x + w - 8; i += 13 + (rnd() * 14 | 0)) crater(a, i, y + 2 + (rnd() * Math.max(1, n - 4) | 0), n > 5 ? 2 + (rnd() * 2 | 0) : 1, T);
	}
}
function crater(a, x, y, r, T) { if (r < 2) { a.rect(x, y, 2, 1, T.sh); a.rect(x, y + 1, 2, 1, T.hi); return; } a.rect(x + 1, y, r + 1, 1, T.sh); a.rect(x, y + 1, r + 3, 1, T.dk); a.set(x, y + 1, T.sh); a.rect(x + 1, y + 2, r + 1, 1, T.hi); }
function post(a, x, y, w, h, T, right) {
	a.rect(x, y, w, h, T.K);
	const n = w - 2;
	if (T.kind === 'timber') { // field-stone pillars, like the windmill's base
		const S = right ? ['#c3c0b8', '#969289', '#716d68'] : ['#dedbd2', '#aaa69d', '#7d7973'];
		for (let j = y; j < y + h;) { let l = 4 + (rnd() * 3 | 0); if (y + h - j - l < 3) l = y + h - j; const split = n > 4 && rnd() < .55 ? 2 + (rnd() * (n - 4) | 0) : 0; const st = (u, v) => { a.rect(u, j, v, l - 1, S[1]); a.rect(u, j, v, 1, S[0]); a.rect(u, j + l - 2, v, 1, S[2]); }; if (split) { st(x + 1, split); st(x + 2 + split, n - split - 1); } else st(x + 1, n); j += l; }
		return;
	}
	const c = i => right ? (i === 0 ? T.md : i === n - 1 ? T.sh : T.dk) : (i === 0 ? T.lt : i === n - 1 ? T.dk : T.md);
	a.rect(x + 1, y, n, h, i => c(i));
	if (T.kind === 'wood') for (let j = y + 6; j < y + h - 3; j += 8 + (rnd() * 6 | 0)) { a.rect(x + 1, j, n, 1, T.sh); a.rect(x + 2, j + 1, n - 1, 1, right ? T.md : T.bp); }
	else if (T.kind === 'stone') for (let j = y + 5 + (rnd() * 4 | 0); j < y + h - 3; j += 8 + (rnd() * 5 | 0)) { a.rect(x + 1, j, n, 1, T.K); a.rect(x + 1, j + 1, n, 1, right ? T.bp : T.hi); }
	else if (T.kind === 'crystal') a.rect(x + 1 + (n >> 1), y + 2, 1, h - 4, (i, j) => aur(j / 70 + .3, j));
	else for (let j = y + 5 + (rnd() * 5 | 0); j < y + h - 6; j += 12 + (rnd() * 9 | 0)) crater(a, x + 1, j, n > 4 ? 1 : 1, T);
}
const fillNavy = (w, h) => (i, j) => j < 1 ? NAVY_LO : j > h - 3 ? NAVY_HI : NAVY;

// ---- ornaments -------------------------------------------------------------------------------------------------
function moss(a, x, y, n, drip = 4) {
	const m = new Map(), P = ['#d6ee3a', '#9fd021', '#6aa81a', '#3f7a14']; let u = 1, d = 1;
	for (let i = 0; i < n; i++) { const e = Math.min(i, n - 1 - i); u = Math.min(e, 2, Math.max(1, u + (rnd() * 3 | 0) - 1)); d = Math.min(e, Math.max(0, rnd() < .3 ? 1 + (rnd() * drip | 0) : d - 1)); const t = y - u, b = y + d; for (let j = t; j <= b; j++) { const f = (j - t) / (b - t + 1); let c = j === t ? 0 : f < .45 ? 1 : f < .8 ? 2 : 3; if (j === b && b > t) c = 3; m.set((x + i) + ',' + j, P[c]); } }
	a.blob(m, '#14260d');
}
function snow(a, x, y, n, thick = 2, drip = 2) {
	const m = new Map(); let u = 1, d = 0;
	for (let i = 0; i < n; i++) { const e = Math.min(i, n - 1 - i); if (i % 3 === 0) u = Math.max(1, Math.min(thick, u + (rnd() * 3 | 0) - 1)); if (i % 2 === 0) d = rnd() < .35 ? 1 + (rnd() * drip | 0) : Math.max(0, d - 1); const t = y - Math.min(u, e), b = y + Math.min(d, e); for (let j = t; j <= b; j++) m.set((x + i) + ',' + j, j === t ? '#ffffff' : j === b && b > y ? '#a9bdea' : '#e4eeff'); }
	a.blob(m, '#38446e');
}
function icicles(a, x, y, n, max = 6) {
	const m = new Map();
	for (let i = 1; i < n - 3;) { const l = 2 + (rnd() * (max - 1) | 0), w = l > 3 ? 3 : 2; for (let j = 0; j < l; j++) { const k = w === 3 ? (j < l / 2 ? 3 : 1) : (j < l - 1 ? 2 : 1), o = w === 3 && k === 1 ? 1 : 0; for (let q = 0; q < k; q++) m.set((x + i + o + q) + ',' + (y + j), q === 0 ? '#f2fcff' : q === 1 ? '#aee2fb' : '#6fb2e6'); } i += w + 1 + (rnd() * 5 | 0); }
	a.blob(m, '#2d4a7c');
}
function awning(a, x, y, w, c1 = '#e8503f', c2 = '#fff1d6', h = 8) {
	const S = { [c1]: [c1, '#b83429', '#ff8a6c'], [c2]: [c2, '#d9bd92', '#ffffff'] }, sw = 7, K = '#2a160c';
	const n = Math.max(1, Math.round(w / sw)), at = i => Math.round(i * w / n);
	a.rect(x - 1, y - 1, w + 2, h - 2, K);
	for (let s = 0; s < n; s++) { const l = at(s), r = at(s + 1), c = S[s % 2 ? c2 : c1]; for (let i = l; i < r; i++) { const edge = Math.min(i - l, r - 1 - i), b = h - (edge === 0 ? 3 : edge === 1 ? 2 : 1); for (let j = 0; j < b; j++) a.set(x + i, y + j, j === 0 ? c[2] : j >= b - 2 ? c[1] : c[0]); a.set(x + i, y + b, K); if (edge === 0) a.set(x + i, y + b, K); } a.rect(x + l, y + h - 3, 1, 1, K); }
	a.rect(x - 1, y - 1, 1, h - 2, K); a.rect(x + w, y - 1, 1, h - 2, K);
}
function shard(a, m, x, base, h, w, c) { // pointed crystal: lit left face, dark right face
	for (let j = 0; j < h; j++) { const k = Math.min(w, 1 + j), o = (w - k) >> 1; for (let i = 0; i < k; i++) m.set((x + o + i) + ',' + (base - h + j), i < k / 3 ? c[0] : i < k * 2 / 3 ? c[1] : c[2]); }
}
const TEAL = ['#d8fff4', '#5ff0c8', '#2aa79c'], VIO = ['#f1dcff', '#b78bff', '#6f4cc4'], BLU = ['#dff1ff', '#74b4ff', '#3a6bd0'];
function crystals(a, x, base, flip, big = 1) { const m = new Map(), q = flip ? [[0, 5, 3, VIO], [3, 9, 4, TEAL], [7, 13, 5, BLU]] : [[0, 13, 5, BLU], [5, 9, 4, TEAL], [9, 5, 3, VIO]]; for (const [i, h, w, c] of q) shard(a, m, x + i, base, Math.max(3, Math.round(h * big)), w, c); a.blob(m, '#0a0e2c'); }
function disk(a, x, y, r, c, line) { const m = new Map(); for (let j = -r; j <= r; j++) for (let i = -r; i <= r; i++) if (i * i + j * j <= r * r + r * .6) { const l = (i + j) / r; m.set((x + i) + ',' + (y + j), l < -.55 ? c[0] : l < .35 ? c[1] : c[2]); } a.blob(m, line); }
function planet(a, x, y, r = 5) {
	const R = r + 5, back = new Map(), front = new Map();
	for (let q = 0; q < 720; q++) { const t = q * Math.PI / 360, i = Math.round(R * Math.cos(t)), v = Math.round(y + 2.6 * Math.sin(t) - i * .16); (Math.sin(t) < 0 ? back : front).set((x + i) + ',' + v, Math.sin(t) < 0 ? '#e0a93c' : '#ffe28a'); }
	a.blob(back, '#0c0c1e'); disk(a, x, y, r, ['#efe6ff', '#b9a7e6', '#8672ba'], '#0c0c1e'); a.blob(front, '#0c0c1e');
}
function crescent(a, x, y, r) { const m = new Map(); for (let j = -r; j <= r; j++) for (let i = -r; i <= r; i++) if (i * i + j * j <= r * r + r * .6 && (i - r * .55) ** 2 + (j + r * .25) ** 2 > (r * .85) ** 2) m.set((x + i) + ',' + (y + j), i + j < -r * .5 ? '#ffffff' : i < 0 ? '#fff0c0' : '#ffd97a'); a.blob(m, '#0c0c1e'); }
const MUSH = { K: '#1c0e08', r: '#f0402e', R: '#b8231f', w: '#fff3dc', c: '#f3e2c2', C: '#c39c74' };
const mushBig = ['....KKKKK....', '..KKrwwrrKK..', '.KrrwwrrrrrK.', '.KrrrrrrwwrK.', 'KrwwrrrrwwrRK', 'KrwwrrrrrrRRK', 'KRRRRRRRRRRRK', '.KKKKKKKKKKK.', '....KcccCK...', '....KcccCK...', '....KcccCK...'];
const mushSmall = ['.KKKKK.', 'KrwwrrK', 'KrrrrwK', 'KRRRRRK', '.KKKKK.', '..KcCK.', '..KcCK.'];
const LAMP = { K: '#15131a', L: '#aab0ba', S: '#6d737e', s: '#454a55', f: '#a34e12', o: '#e8860f', y: '#ffc62e', w: '#fff6b8' };
const lantern = ['.......KKK.......', '......KLSsK......', '......KLSsK......', '.....KKKKKKK.....', '....KLLSSSssK....', '...KKKKKKKKKKK...', '..KLLLSSSSSsssK..', '.KLLLSSSSSSSsssK.', '.KKKKKKKKKKKKKKK.', '..KoofooooofooK..', '..KoyfoywyofyoK..', '..KoyfywwwyfyoK..', '..KoyfywwwyfyoK..', '..KoyfywwwyfyoK..', '..KoyfoywyofyoK..', '..KoofooooofooK..', '.KKKKKKKKKKKKKKK.', '.KLLLSSSSSSSsssK.', '.KKKKKKKKKKKKKKK.'];
const FLOWER = { K: '#2a160c', p: '#ff7eb0', P: '#d94c86', y: '#ffd24d', g: '#6fb52a', G: '#3f7a14', w: '#ffffff', W: '#d5dcee', b: '#7fa8ff', B: '#4a6fd0' };
const flowers = ['..p....w.....b..', '.pyp..wyw...byb.', '..pg...wg....bg.', '.g.g.g.g..g..g..', '.gGgGgGgGgGgGgG.'];
const wheat = ['..K..', '.KyK.', 'KyyoK', 'KyoyK', 'KyyoK', 'KyoyK', 'KyyoK', '.KoK.', '.KoK.', '.KoK.', '.KoK.'];
const CRIT = {
	forest: [['.K..K........', '.K..K.KKKK...', '.gKKgKooooK..', 'KggggKoKKooK.', 'KgKggKoKoKoK.', 'KgggggKooKoK.', '.KggggggKKKK.', '..KgggggggggK', '...KKKKKKKKK.'], { K: '#1c0e08', g: '#f0c98a', o: '#c9683a' }],
	village: [['...KKKK....', '..KbbbbK...', '.KbwKbbK...', 'ooKbbbbbK..', '.KrrbbbbbKK', '.KrrrbBBbbK', '.KrrrbBBBK.', '..KrrrbbK..', '...KKKKK...', '....o.o....'], { K: '#2a160c', b: '#7a8fc0', B: '#4d6097', w: '#ffffff', r: '#f0744a', o: '#f2a33a' }],
	mountains: [['.KK..KK.....', 'KwwKKwwK....', 'KwpKKwpK....', 'KwpKKwpK....', '.KwwwwwK....', 'KwKwwKwwKKK.', 'KwwppwwwwwwK', 'KwwwwwwwwwwK', '.KwwwwwwwwKW', '.KwwKwwwKwwK', '..KKKKKKKKK.'], { K: '#38446e', w: '#ffffff', W: '#e4eeff', p: '#ff9bb5' }],
	aurora: [['.....K.....', '....KyK....', '....KyK....', 'KKKKyyyKKKK', 'KywyyyyyyyK', '.KyyKyKyyK.', '..KyyyyyK..', '..KyyyyyK..', '.KyyKKKyyK.', '.KyK...KyK.', '..K.....K..'], { K: '#0a0e2c', y: '#ffe680', w: '#ffffff' }],
	space: [['......KKK......', '......KrK......', 'KKKKK.KsK.KKKKK', 'KbBbKKsssKKbBbK', 'KBbBKssssSKBbBK', 'KbBbKsgggSKbBbK', 'KKKKKsssSSKKKKK', '.....KKKKK.....', '......KhK......', '......KKK......'], { K: '#0c0c1e', s: '#e9e4f8', S: '#a49cc6', b: '#58a4ff', B: '#2f62c8', g: '#ffd24d', r: '#ff5a5a', h: '#a49cc6' }],
};
const PET = { size: 16, pal: ['#0F172A', '#5FB84A', '#F6A23A', '#B88560', '#7A5034', '#D9AC80', '#4A2E1E'], r: [9, 1, 3, 1, 1, 8, 2, 5, 1, 1, 7, 3, 7, 1, 1, 2, 4, 12, 1, 1, 1, 5, 13, 1, 1, 0, 6, 14, 1, 1, 0, 7, 15, 4, 1, 0, 11, 14, 1, 1, 1, 12, 13, 2, 1, 10, 2, 1, 1, 2, 9, 3, 3, 1, 3, 8, 4, 5, 1, 3, 3, 5, 5, 1, 4, 8, 5, 1, 1, 5, 9, 5, 3, 1, 4, 12, 5, 1, 1, 5, 2, 6, 1, 1, 4, 3, 6, 3, 1, 6, 6, 6, 7, 1, 4, 1, 7, 1, 2, 4, 2, 7, 2, 1, 6, 4, 7, 6, 1, 4, 11, 7, 2, 1, 4, 2, 8, 1, 1, 6, 3, 8, 11, 1, 4, 1, 9, 11, 1, 4, 12, 9, 2, 1, 7, 1, 10, 12, 1, 4, 2, 11, 10, 1, 4, 2, 12, 2, 1, 5, 5, 12, 2, 1, 5, 8, 12, 2, 1, 5, 11, 12, 2, 1, 5] };
const ICON = {
	menu: ['wwwwwwwww', 'wwwwwwwww', '.........', 'wwwwwwwww', 'wwwwwwwww', '.........', 'wwwwwwwww', 'wwwwwwwww'],
	sound: ['....w....w.', '...ww.w...w', 'wwwww..w..w', 'wwwww..w..w', 'wwwww..w..w', '...ww.w...w', '....w....w.'],
	gear: ['....www....', '.ww.www.ww.', '.wwwwwwwww.', '..wwwwwww..', 'wwwww.wwwww', 'wwww...wwww', 'wwwww.wwwww', '..wwwwwww..', '.wwwwwwwww.', '.ww.www.ww.', '....www....'],
	peak: ['.....w.....', '....www....', '....wow....', '...woooww..', '..woooooow.', '..ooooooooo', '.oooooooooo', 'ooooooooooo'],
	star: ['....w....', '...www...', '...www...', 'wwwwwwwww', '.wwwwwww.', '..wwwww..', '..wwwww..', '.www.www.', '.w.....w.'],
	bolt: ['...www', '..www.', '.www..', 'wwwwww', '...ww.', '..ww..', '.ww...', '.w....'],
	up: ['....w....', '...www...', '..wwwww..', '.wwwwwww.', '....w....'.replace('....w....', '...www...'), '...www...', '...www...'],
	next: ['w....', 'www..', 'wwww.', 'wwwww', 'wwww.', 'www..', 'w....'],
	back: ['....w', '..www', '.wwww', 'wwwww', '.wwww', '..www', '....w'],
	help: ['.wwww.', 'ww..ww', '....ww', '..www.', '..ww..', '......', '..ww..', '..ww..'],
	door: ['wwwwww...', 'w....w...', 'w...w.w..', 'w.wwwwww.', 'w...w.w..', 'w....w...', 'wwwwww...'],
	again: ['..wwww.w', '.ww..www', 'ww...www', 'ww......', 'ww....ww', '.ww..ww.', '..wwww..'],
	share: ['....ww..', '....www.', '.wwwwwww', 'wwwwwwww', 'ww..www.', 'ww..ww..', 'ww......'],
	home: ['....w....', '...www...', '..wwwww..', '.wwwwwww.', 'wwwwwwwww', '.www.www.', '.ww...ww.', '.ww...ww.'],
	cloud: ['...www...', '..wwwwww.', '.wwwwwwww', 'wwwwwwwww', '.wwwwwww.'],
	feather: ['......ww', '....wwwo', '...wwoww', '..wwoww.', '.wwoww..', '.woww...', '.oww....', 'o.......'],
	people: ['.ww...oo.', '.ww...oo.', '.........', 'wwww.oooo', 'wwww.oooo', 'wwww.oooo'],
	plus: ['..ww..', '..ww..', 'wwwwww', 'wwwwww', '..ww..', '..ww..'],
};

// ---- pieces ----------------------------------------------------------------------------------------------------
const rivet = (a, x, y, T) => a.sprite(RIVET, x, y, { K: T.K, ...T.stud });
// Small sign: a two-cell carved rim around a navy face.
function plate(T, w, h, o = {}) {
	seed = 11 + w * 31 + h * 7 + (o.seed || 0); const a = new Art(w, h);
	a.oct(0, 0, w, h, 2, T.K);
	const g = (i, j) => { const side = i < 3 ? T.lt : i >= w - 5 ? T.dk : 0; return j === 0 ? T.hi : j === 1 ? T.lt : j === h - 3 ? T.sh : j === h - 4 ? T.dk : side || T.md; };
	a.oct(1, 1, w - 2, h - 2, 2, g);
	if (T.kind === 'stone') { for (let i = 8 + (rnd() * 5 | 0); i < w - 6; i += 9 + (rnd() * 6 | 0)) { a.rect(i, 1, 1, 2, T.K); a.rect(i - 3, h - 3, 1, 2, T.K); } for (let j = 7; j < h - 5; j += 7) { a.rect(1, j, 2, 1, T.K); a.rect(w - 3, j + 2, 2, 1, T.K); } }
	else if (T.kind === 'wood' || T.kind === 'timber') { for (let i = 7 + (rnd() * 6 | 0); i < w - 7; i += 8 + (rnd() * 7 | 0)) { a.rect(i, 2, 3, 1, T.dk); a.rect(i - 2, h - 3, 3, 1, T.bp); } }
	else if (T.kind === 'crystal') { a.rect(4, 2, w - 8, 1, i => aur(i / 60, i)); a.rect(4, h - 3, w - 8, 1, i => aur(i / 60 + .4, i)); }
	else for (let i = 6 + (rnd() * 6 | 0); i < w - 7; i += 12 + (rnd() * 8 | 0)) { a.rect(i, 2, 2, 1, T.sh); a.rect(i + 4, h - 3, 2, 1, T.sh); }
	a.oct(3, 3, w - 6, h - 6, 1, T.K); const f = o.face || fillNavy(w - 8, h - 8); a.oct(4, 4, w - 8, h - 8, 1, f);
	if (o.deco !== 0) plateDeco(a, T, w, h, o.deco || 1);
	return a;
}
function plateDeco(a, T, w, h, v) {
	const n = Math.max(8, Math.min(18, w * .36 | 0));
	if (T.kind === 'wood') { if (v !== 2) moss(a, v === 3 ? w - n - 1 : 1, 1, n, 3); else moss(a, w - n - 2, 1, n, 3); }
	else if (T.kind === 'timber') { if (w > 40) a.sprite(flowers, v === 2 ? w - 18 : 2, -4, FLOWER); else if (w > 24) a.sprite(flowers.map(r => r.slice(0, 9)), v === 2 ? w - 11 : 2, -4, FLOWER); else a.sprite(flowers.map(r => r.slice(0, 5)), v === 2 ? w - 7 : 2, -4, FLOWER); }
	else if (T.kind === 'stone') { snow(a, 1, 0, w - 2, 2, 2); icicles(a, v === 2 ? w - n - 2 : 2, h, n, 4); }
	else if (T.kind === 'crystal') { const m = new Map(); const x = v === 2 ? w - 9 : 1; shard(a, m, x, 2, 6, 3, v === 2 ? VIO : TEAL); shard(a, m, x + 4, 2, 4, 3, v === 2 ? TEAL : BLU); a.blob(m, T.K); a.set(x + 3, 2, T.K); }
	else { a.sprite(['..K..', '.KyK.', 'KywyK', '.KyK.', '..K..'], v === 2 ? w - 4 : -1, -1, { K: T.K, y: '#ffd24d', w: '#ffffff' }); }
}
// Large board: two overhanging beams, two pillars and a framed navy panel. Returns the art and its inner rectangle.
function board(T, w, h, o = {}) {
	seed = 97 + w * 13 + h * 5 + (o.seed || 0); const a = new Art(w, h), bt = o.top || 8, bb = o.bottom || 8, pw = o.post || 7;
	post(a, 2, bt - 2, pw, h - bt - bb + 4, T, false); post(a, w - 2 - pw, bt - 2, pw, h - bt - bb + 4, T, true);
	const x = pw + 1, y = bt - 1, W = w - 2 * x, H = h - bt - bb + 2;
	a.oct(x, y, W, H, 0, T.K); a.rect(x + 1, y, W - 2, H, T.trim[0]); a.rect(x + 2, y, W - 4, H, T.trim[1]); a.rect(x + 1, y + H - 3, W - 2, 2, T.trim[2]);
	a.oct(x + 3, y + 1, W - 6, H - 4, 1, T.K); a.oct(x + 4, y + 2, W - 8, H - 6, 1, fillNavy(W - 8, H - 6));
	beam(a, 0, h - bb, w, bb, T); beam(a, 0, 0, w, bt, T);
	const aw = T.kind === 'timber' && o.awning !== false && o.deco !== 0;
	for (const u of [3, w - 8]) { if (!aw || (o.keepRight && u > 3)) rivet(a, u, (bt >> 1) - 2, T); rivet(a, u, h - bb + (bb >> 1) - 3, T); }
	if (o.deco !== 0) boardDeco(a, T, w, h, o);
	return a;
}
function boardDeco(a, T, w, h, o) {
	const s = o.small, R = o.keepRight;
	if (T.kind === 'wood') {
		moss(a, 12, 1, s ? 20 : 26, 5); if (!R) moss(a, w - (s ? 34 : 40), 1, s ? 20 : 26, 5);
		moss(a, 24, h - 7, 14, 4); moss(a, w - 40, h - 7, 14, 4);
		a.sprite(mushBig, -4, h - 16, MUSH); a.sprite(mushSmall, 9, h - 14, MUSH); a.sprite(mushBig, w - 9, h - 16, MUSH, true);
	} else if (T.kind === 'timber') {
		if (o.awning !== false) awning(a, 4, -2, R ? w - 8 - R : w - 8);
		a.sprite(flowers, 10, h - 11, FLOWER); a.sprite(flowers, w - 26, h - 11, FLOWER, true);
		const P = { y: '#ffd24d', o: '#c98a22', K: T.K }; for (const [u, v] of [[-1, -3], [-4, 0], [w - 4, -3], [w - 1, 0]]) a.sprite(wheat, u, h - 11 + v, P);
	} else if (T.kind === 'stone') {
		snow(a, 0, 0, R ? w - R : w, 4, 3); for (const u of [3, w - 8]) rivet(a, u, (o.top || 8) / 2 - 1 | 0, T); snow(a, 8, h - 8, s ? 34 : 46, 2, 2); snow(a, w - (s ? 38 : 52), h - 8, s ? 30 : 44, 2, 2);
		icicles(a, 4, h, w * .3 | 0, 8); icicles(a, w * .66 | 0, h, w * .3 | 0, 8);
	} else if (T.kind === 'crystal') {
		if (!s) crystals(a, 10, 2, false, 1); if (!R) crystals(a, w - 23, 2, true, s ? .8 : 1);
		const m = new Map(); shard(a, m, -2, h - 6, 9, 4, VIO); shard(a, m, 3, h - 6, 5, 3, TEAL); shard(a, m, w - 2, h - 6, 9, 4, TEAL); shard(a, m, w - 6, h - 6, 5, 3, BLU); a.blob(m, T.K);
	} else {
		if (!s) crescent(a, 21, -3, 8); if (!R) { a.rect(w - 22, -9, 3, 10, T.K); a.rect(w - 21, -8, 1, 9, T.lt); a.rect(w - 26, -5, 11, 3, T.K); a.rect(w - 25, -4, 9, 1, T.hi); a.sprite(['.KKK.', 'KrrRK', 'KrRRK', '.KKK.'], w - 23, -12, { K: T.K, r: '#ff8a7a', R: '#e0433c' }); }
		planet(a, w - 1, h - 6, s ? 5 : 6);
	}
}
const FACE = {
	pink: ['#ff9db4', '#ff4d78', '#ef3363', '#dd2752', '#7d0f36'], gold: ['#fff3b0', '#ffd95a', '#f7c33e', '#e6a52a', '#8f5512'],
	navy: ['#3c5074', '#26354f', '#1f2c44', '#19243a', '#0c1220'], red: ['#ffa08f', '#ee5a4c', '#dc463c', '#c33a33', '#6b1518'], cyan: ['#d2fdff', '#6cecf0', '#52dde3', '#3dc3cc', '#176a78'],
};
function button(T, w, h, kind, o = {}) {
	const c = FACE[kind], n = h - 8;
	return plate(T, w, h, { deco: o.deco || 0, seed: o.seed, face: (i, j) => j === 0 ? c[0] : j < n * .3 ? c[1] : j < n * .62 ? c[2] : j < n - 2 ? c[3] : c[4] });
}
// Text well: sunken dark field with a thin bright edge.
function well(T, w, h, edge) { const a = new Art(w, h); a.oct(0, 0, w, h, 1, T.K); a.oct(1, 1, w - 2, h - 2, 1, (i, j) => j === 0 ? T.sh : edge || T.trim[1]); a.oct(2, 2, w - 4, h - 4, 1, '#0b111d'); a.rect(3, 2, w - 6, 1, '#060a12'); return a; }
// What a hanging sign hangs from.
function hanger(T, n) {
	const a = new Art(5, n);
	if (T.kind === 'wood' || T.kind === 'timber') for (let j = 0; j < n; j++) for (let i = 0; i < 5; i++) { const s = (i + j) % 4; a.set(i, j, i === 0 || i === 4 ? '#24140b' : s === 0 ? '#5e3716' : s < 3 ? '#a86c2b' : '#cf9545'); }
	else if (T.kind === 'stone') for (let j = 0; j < n; j++) { const k = j % 6; if (k < 4) { a.rect(0, j, 5, 1, T.K); a.rect(1, j, 3, 1, k === 0 ? T.hi : T.md); if (k === 1 || k === 2) a.set(2, j, T.K); } else { a.rect(1, j, 3, 1, T.K); a.set(2, j, T.lt); } }
	else if (T.kind === 'crystal') for (let j = 0; j < n; j++) { a.rect(1, j, 3, 1, T.K); a.set(2, j, aur(j / 40, j)); if (j % 7 === 3) { a.rect(0, j, 5, 1, T.K); a.rect(1, j, 3, 1, '#d9fff4'); } }
	else for (let j = 0; j < n; j++) { a.rect(0, j, 5, 1, T.K); a.rect(1, j, 3, 1, i => i === 0 ? T.hi : i === 1 ? T.md : T.sh); if (j % 5 === 2) a.rect(1, j, 3, 1, T.trim[1]); }
	return a;
}
// The altitude ruler as a climbing pole.
function pole(T, n) {
	seed = 5 + n; const a = new Art(5, n);
	if (T.kind === 'stone') { for (let j = 0; j < n; j++) { a.rect(0, j, 5, 1, T.K); a.rect(1, j, 3, 1, i => ['#f2fcff', '#aee2fb', '#6fb2e6'][i]); if (j % 13 === 6) a.rect(1, j, 3, 1, '#4f83bf'); } }
	else post(a, 0, 0, 5, n, T.kind === 'timber' ? { ...T, kind: 'wood' } : T, false);
	if (T.kind === 'wood') for (let j = 2; j < n - 6; j += 1) { const x = Math.round(2 + 1.4 * Math.sin(j / 5)); if (Math.cos(j / 5) > -.2) a.set(x, j, j % 4 ? '#5f9a1c' : '#b6e02e'); }
	if (T.kind === 'timber') for (let j = 0; j < n; j++) if ((j % 12) < 5) a.rect(1, j, 3, 1, i => (i ? '#e8503f' : '#ff8a6c'));
	a.rect(-1, 0, 7, 2, T.K); a.rect(-1, n - 2, 7, 2, T.K); a.rect(0, 0, 5, 1, T.hi); a.rect(0, n - 2, 5, 1, T.md);
	return a;
}
if (typeof module !== 'undefined') module.exports = { Art, THEMES, plate, board, button, well, hanger, pole };
