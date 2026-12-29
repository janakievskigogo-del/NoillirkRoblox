--!strict
-- lune run tests/PetMarkers.spec
-- Every mascot in Config.Mascots has its own chunky 16x16 altitude-ruler marker (no placeholders), each one
-- drawn inside the canvas with a 1-art-pixel #0F172A outline, all distinct, drawn on the ruler line at 2 GUI px
-- per art pixel (about 28-32 px), and Noillirk Prime is the purple / white / gold winged dragon (not a golden
-- capybara).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Config = luau.load(fs.readFile("src/shared/Config.luau"), {
	debugName = "Config",
	environment = { Color3 = roblox.Color3 },
})()
local PetMarkers = luau.load(fs.readFile("src/client/PetMarkers.luau"), { debugName = "PetMarkers" })()

local SIZE = PetMarkers.size
assert(SIZE >= 14 and SIZE <= 16, `Markers are 14-16 px ({SIZE})`)
assert(PetMarkers.outline == "0F172A", "The outline colour is #0F172A")
local SCALE = PetMarkers.scale
assert(SCALE == 2, `The ruler draws markers at 2 GUI px per art pixel ({SCALE})`)

-- 1:1 with the roster: one marker per mascot and nothing extra.
local ids: { [string]: boolean } = {}
for _, mascot in Config.Mascots do
	ids[mascot.id] = true
	assert(PetMarkers.markers[mascot.id], `{mascot.id} ({mascot.name}) has its own ruler marker`)
end
ids.CrackedEgg = true -- the starter pet: every stage shares one marker
assert(PetMarkers.markers.CrackedEgg, "The Cracked Egg has its own ruler marker")
local count = 0
for id in PetMarkers.markers do
	count += 1
	assert(ids[id], `Marker {id} matches a mascot in Config.Mascots`)
end
assert(
	count == #Config.Mascots + 1 and count == 40,
	`40 markers for 39 mascots and the egg (got {count} / {#Config.Mascots})`
)

local function paint(id: string): { { string? } }
	local marker = PetMarkers.markers[id]
	assert(marker.palette[1] == PetMarkers.outline, `{id}: colour 1 is the outline`)
	local rects = marker.rects
	assert(#rects % 5 == 0 and #rects > 0, `{id}: rects are x, y, w, h, colour quintuples`)
	local grid: { { string? } } = {}
	for y = 0, SIZE - 1 do
		grid[y] = {}
	end
	local lastBase = 0
	for i = 1, #rects, 5 do
		local x, y, w, h, c = rects[i], rects[i + 1], rects[i + 2], rects[i + 3], rects[i + 4]
		assert(
			w >= 1 and h >= 1 and x >= 0 and y >= 0 and x + w <= SIZE and y + h <= SIZE,
			`{id}: rect inside {SIZE}x{SIZE}`
		)
		assert(marker.palette[c], `{id}: colour index {c} is in its palette`)
		assert(
			math.floor(x) == x and math.floor(y) == y and math.floor(w) == w and math.floor(h) == h,
			`{id}: whole pixels`
		)
		if c == 1 then
			lastBase = i
		end
		for yy = y, y + h - 1 do
			for xx = x, x + w - 1 do
				grid[yy][xx] = marker.palette[c]
			end
		end
	end
	-- The silhouette is drawn first, under every colour.
	for i = 1, lastBase, 5 do
		assert(rects[i + 4] == 1, `{id}: outline rects come before colour rects`)
	end
	return grid
end

local seen: { [string]: string } = {}
local biggest = 0
for _, mascot in Config.Mascots do
	local id = mascot.id
	local grid = paint(id)
	local filled, minX, maxX, minY, maxY = 0, SIZE, -1, SIZE, -1
	local colours: { [string]: boolean } = {}
	for y = 0, SIZE - 1 do
		for x = 0, SIZE - 1 do
			local c = grid[y][x]
			if c then
				filled += 1
				colours[c] = true
				minX, maxX, minY, maxY =
					math.min(minX, x), math.max(maxX, x), math.min(minY, y), math.max(maxY, y)
				-- Every edge pixel of the silhouette is the dark outline: a crisp 1px border all round.
				local edge = x == 0 or y == 0 or x == SIZE - 1 or y == SIZE - 1
				for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local nx, ny = x + d[1], y + d[2]
					if nx >= 0 and ny >= 0 and nx < SIZE and ny < SIZE and not grid[ny][nx] then
						edge = true
					end
				end
				if edge then
					assert(c == PetMarkers.outline, `{id}: edge pixel {x},{y} is outlined in #0F172A`)
				end
			end
		end
	end
	local w, h = maxX - minX + 1, maxY - minY + 1
	assert(math.max(w, h) >= 12, `{id} is chunky: it fills the marker ({w}x{h})`)
	local shown = math.max(w, h) * SCALE
	assert(shown >= 24 and shown <= 32, `{id} is big on the ruler line: {shown} px across (24-32)`)
	biggest = math.max(biggest, shown)
	local n = 0
	for _ in colours do
		n += 1
	end
	assert(n >= 3, `{id} uses at least two colours plus the outline`)
	-- Distinct art for every pet.
	local rows = {}
	for y = 0, SIZE - 1 do
		local row = {}
		for x = 0, SIZE - 1 do
			row[x + 1] = grid[y][x] or "."
		end
		rows[y + 1] = table.concat(row, ",")
	end
	local key = table.concat(rows, "/")
	assert(not seen[key], `{id} looks different from {seen[key]}`)
	seen[key] = id
end

-- Noillirk Prime: the purple / white / gold winged serpentine dragon with cyan starlight, never a golden capybara.
local prime = PetMarkers.markers.NoillirkPrime
local palette: { [string]: boolean } = {}
for _, hex in prime.palette do
	palette[hex] = true
end
for _, hex in { "FACC15", "8B5CF6", "FFFBEB", "38BDF8" } do
	assert(palette[hex], `Noillirk Prime uses #{hex}`)
end
for _, hex in PetMarkers.markers.Capybara.palette do
	assert(
		hex == PetMarkers.outline or not palette[hex],
		`Noillirk Prime shares no capybara colours (#{hex})`
	)
end

assert(biggest >= 28, `The markers reach at least 28 px on the ruler ({biggest})`)
print(
	`PetMarkers passed: {count} distinct {SIZE}x{SIZE} outlined markers at {SCALE}x ({SIZE * SCALE} px), 1:1 with Config.Mascots`
)
