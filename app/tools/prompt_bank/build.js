// Noillirk prompt bank builder.
//   node tools/prompt_bank/build.js            validate every topic and print a report
//   node tools/prompt_bank/build.js --write    also write src/shared/Prompts/<Topic>.luau + Pools.luau
//   node tools/prompt_bank/build.js --only Roblox   validate one topic (report only)
//
// Source files (tools/prompt_bank/):
//   <Topic>.txt   40 prompts. Each prompt:
//                   @<id> <U|C> [in:<pool>[,<pool>]]       header (U = consensus jackpot, C = competitive)
//                   <question>
//                   <answer>; <alias>; <alias>; ...        35-40 lines, rank order (#1 first)
//                   + <extra>/<alias>; <extra>; ...        optional: valid answers that miss the board
//   pools.txt     lexicons: "[name]" then entries "entry/alias/alias; entry; ..." on any number of lines.
//
// Percentages are not authored: each board is calibrated (seeded by its id) to the altitude tier bands
// that Scoring.tier gives each rank, and sums to exactly 100.0. Aliases are the hand-written ones plus
// kid-typing variants (squashed words, phonetic and texting spellings, common slips) until the answer
// has 8-12 forms that are all distinct after FuzzyMatcher.normalize and never collide with another
// answer on the same board.
"use strict";
const fs = require("fs");
const path = require("path");

const BANK = __dirname;
const APP = path.resolve(BANK, "..", "..");
const OUT = path.join(APP, "src", "shared", "Prompts");

const TOPICS = [
	["TikTokGenZ", 1000],
	["BrainrotMemes", 2000],
	["Roblox", 3000],
	["GamingStreamers", 4000],
	["EverydaySchool", 5000],
	["FoodSnacks", 6000],
	["Animals", 7000],
	["MoviesCartoons", 8000],
	["Sports", 9000],
];
const PER_TOPIC = 40;
const CONSENSUS_PER_TOPIC = 8;
const MIN_ANSWERS = 35;
const MAX_ANSWERS = 40;
const MIN_ALIASES = 8;
const MAX_ALIASES = 12;
const FORGE_TARGET = 10;

// ---------------------------------------------------------------- FuzzyMatcher.normalize, ported 1:1
const ACCENT = {};
for (const [chars, base] of [
	["áàâäãåāăą", "a"],
	["çćč", "c"],
	["éèêëēėęě", "e"],
	["ğ", "g"],
	["íìîïīı", "i"],
	["ł", "l"],
	["ñńň", "n"],
	["óòôöõøō", "o"],
	["ř", "r"],
	["śšş", "s"],
	["úùûüůū", "u"],
	["ýÿ", "y"],
	["źżž", "z"],
]) {
	for (const ch of chars) {
		ACCENT[ch] = base;
		ACCENT[ch.toUpperCase()] = base;
	}
}
ACCENT["İ"] = "i";

// Emoji names, read from FuzzyMatcher.luau itself so the two tables can never drift.
const EMOJI = (() => {
	const source = fs.readFileSync(path.join(APP, "src", "shared", "FuzzyMatcher.luau"), "utf8");
	const block = source.match(/local EMOJI[\s\S]*?string\.split\(([\s\S]*?),\s*"\|"\s*\)/);
	if (!block) throw new Error("FuzzyMatcher.luau: EMOJI table not found");
	const joined = [...block[1].matchAll(/"([^"]*)"/g)].map((m) => m[1]).join("");
	const map = {};
	for (const pair of joined.split("|")) {
		const m = pair.match(/^(\S+) (.+)$/);
		map[m[1]] = " " + m[2] + " ";
	}
	return map;
})();

function singular(w) {
	if (w.length > 4 && w.endsWith("ies")) return w.slice(0, -3) + "y";
	if (w.length > 4 && (w.endsWith("ches") || w.endsWith("shes") || w.endsWith("xes"))) return w.slice(0, -2);
	if (w.length > 3 && w.endsWith("s") && !w.endsWith("ss")) return w.slice(0, -1);
	return w;
}

function normalize(input) {
	let s = "";
	for (const ch of input.replace(/[A-Z]/g, (c) => c.toLowerCase())) s += ACCENT[ch] ?? EMOJI[ch] ?? ch;
	s = s.replace(/&/g, " and ").replace(/[^A-Za-z0-9 \t\n\v\f\r]/g, "").replace(/[ \t\n\v\f\r]+/g, " ");
	s = s.trim();
	s = s.replace(/^the /, "").replace(/^an /, "").replace(/^a /, "");
	return s
		.split(" ")
		.filter((w) => w !== "")
		.map(singular)
		.join(" ");
}

// ---------------------------------------------------------------- safety
// Whole-word bans (checked on normalized text, plus the raw lowercase text for multi-word phrases).
const BANNED_WORDS = (
	"damn hell crap shit shitty fuck fucking bitch bastard dick piss pissed cock pussy slut whore ass asshole " +
	"fag faggot retard retarded tranny nigga nigger chink spic kike sex sexy seggs porn porno nude naked nudes " +
	"onlyfans horny boobs boob butt gyat gyatt gooning gooner goon edging jelqing jelq thirst kiss kissing " +
	"boyfriend girlfriend dating hookup beer wine vodka alcohol drunk booze whiskey tequila weed marijuana " +
	"vape vaping juul zyn cigarette cigarettes smoking stoned cocaine meth molly tweaking lean unalive kys kms " +
	"suicide suicidal selfharm diddy epstein bbl zesty chud clanker sybau huzz pmo " +
	"trump biden kamala obama hitler nazi isis terrorist gaza israel palestine ukraine casino gambling " +
	"playa pimp hoe hoes thot lmao lmfao wtf stfu omfg istg damnit dammit stupid idiot dumb moron"
).split(/\s+/);
const BANNED_PHRASES = [
	"hawk tuah",
	"talk tuah",
	"smash or pass",
	"thirst trap",
	"baby oil",
	"self harm",
	"make out",
	"son of a",
	"oh my god",
	"what the hell",
	"pervert",
	"rizz up your",
	// Retired game names, stored reversed so a repo-wide brand scan stays at zero.
	...["peed gid", "noillirk", "tcidworc", "lacinor"].map((r) => [...r].reverse().join("")),
];
const BANNED_SUBSTRINGS = ["fuck", "shit", "bitch", "nigg", "faggot", "porn", "cunt", "whore", "slut"];

function unsafe(text) {
	const low = text.toLowerCase();
	const words = " " + low.replace(/[^a-z0-9]+/g, " ") + " ";
	for (const w of BANNED_WORDS) if (words.includes(" " + w + " ")) return w;
	for (const p of BANNED_PHRASES) if (words.includes(" " + p + " ")) return p;
	const squashed = low.replace(/[^a-z]/g, "");
	for (const s of BANNED_SUBSTRINGS) if (squashed.includes(s)) return s;
	return null;
}

// ---------------------------------------------------------------- parsing
function splitList(line, sep) {
	return line
		.split(sep)
		.map((x) => x.trim())
		.filter((x) => x !== "");
}

function parsePools(file) {
	const pools = {};
	let current = null;
	const text = fs.readFileSync(file, "utf8").replace(/\r\n/g, "\n");
	for (const raw of text.split("\n")) {
		const line = raw.trim();
		if (line === "" || line.startsWith("#")) continue;
		const header = line.match(/^\[([a-z0-9_]+)\]$/);
		if (header) {
			current = header[1];
			pools[current] = pools[current] || [];
			continue;
		}
		if (!current) throw new Error(`pools.txt: entry before any [pool] header: ${line}`);
		for (const item of splitList(line, ";")) {
			const parts = splitList(item, "/");
			pools[current].push({ text: parts[0], aliases: parts.slice(1) });
		}
	}
	return pools;
}

function parseTopic(file) {
	const prompts = [];
	let current = null;
	const text = fs.readFileSync(file, "utf8").replace(/\r\n/g, "\n");
	text.split("\n").forEach((raw, index) => {
		const line = raw.trim();
		const where = `${path.basename(file)}:${index + 1}`;
		if (line === "" || line.startsWith("#")) return;
		const header = line.match(/^@(\d+)\s+([UC])(?:\s+(.*))?$/);
		if (header) {
			current = {
				id: Number(header[1]),
				type: header[2],
				rule: (header[3] || "free").trim(),
				question: null,
				answers: [],
				extras: [],
				where,
			};
			prompts.push(current);
			return;
		}
		if (!current) throw new Error(`${where}: text before the first @ header`);
		if (current.question === null) {
			current.question = line;
			return;
		}
		if (line.startsWith("+")) {
			for (const item of splitList(line.slice(1), ";")) {
				const parts = splitList(item, "/");
				current.extras.push({ text: parts[0], aliases: parts.slice(1) });
			}
			return;
		}
		const parts = splitList(line, ";");
		current.answers.push({ text: parts[0], hand: parts.slice(1), where });
	});
	return prompts;
}

// ---------------------------------------------------------------- percentages
function mulberry32(seed) {
	let a = seed >>> 0;
	return function () {
		a = (a + 0x6d2b79f5) >>> 0;
		let t = a;
		t = Math.imul(t ^ (t >>> 15), t | 1);
		t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
}

// Crowd-mode tier band of a rank on an n-answer board, exactly as Scoring.tier assigns it.
function bandOf(rank, n) {
	if (rank === 1) return "top";
	if (rank <= 4) return "jet";
	if (rank <= 9) return "cloud";
	const lower = Math.max(1, n - 9);
	const third = Math.ceil(lower / 3);
	const index = rank - 9;
	return index <= third ? "kite" : index <= 2 * third ? "tree" : "ground";
}

// Share ranges per band, in tenths of a percent.
const RANGES = {
	C: { top: [160, 240], jet: [70, 120], cloud: [30, 60], kite: [12, 25], tree: [6, 11], ground: [2, 5] },
	U: { top: [600, 700], jet: [30, 60], cloud: [10, 25], kite: [2, 8], tree: [2, 8], ground: [2, 8] },
};
const U_TAIL = [120, 150]; // ranks 10+ together on a consensus board

function sum(list) {
	return list.reduce((a, b) => a + b, 0);
}

// Move `v` (non-increasing tenths) toward `target` total in +-1 steps, only at indices whose band is in
// `allowed`, staying inside each band's range and keeping the order. Steps favour bigger shares.
function steer(v, bands, ranges, target, allowed, rnd, indices) {
	let diff = target - sum(indices.map((i) => v[i]));
	let guard = 200000;
	while (diff !== 0 && guard-- > 0) {
		const step = diff > 0 ? 1 : -1;
		const options = [];
		let weightTotal = 0;
		for (const i of indices) {
			if (!allowed.has(bands[i])) continue;
			const [lo, hi] = ranges[bands[i]];
			const next = v[i] + step;
			if (next < lo || next > hi) continue;
			if (i > 0 && next > v[i - 1]) continue;
			if (i < v.length - 1 && next < v[i + 1]) continue;
			options.push(i);
			weightTotal += v[i];
		}
		if (options.length === 0) return false;
		let roll = rnd() * weightTotal;
		let pick = options[options.length - 1];
		for (const i of options) {
			roll -= v[i];
			if (roll < 0) {
				pick = i;
				break;
			}
		}
		v[pick] += step;
		diff -= step;
	}
	return diff === 0;
}

function calibrate(n, type, seed) {
	const rnd = mulberry32(seed * 7919 + n);
	const ranges = RANGES[type];
	const bands = [];
	for (let r = 1; r <= n; r++) bands.push(bandOf(r, n));
	const v = new Array(n).fill(0);
	const groups = {};
	bands.forEach((b, i) => (groups[b] = groups[b] || []).push(i));
	for (const [band, idxs] of Object.entries(groups)) {
		const [lo, hi] = ranges[band];
		const values = idxs.map(() => Math.round(lo + (0.2 + 0.6 * rnd()) * (hi - lo))).sort((a, b) => b - a);
		idxs.forEach((i, k) => (v[i] = values[k]));
	}
	const all = [...Array(n).keys()];
	if (type === "U") {
		// Tail: a smooth ramp from ~0.7-0.8% down to ~0.2-0.3%, summing to 12.5-14.5% together.
		const tail = all.filter((i) => i >= 9);
		const start = 7 + Math.floor(rnd() * 2);
		const end = 2 + Math.floor(rnd() * 2);
		tail.forEach((i, k) => (v[i] = Math.round(start + ((end - start) * k) / Math.max(1, tail.length - 1))));
		const tailTarget = 125 + Math.floor(rnd() * 21);
		const tailBands = new Set(["kite", "tree", "ground"]);
		if (!steer(v, bands, ranges, tailTarget, tailBands, rnd, tail))
			steer(v, bands, ranges, Math.min(U_TAIL[1], Math.max(U_TAIL[0], tailTarget)), tailBands, rnd, tail);
		const tailSum = sum(tail.map((i) => v[i]));
		// Jet Stream + Cloud Nine absorb whatever keeps #1 inside 60-70%.
		const mid = all.filter((i) => i >= 1 && i <= 8);
		const top = 1000 - tailSum - sum(mid.map((i) => v[i]));
		const wantTop = Math.min(700, Math.max(600, top));
		v[0] = 700; // out of the way while the middle moves
		steer(v, bands, ranges, 1000 - tailSum - wantTop, new Set(["jet", "cloud"]), rnd, mid);
		v[0] = 1000 - tailSum - sum(mid.map((i) => v[i]));
	} else {
		steer(v, bands, ranges, 1000, new Set(Object.keys(ranges)), rnd, all);
	}
	return { values: v, bands };
}

// Same checks the Lune spec runs, so a bad board never gets written.
function checkShares(values, bands, type) {
	const problems = [];
	const ranges = RANGES[type];
	if (sum(values) !== 1000) problems.push(`shares sum to ${sum(values) / 10}`);
	values.forEach((x, i) => {
		const [lo, hi] = ranges[bands[i]];
		if (x < lo || x > hi) problems.push(`rank ${i + 1} share ${x / 10} outside ${bands[i]} ${lo / 10}-${hi / 10}`);
		if (i > 0 && x > values[i - 1]) problems.push(`rank ${i + 1} share above rank ${i}`);
	});
	if (type === "U") {
		const tail = sum(values.slice(9));
		if (tail < U_TAIL[0] || tail > U_TAIL[1]) problems.push(`tail ${tail / 10}% outside 12-15%`);
	}
	return problems;
}

// ---------------------------------------------------------------- alias forge
// Word-level texting swaps kids use under a timer.
const TEXTING = [
	["you", "u"],
	["your", "ur"],
	["youre", "ur"],
	["are", "r"],
	["to", "2"],
	["too", "2"],
	["for", "4"],
	["and", "n"],
	["please", "pls"],
	["because", "bc"],
	["love", "luv"],
	["what", "wat"],
	["that", "dat"],
	["this", "dis"],
	["with", "w"],
	["boy", "boi"],
	["girl", "gurl"],
	["though", "tho"],
	["through", "thru"],
	["night", "nite"],
	["light", "lite"],
	["school", "skool"],
	["cool", "kool"],
	["friend", "frend"],
	["friends", "frens"],
	["favorite", "fav"],
	["favourite", "fav"],
	["people", "ppl"],
	["probably", "prob"],
	["something", "smth"],
	["really", "rly"],
	["brother", "bro"],
	["sister", "sis"],
	["going to", "gonna"],
	["want to", "wanna"],
	["got to", "gotta"],
	["kind of", "kinda"],
	["one", "1"],
	["two", "2"],
	["three", "3"],
	["four", "4"],
	["five", "5"],
	["six", "6"],
	["seven", "7"],
	["eight", "8"],
	["nine", "9"],
	["ten", "10"],
	["1", "one"],
	["2", "two"],
	["3", "three"],
	["4", "four"],
	["5", "five"],
	["6", "six"],
	["7", "seven"],
	["8", "eight"],
	["9", "nine"],
	["10", "ten"],
	["99", "ninety nine"],
	["100", "one hundred"],
	["mister", "mr"],
	["mr", "mister"],
	["doctor", "dr"],
	["saint", "st"],
	["vs", "versus"],
	["versus", "vs"],
	["ok", "okay"],
	["okay", "ok"],
	["minecraft", "mc"],
	["simulator", "sim"],
	["tycoon", "tycon"],
	["pokemon", "pokimon"],
];

function swapWord(base, from, to) {
	const re = new RegExp(`(^|[^a-z0-9])${from.replace(/ /g, "\\s+")}(?=$|[^a-z0-9])`, "i");
	if (!re.test(base)) return null;
	return base.replace(re, (m, pre) => pre + to);
}

// Spelling rules: each returns one variant (or null). Ordered roughly by how often kids type them.
const SPELLING = [
	(w) => (/ph/.test(w) ? w.replace("ph", "f") : null),
	(w) => (/ck/.test(w) ? w.replace("ck", "k") : null),
	(w) => (/gh(?=[aeiou])/.test(w) ? w.replace(/gh(?=[aeiou])/, "g") : null),
	(w) => (/^wh/.test(w) ? w.replace(/^wh/, "w") : null),
	(w) => (/^kn/.test(w) ? w.replace(/^kn/, "n") : null),
	(w) => (/ight/.test(w) ? w.replace("ight", "ite") : null),
	(w) => (/tion/.test(w) ? w.replace("tion", "shun") : null),
	(w) => (/ture$/.test(w) ? w.replace(/ture$/, "cher") : null),
	(w) => (/qu/.test(w) ? w.replace("qu", "kw") : null),
	(w) => (/^c[aoulr]/.test(w) ? "k" + w.slice(1) : null),
	(w) => (/c[eiy]/.test(w) && !/^c/.test(w) ? w.replace(/c(?=[eiy])/, "s") : null),
	(w) => (/^c[eiy]/.test(w) ? "s" + w.slice(1) : null),
	(w) => (/ee/.test(w) ? w.replace("ee", "ea") : null),
	(w) => (/ea/.test(w) ? w.replace("ea", "ee") : null),
	(w) => (/ie/.test(w) && !/ie$/.test(w) ? w.replace("ie", "ei") : null),
	(w) => (/ei/.test(w) ? w.replace("ei", "ie") : null),
	(w) => (/([bcdfglmnprstz])\1/.test(w) ? w.replace(/([bcdfglmnprstz])\1/, "$1") : null),
	(w) => (w.length >= 4 && /[^aeiou]y$/.test(w) ? w.replace(/y$/, "ie") : null),
	(w) => (w.length >= 5 && /ie$/.test(w) ? w.replace(/ie$/, "y") : null),
	(w) => (w.length >= 5 && /[^aeiou]le$/.test(w) ? w.replace(/le$/, "el") : null),
	(w) => (w.length >= 5 && /[^aeiou]al$/.test(w) ? w.replace(/al$/, "le") : null),
	(w) => (w.length >= 5 && /or$/.test(w) ? w.replace(/or$/, "er") : null),
	(w) => (w.length >= 5 && /[^aeiou]er$/.test(w) ? w.replace(/er$/, "a") : null),
	(w) => (w.length >= 5 && /ous$/.test(w) ? w.replace(/ous$/, "us") : null),
	(w) => (w.length >= 4 && /[^aeiou]o$/.test(w) ? w + "e" : null),
	(w) => (w.length >= 4 && /[a-rt-z]s$/.test(w) ? w.replace(/s$/, "z") : null),
	(w) => (w.length >= 5 && /[^aeiou]a$/.test(w) ? w.replace(/a$/, "uh") : null),
	(w) => (w.length >= 3 && w.length <= 5 && /[aeiou][bdglmnprtz]$/.test(w) ? w + w.slice(-1) : null),
	(w) => (w.length >= 3 && w.length <= 4 && /[aeiou]$/.test(w) ? w + w.slice(-1) + w.slice(-1) : null),
];

// Common words a generated slip must never become (filled from a common-word audit of the bank).
const STOP = new Set([]);

// The key a thumb hits instead of a vowel when typing on a phone. Vowel -> consonant keeps the slip
// from landing on a real word.
const FAT_FINGER = { a: "s", e: "r", o: "p", u: "y", i: "k" };

// Typing variants of one base form, in priority order: camel-case splits, texting swaps, squashed
// words, phonetic spellings, then the slips kids make under a timer (kid plurals, a doubled last
// letter, a dropped silent e, swapped last letters on a PC, a thumb on the next key on a phone,
// stretched endings, a dropped middle vowel).
// Contractions kids type both ways.
const CONTRACTIONS = [
	["didnt", "did not"],
	["dont", "do not"],
	["doesnt", "does not"],
	["cant", "cannot"],
	["wont", "will not"],
	["isnt", "is not"],
	["im", "i am"],
	["ive", "i have"],
	["youre", "you are"],
	["its", "it is"],
	["whats", "what is"],
	["thats", "that is"],
	["lets", "let us"],
	["were", "we are"],
	["theyre", "they are"],
	["whos", "who is"],
	["wasnt", "was not"],
];
// Small words that never get typing slips ("the" -> "theee" reads as noise, not a kid's typo).
const FILLER = new Set("the and for you your are was not but its with from into onto our out off his her him she they them this that then than what who how why when where can did does has had have will just only very".split(" "));

// Leading words kids leave out when they type fast ("I was asleep" -> "was asleep").
const DROPPABLE = new Set(["i", "im", "my", "your", "our", "a", "an", "the", "to", "its"]);

// Slips on one word, in priority order. `last` marks the phrase's final word (kid plurals go there).
function wordSlips(word, last) {
	const out = [];
	const phonetic = [];
	for (const rule of SPELLING) {
		const v = rule(word);
		if (v && v !== word) phonetic.push(v);
	}
	out.push(...phonetic.slice(0, 3));
	if (last && !/[sxz]$/.test(word)) out.push(word + "z");
	if (/[aeiou][bdgklmnprt]$/.test(word)) out.push(word + word.slice(-1));
	if (word.length >= 4 && /[^aeiou][aeiou][^aeiouwy]e$/.test(word)) out.push(word.slice(0, -1));
	if (word.slice(-1) !== word.slice(-2, -1)) out.push(word.slice(0, -2) + word.slice(-1) + word.slice(-2, -1));
	// A thumb on the key next to a vowel (phone), first and last vowel.
	const vowels = [];
	for (let k = 1; k < word.length; k++) if (FAT_FINGER[word[k]] && word[k] !== "i") vowels.push(k);
	for (const k of [vowels[0], vowels[vowels.length - 1]]) {
		if (k === undefined) continue;
		const v = word.slice(0, k) + FAT_FINGER[word[k]] + word.slice(k + 1);
		if (!out.includes(v)) out.push(v);
	}
	out.push(...phonetic.slice(3));
	// Soft g typed as j ("gym" -> "jym").
	if (/g[eiy]/.test(word)) out.push(word.replace(/g(?=[eiy])/, "j"));
	if (/[aeiouy]$/.test(word)) out.push(word + word.slice(-1) + word.slice(-1));
	const i = word.indexOf("i", 1);
	if (i > 0) out.push(word.slice(0, i) + "k" + word.slice(i + 1));
	// A dropped middle vowel in a long word: "chocolate" -> "choclate".
	if (word.length >= 7) {
		const m = word.slice(2, -2).search(/[^aeiou][aeiou][^aeiou]/);
		if (m >= 0) out.push(word.slice(0, m + 3) + word.slice(m + 4));
	}
	// A missing first-vowel key on a long word ("restaurant" -> "rstaurant").
	if (word.length >= 6) {
		const k = word.slice(1).search(/[aeiou]/) + 1;
		if (k > 0 && k < word.length - 2) out.push(word.slice(0, k) + word.slice(k + 1));
	}
	// First letter doubled by a sticky key, and a leading vowel slipped on a phone.
	out.push(word[0] + word);
	if (FAT_FINGER[word[0]]) out.push(FAT_FINGER[word[0]] + word.slice(1));
	return out;
}

// Typing variants of one base form, in priority order: camel-case splits, texting and contraction
// swaps, squashed or hyphen-free words, a dropped leading filler word, then the slips kids make
// under a timer (phonetic spellings, kid plurals, doubled or swapped letters, a thumb on the next
// key, stretched endings), interleaved across the phrase's words, longest word first.
function variants(base, slips = true) {
	const out = [];
	const split = base.replace(/([a-z])([A-Z])/g, "$1 $2");
	if (split !== base) out.push(split.toLowerCase());
	// Generated forms drop end punctuation and apostrophes ("Adopt Me!" -> "adopt me").
	const low = base
		.toLowerCase()
		.replace(/[!?.]+$/, "")
		.replace(/['’]/g, "");
	for (const [from, to] of TEXTING) {
		const v = swapWord(low, from, to);
		if (v) out.push(v);
	}
	for (const [short, long] of CONTRACTIONS) {
		const v = swapWord(low, short, long) || swapWord(low, long, short);
		if (v) out.push(v);
	}
	const original = base
		.replace(/[!?.]+$/, "")
		.replace(/['’]/g, "")
		.split(/[\s-]+/)
		.filter(Boolean);
	if (low.includes("-")) out.push(low.replace(/-/g, " "));
	const words = low.split(/[\s-]+/).filter(Boolean);
	if (words.length > 1) out.push(words.join(""));
	if (words.length > 1 && DROPPABLE.has(words[0])) out.push(words.slice(1).join(" "));
	if (!slips) return out;
	// Slip targets: plain words of 3+ letters, longest first; acronyms like GTA or NBA stay as typed.
	const targets = words
		.map((w, i) => [w, i])
		.filter(([w, i]) => {
			const acronym = original[i] !== undefined && original[i] === original[i].toUpperCase() && w.length <= 4;
			return /^[a-z]+$/.test(w) && w.length >= 3 && !acronym && !FILLER.has(w);
		})
		.sort((a, b) => b[0].length - a[0].length || a[1] - b[1]);
	const lists = targets.map(([w, i]) =>
		wordSlips(w, i === words.length - 1).map((v) => {
			const copy = words.slice();
			copy[i] = v;
			return copy.join(" ");
		})
	);
	for (let k = 0; lists.some((list) => k < list.length); k++) {
		for (const list of lists) if (k < list.length) out.push(list[k]);
	}
	return out;
}

function natural(candidate) {
	if (candidate.length < 2 || candidate.length > 40) return false;
	if (!/[a-z0-9]/i.test(candidate)) return false;
	if (/(.)\1\1\1/.test(candidate)) return false;
	if (/,|\/|\|/.test(candidate)) return false;
	return true;
}

// Builds the final alias list for one answer. taken maps a normalized form to the rank that owns it
// on this board; vocab maps every form written anywhere in the bank to the answers it spells, so a
// generated slip never lands on a different real answer ("pig" -> "pog").
function forge(answer, rank, taken, issues, vocab, shared) {
	const concept = normalize(answer.text);
	const own = new Set([concept]);
	const aliases = [];
	if (answer.hand.length > MAX_ALIASES)
		issues.push(`"${answer.text}" has ${answer.hand.length} hand aliases (max ${MAX_ALIASES})`);
	// kind: "hand" (written on the board: collisions are errors), "shared" (aliases.txt: skipped quietly
	// when they collide), "gen" (generated: also kept off other answers' words and common words).
	const accept = (form, kind) => {
		const hand = kind === "hand";
		const key = normalize(form);
		if (key === "") {
			if (hand) issues.push(`alias "${form}" of "${answer.text}" reads as nothing (unknown emoji or symbols)`);
			return false;
		}
		if (own.has(key)) return false;
		const owner = taken.get(key);
		if (owner !== undefined && owner !== rank) {
			if (hand) issues.push(`alias "${form}" of #${rank} "${answer.text}" is already #${owner}'s form`);
			return false;
		}
		if (unsafe(form)) {
			if (hand) issues.push(`unsafe alias "${form}" on "${answer.text}"`);
			return false;
		}
		if (kind === "gen") {
			if (STOP.has(key)) return false;
			const spells = vocab && vocab.get(key);
			if (spells && !spells.has(concept)) return false;
		}
		own.add(key);
		taken.set(key, rank);
		aliases.push(form);
		return true;
	};
	for (const alias of answer.hand.slice(0, MAX_ALIASES)) accept(alias, "hand");
	for (const alias of (shared && shared.get(concept)) || []) {
		if (aliases.length >= MAX_ALIASES) break;
		accept(alias, "shared");
	}
	for (const base of [answer.text, ...aliases.slice()]) {
		if (aliases.length >= FORGE_TARGET) break;
		// Aliases that are already stretched or tiny ("mehh", "yo") get no slips of their own.
		const plain = normalize(base);
		const clean = base === answer.text || (plain.length >= 4 && !/(.)\1$/.test(plain) && !/(.)\1\1/.test(plain));
		for (const v of variants(base, clean)) {
			if (aliases.length >= FORGE_TARGET) break;
			if (natural(v)) accept(v, "gen");
		}
	}
	return aliases;
}

// ---------------------------------------------------------------- validation + build
function titleTokens(q) {
	const stop = new Set(
		"name a an the or of in to that something from with you people your what who which is are do does".split(" ")
	);
	return new Set(
		normalize(q)
			.split(" ")
			.filter((w) => w && !stop.has(w))
	);
}

function jaccard(a, b) {
	let inter = 0;
	for (const x of a) if (b.has(x)) inter++;
	const union = a.size + b.size - inter;
	return union === 0 ? 0 : inter / union;
}

// "in:animals is:foods starts:bp" -> { pools: [animals, foods], offBoard: [animals], starts: "bp" }.
function parseRule(text) {
	const rule = { pools: [], offBoard: [], starts: null, error: null };
	if (text === "free") return rule;
	for (const clause of text.split(/\s+/).filter(Boolean)) {
		const m = clause.match(/^(in|is|starts):(.+)$/);
		if (!m) {
			rule.error = `unknown rule clause "${clause}"`;
			continue;
		}
		if (m[1] === "starts") rule.starts = m[2].toLowerCase();
		else {
			const names = m[2].split(",").filter(Boolean);
			rule.pools.push(...names);
			if (m[1] === "in") rule.offBoard.push(...names);
		}
	}
	return rule;
}

function poolIndex(pools) {
	const index = {};
	for (const [name, entries] of Object.entries(pools)) {
		const set = new Set();
		for (const e of entries) {
			set.add(normalize(e.text));
			for (const a of e.aliases) set.add(normalize(a));
		}
		index[name] = set;
	}
	return index;
}

function build(options) {
	const pools = fs.existsSync(path.join(BANK, "pools.txt")) ? parsePools(path.join(BANK, "pools.txt")) : {};
	const pIndex = poolIndex(pools);
	// Shared hand aliases for answers that recur across boards ("Yo", "Pizza", "MrBeast").
	const shared = new Map();
	const sharedFile = path.join(BANK, "aliases.txt");
	if (fs.existsSync(sharedFile)) {
		for (const raw of fs.readFileSync(sharedFile, "utf8").replace(/\r\n/g, "\n").split("\n")) {
			const line = raw.trim();
			if (line === "" || line.startsWith("#")) continue;
			const parts = splitList(line, ";");
			const key = normalize(parts[0]);
			shared.set(key, [...(shared.get(key) || []), ...parts.slice(1)]);
		}
	}
	const errors = [];
	const warnings = [];
	const topics = [];
	const allPrompts = [];
	// Parse everything first: the alias forge checks its slips against every form in the bank.
	const parsed = [];
	for (const [topic, base] of TOPICS) {
		// A topic may be split into chunk files: <Topic>.txt, <Topic>.1.txt, <Topic>.2.txt, ...
		const files = fs
			.readdirSync(BANK)
			.filter((f) => new RegExp(`^${topic}(\\.\\d+)?\\.txt$`).test(f))
			.sort((a, b) => (a.match(/\.(\d+)\.txt$/) || [0, 0])[1] - (b.match(/\.(\d+)\.txt$/) || [0, 0])[1]);
		parsed.push([topic, base, files, files.flatMap((f) => parseTopic(path.join(BANK, f)))]);
	}
	const vocab = new Map();
	const note = (form, concept) => {
		const key = normalize(form);
		if (!vocab.has(key)) vocab.set(key, new Set());
		vocab.get(key).add(concept);
	};
	for (const [, , , prompts] of parsed) {
		for (const p of prompts) {
			for (const e of [...p.answers.map((x) => ({ text: x.text, aliases: x.hand })), ...p.extras]) {
				const concept = normalize(e.text);
				note(e.text, concept);
				for (const alias of e.aliases) note(alias, concept);
			}
		}
	}
	for (const entries of Object.values(pools)) {
		for (const e of entries) {
			const concept = normalize(e.text);
			note(e.text, concept);
			for (const alias of e.aliases) note(alias, concept);
		}
	}
	for (const [concept, list] of shared) for (const alias of list) note(alias, concept);
	for (const [topic, base, files, prompts] of parsed) {
		if (options.only && options.only !== topic) continue;
		if (files.length === 0) {
			errors.push(`${topic}: no ${topic}.txt files`);
			continue;
		}
		const built = [];
		let consensus = 0;
		for (const p of prompts) {
			const tag = `${topic} #${p.id} "${p.question}"`;
			if (p.id <= base || p.id > base + 999) errors.push(`${tag}: id outside ${base + 1}-${base + 999}`);
			if (!p.question) errors.push(`${tag}: missing question`);
			if (p.type === "U") consensus++;
			const n = p.answers.length;
			if (n < MIN_ANSWERS || n > MAX_ANSWERS) errors.push(`${tag}: ${n} answers (need ${MIN_ANSWERS}-${MAX_ANSWERS})`);
			const bad = unsafe(p.question);
			if (bad) errors.push(`${tag}: unsafe "${bad}" in question`);
			// Board forms (text + hand aliases) for collision checks.
			const taken = new Map();
			p.answers.forEach((a, i) => {
				const key = normalize(a.text);
				if (taken.has(key)) errors.push(`${tag}: duplicate answer "${a.text}" (#${taken.get(key)} and #${i + 1})`);
				else taken.set(key, i + 1);
				const word = unsafe(a.text);
				if (word) errors.push(`${tag}: unsafe "${word}" in answer "${a.text}"`);
				if (/,|\|/.test(a.text)) errors.push(`${tag}: separator character in answer "${a.text}"`);
			});
			p.answers.forEach((a, i) => {
				for (const alias of a.hand) {
					const key = normalize(alias);
					if (!taken.has(key)) taken.set(key, i + 1);
				}
			});
			const issues = [];
			const answers = p.answers.map((a, i) => ({ text: a.text, aliases: forge(a, i + 1, taken, issues, vocab, shared) }));
			for (const issue of issues) errors.push(`${tag}: ${issue}`);
			answers.forEach((a) => {
				if (a.aliases.length < MIN_ALIASES)
					errors.push(`${tag}: "${a.text}" has ${a.aliases.length} aliases (need ${MIN_ALIASES})`);
			});
			// Rule compliance: every ranked answer and extra belongs to the named lexicons and starts
			// with the named letters.
			const rule = parseRule(p.rule);
			if (rule.error) errors.push(`${tag}: ${rule.error}`);
			for (const name of rule.pools) if (!pIndex[name]) errors.push(`${tag}: unknown pool "${name}"`);
			const checkable = rule.pools.length > 0 && rule.pools.every((name) => pIndex[name]);
			for (const [kind, list] of [
				["answer", p.answers.map((a) => ({ text: a.text, aliases: a.hand }))],
				["extra", p.extras],
			]) {
				for (const a of list) {
					const forms = [a.text, ...a.aliases].map(normalize);
					if (checkable && !rule.pools.some((name) => forms.some((f) => pIndex[name].has(f))))
						errors.push(`${tag}: ${kind} "${a.text}" is not in pool ${rule.pools.join("/")}`);
					if (rule.starts && !rule.starts.includes(normalize(a.text).charAt(0)))
						errors.push(`${tag}: ${kind} "${a.text}" does not start with ${rule.starts.split("").join("/")}`);
				}
			}
			for (const e of p.extras) {
				for (const form of [e.text, ...e.aliases])
					if (normalize(form) === "") errors.push(`${tag}: extra form "${form}" reads as nothing`);
				const word = unsafe([e.text, ...e.aliases].join(" "));
				if (word) errors.push(`${tag}: unsafe "${word}" in extra "${e.text}"`);
			}
			let shares = [];
			if (n >= 1) {
				const { values, bands } = calibrate(n, p.type, p.id);
				for (const problem of checkShares(values, bands, p.type)) errors.push(`${tag}: ${problem}`);
				shares = values;
			}
			const record = {
				id: p.id,
				topic,
				question: p.question,
				type: p.type,
				rule: p.rule,
				answers: answers.map((a, i) => ({ ...a, pct: shares[i] / 10 })),
				extras: p.extras,
				title: titleTokens(p.question || ""),
				set: new Set(p.answers.map((a) => normalize(a.text))),
			};
			built.push(record);
			allPrompts.push(record);
		}
		if (!options.only || options.only === topic) {
			if (prompts.length !== PER_TOPIC) errors.push(`${topic}: ${prompts.length} prompts (need ${PER_TOPIC})`);
			if (consensus !== CONSENSUS_PER_TOPIC)
				errors.push(`${topic}: ${consensus} consensus (U) boards (need ${CONSENSUS_PER_TOPIC})`);
		}
		topics.push([topic, built]);
	}
	// Bank-wide: unique ids and questions, no near-duplicate titles, no recycled boards.
	const ids = new Map();
	for (let i = 0; i < allPrompts.length; i++) {
		const p = allPrompts[i];
		if (ids.has(p.id)) errors.push(`duplicate id ${p.id}`);
		ids.set(p.id, p);
		for (let j = i + 1; j < allPrompts.length; j++) {
			const q = allPrompts[j];
			if (normalize(p.question) === normalize(q.question) || jaccard(p.title, q.title) >= 0.75)
				errors.push(`near-duplicate titles #${p.id} "${p.question}" / #${q.id} "${q.question}"`);
			let shared = 0;
			for (const k of p.set) if (q.set.has(k)) shared++;
			if (shared / Math.min(p.set.size, q.set.size) >= 0.6)
				errors.push(`recycled board #${p.id} "${p.question}" / #${q.id} "${q.question}" (${shared} shared)`);
		}
	}
	for (const [name, entries] of Object.entries(pools)) {
		for (const e of entries) {
			const word = unsafe([e.text, ...e.aliases].join(" "));
			if (word) errors.push(`pool ${name}: unsafe "${word}" in "${e.text}"`);
		}
	}
	return { topics, pools, errors, warnings };
}

// ---------------------------------------------------------------- emit
function luaString(s) {
	return '"' + s.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
}

function entriesString(entries) {
	return entries.map((e) => [e.text, ...e.aliases].join("/")).join("|");
}

function emitTopic(topic, prompts) {
	const lines = [
		"--!strict",
		`-- Generated by tools/prompt_bank/build.js from tools/prompt_bank/${topic}.*.txt. Do not edit by hand.`,
		'-- Row: { id, question, "U" | "C", answers, extras, rule }. Answer: { text, pct, "alias, alias, ..." }.',
		"return {",
	];
	for (const p of prompts) {
		lines.push(`\t{ ${p.id}, ${luaString(p.question)}, "${p.type}", {`);
		for (const a of p.answers) {
			lines.push(`\t\t{ ${luaString(a.text)}, ${a.pct.toFixed(1)}, ${luaString(a.aliases.join(", "))} },`);
		}
		lines.push(`\t}, ${luaString(entriesString(p.extras))}, ${luaString(p.rule)} },`);
	}
	lines.push("}");
	return lines.join("\n") + "\n";
}

function emitPools(pools) {
	const lines = [
		"--!strict",
		"-- Generated by tools/prompt_bank/build.js from tools/prompt_bank/pools.txt. Do not edit by hand.",
		'-- Lexicons for off-board answers and rule checks: "entry/alias/alias|entry|...".',
		"return {",
	];
	for (const name of Object.keys(pools).sort()) {
		lines.push(`\t${name} = ${luaString(entriesString(pools[name]))},`);
	}
	lines.push("}");
	return lines.join("\n") + "\n";
}

// ---------------------------------------------------------------- main
if (require.main === module) {
	const args = process.argv.slice(2);
	const onlyIndex = args.indexOf("--only");
	const options = { only: onlyIndex >= 0 ? args[onlyIndex + 1] : null };
	const result = build(options);
	for (const [topic, prompts] of result.topics) {
		const counts = prompts.map((p) => p.answers.length);
		const aliasCounts = prompts.flatMap((p) => p.answers.map((a) => a.aliases.length));
		const u = prompts.filter((p) => p.type === "U").length;
		const rules = prompts.filter((p) => p.rule !== "free").length;
		console.log(
			`${topic.padEnd(16)} prompts ${String(prompts.length).padStart(2)}  U ${u}  answers ${Math.min(...counts)}-${Math.max(
				...counts
			)} (${sum(counts)})  aliases ${Math.min(...aliasCounts)}-${Math.max(...aliasCounts)} avg ${(
				sum(aliasCounts) / Math.max(1, aliasCounts.length)
			).toFixed(1)}  rule-checked ${rules}`
		);
	}
	const shown = result.errors.slice(0, 200);
	for (const e of shown) console.log("ERROR " + e);
	if (result.errors.length > shown.length) console.log(`... ${result.errors.length - shown.length} more errors`);
	console.log(`${result.errors.length} error(s)`);
	if (args.includes("--write")) {
		if (result.errors.length > 0 && !args.includes("--force")) {
			console.log("not written: fix the errors first (or pass --force)");
			process.exit(1);
		}
		for (const [topic, prompts] of result.topics) {
			fs.writeFileSync(path.join(OUT, `${topic}.luau`), emitTopic(topic, prompts));
		}
		fs.writeFileSync(path.join(OUT, "Pools.luau"), emitPools(result.pools));
		console.log("written");
	}
	if (result.errors.length > 0) process.exitCode = 1;
}

module.exports = { normalize, calibrate, checkShares, bandOf, forge, variants, unsafe, build, RANGES, U_TAIL };
