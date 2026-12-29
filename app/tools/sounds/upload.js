// Gets the sounds ready for Roblox and puts the asset ids in the game's list.
//   node tools/sounds/upload.js prepare        copies the 133 files to build/sound-upload (folders of 50, the most
//                                              the Creator Dashboard takes at once; without ID verification an
//                                              account may import 100 per 30 days, so the least needed come last)
//   node tools/sounds/upload.js ids <file>     reads `name id` pairs, one per line ("Noillirk ui_click 123"), and
//                                              writes them into src/client/SoundList.luau; refuses anything odd
//   ... ids <file> <SoundList copy>            the same on a copy
const fs = require("fs"), path = require("path");
const app = path.join(__dirname, "../..");
const LIST = path.join(app, "src/client/SoundList.luau");
const OUT = path.join(app, "build/sound-upload");
const PREFIX = "Noillirk ";
const BATCH = 50;
const ORDER = ["ui", "gameplay", "results", "world", "emotes", "mascots"];

function cues(source) {
	const found = [];
	let group = "";
	for (const line of source.split(/\r?\n/)) {
		const head = line.match(/^\t-- (\w+)$/);
		if (head) group = head[1];
		const cue = line.match(/^\t(\w+) = \{.*\bid = (\d+)/);
		if (cue) found.push({ name: cue[1], group, id: cue[2], ext: /ogg = true/.test(line) ? "ogg" : "mp3" });
	}
	return found;
}

function prepare() {
	const all = cues(fs.readFileSync(LIST, "utf8")).filter((cue) => cue.id === "0");
	all.sort((a, b) => ORDER.indexOf(a.group) - ORDER.indexOf(b.group));
	const files = all.map((cue) => {
		const from = path.join(app, "assets/sounds", cue.group, `${cue.name}.${cue.ext}`);
		if (!fs.existsSync(from)) throw new Error("Missing file: " + from);
		return { ...cue, from };
	});
	fs.rmSync(OUT, { recursive: true, force: true });
	const lines = ["folder,file,sound,group,size_kb"];
	files.forEach((file, i) => {
		const folder = `batch-${Math.floor(i / BATCH) + 1}`;
		fs.mkdirSync(path.join(OUT, folder), { recursive: true });
		const as = `${PREFIX}${file.name}.${file.ext}`;
		fs.copyFileSync(file.from, path.join(OUT, folder, as));
		lines.push([folder, as, file.name, file.group, (fs.statSync(file.from).size / 1024).toFixed(1)].join(","));
	});
	fs.writeFileSync(path.join(OUT, "list.csv"), lines.join("\r\n") + "\r\n");
	console.log(`${files.length} files in ${OUT}`);
}

function ids(file, list = LIST) {
	const plain = (text) => text.toLowerCase().replace(/\.(mp3|ogg)$/, "").replace(/[^a-z0-9]/g, "");
	let source = fs.readFileSync(list, "utf8");
	const known = new Map(cues(source).map((cue) => [plain(PREFIX + cue.name), cue]));
	const wanted = new Map(), used = new Map();
	for (const line of fs.readFileSync(file, "utf8").split(/\r?\n/).filter((text) => text.trim())) {
		const pair = line.match(/^(.+?)[\s,]+(\d{6,})$/);
		if (!pair) throw new Error("Not a `name id` line: " + line);
		const cue = known.get(plain(pair[1]));
		if (!cue) throw new Error("Not one of our sounds: " + pair[1]);
		if (wanted.has(cue.name) && wanted.get(cue.name) !== pair[2]) throw new Error("Two ids for " + cue.name);
		if (used.has(pair[2]) && used.get(pair[2]) !== cue.name) throw new Error("One id for two sounds: " + pair[2]);
		if (cue.id !== "0" && cue.id !== pair[2]) throw new Error(`${cue.name} already has the id ${cue.id}`);
		wanted.set(cue.name, pair[2]);
		used.set(pair[2], cue.name);
	}
	for (const [name, id] of wanted) {
		source = source.replace(new RegExp(`^(\\t${name} = \\{.*\\bid = )\\d+`, "m"), (_, start) => start + id);
	}
	fs.writeFileSync(list, source);
	const left = cues(source).filter((cue) => cue.id === "0").map((cue) => cue.name);
	console.log(`${wanted.size} ids written, ${left.length} still missing${left.length ? ": " + left.join(", ") : ""}`);
}

const [command, ...rest] = process.argv.slice(2);
if (command === "prepare") prepare();
else if (command === "ids" && rest[0]) ids(...rest);
else console.log("Use: prepare | ids <file>");
