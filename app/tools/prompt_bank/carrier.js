// Packs files into an RGB PNG "carrier" so big sources reach Studio without pasting them through MCP.
//   node tools/prompt_bank/carrier.js <name> <studioPath>=<file> [<studioPath>=<file> ...]
// Writes <Studio>/content/textures/noillirk/<name>-<hash>.png (a NEW name each time: Studio caches
// rbxasset URLs) and prints the rbxasset URL plus the manifest. tools/prompt_bank/carrier_apply.luau
// decodes it in Edit mode, checks every file's length + djb2 and writes the scripts.
// Container: "NLPK1\n" <manifest JSON> "\n" <file bytes...>, then zero padding to fill the image.
"use strict";
const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const crypto = require("crypto");
const { execSync } = require("child_process");

function crc32(buf) {
	let c = ~0;
	for (const byte of buf) {
		c ^= byte;
		for (let k = 0; k < 8; k++) c = (c >>> 1) ^ (0xedb88320 & -(c & 1));
	}
	return ~c >>> 0;
}

function chunk(type, data) {
	const len = Buffer.alloc(4);
	len.writeUInt32BE(data.length);
	const td = Buffer.concat([Buffer.from(type, "ascii"), data]);
	const crc = Buffer.alloc(4);
	crc.writeUInt32BE(crc32(td));
	return Buffer.concat([len, td, crc]);
}

function djb2(buf) {
	let h = 5381;
	for (const b of buf) h = (h * 33 + b) % 4294967296;
	return h;
}

function studioTextures() {
	const exe = execSync(
		'powershell -NoProfile -Command "(Get-Process RobloxStudioBeta | Select-Object -First 1).Path"'
	)
		.toString()
		.trim();
	if (!exe) throw new Error("Roblox Studio is not running");
	return path.join(path.dirname(exe), "content", "textures", "noillirk");
}

function main() {
	const [name, ...pairs] = process.argv.slice(2);
	if (!name || pairs.length === 0) {
		console.log("usage: carrier.js <name> <studioPath>=<file> ...");
		process.exit(1);
	}
	const manifest = [];
	const blobs = [];
	for (const pair of pairs) {
		const at = pair.indexOf("=");
		const target = pair.slice(0, at);
		// Scripts are stored exactly as Studio will hold them: LF endings, no trailing newline.
		const text = fs.readFileSync(pair.slice(at + 1), "utf8").replace(/\r\n/g, "\n").replace(/\n+$/, "");
		const bytes = Buffer.from(text, "utf8");
		manifest.push({ path: target, size: bytes.length, djb2: djb2(bytes) });
		blobs.push(bytes);
	}
	const payload = Buffer.concat([Buffer.from("NLPK1\n" + JSON.stringify(manifest) + "\n", "utf8"), ...blobs]);
	const width = 1024;
	const height = Math.ceil(payload.length / 3 / width);
	if (height > 1024) throw new Error(`payload ${payload.length} bytes needs ${height} rows; split it`);
	const raw = Buffer.alloc((width * 3 + 1) * height);
	for (let y = 0; y < height; y++) {
		raw[y * (width * 3 + 1)] = 0;
		payload.copy(raw, y * (width * 3 + 1) + 1, y * width * 3, Math.min(payload.length, (y + 1) * width * 3));
	}
	const ihdr = Buffer.alloc(13);
	ihdr.writeUInt32BE(width, 0);
	ihdr.writeUInt32BE(height, 4);
	ihdr[8] = 8; // bit depth
	ihdr[9] = 2; // RGB
	const png = Buffer.concat([
		Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
		chunk("IHDR", ihdr),
		chunk("IDAT", zlib.deflateSync(raw, { level: 9 })),
		chunk("IEND", Buffer.alloc(0)),
	]);
	const hash = crypto.createHash("sha1").update(payload).digest("hex").slice(0, 10);
	const dir = studioTextures();
	fs.mkdirSync(dir, { recursive: true });
	const file = `${name}-${hash}.png`;
	fs.writeFileSync(path.join(dir, file), png);
	console.log(`rbxasset://textures/noillirk/${file}`);
	console.log(`${width}x${height}, ${payload.length} bytes, ${manifest.length} files`);
	for (const m of manifest) console.log(`  ${m.path} ${m.size} ${m.djb2}`);
}

main();
