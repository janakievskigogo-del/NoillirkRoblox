--!strict
-- lune run tests/Balloons.spec
-- The balloon sets: every one in the catalogue is drawn, every picture stays on its grid, what the strips show is what was
-- drawn, a pop always ends, and balloons that are gone turn into the starter. `lune run tests/Balloons.spec dump <file>` writes the pictures out.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local function load(path: string, required: { [any]: any }): any
	local env: { [string]: any } = table.clone(roblox) :: any
	local shared = { Config = "Config" }
	env.game = {
		GetService = function()
			return { Shared = shared }
		end,
	}
	env.script = { Parent = { World = { Art = "Art" }, Screen = "Screen", BalloonArt = "BalloonArt" } }
	env.require = function(name: string)
		return required[name]
	end
	return luau.load(fs.readFile(path), { debugName = path, environment = env })()
end
local Config = load("src/shared/Config.luau", {})
local BalloonArt = load("src/client/BalloonArt.luau", {})
local Screen = {
	frame = function(parent: any, props: { [string]: any })
		local frame = roblox.Instance.new("Frame")
		frame.BackgroundTransparency = 1
		for key, value in props do
			(frame :: any)[key] = value
		end
		frame.Parent = parent
		return frame
	end,
}
local build = load("src/client/Balloons.luau", {
	Config = Config,
	Art = load("src/client/World/Art.luau", {}),
	Screen = Screen,
	BalloonArt = BalloonArt,
})
local W, H = BalloonArt.W, BalloonArt.H

local function moment(more: { [string]: any }): any
	local s: { [string]: any } =
		{ climb = 0, rush = 0, x = 0, y = -69, scared = false, word = "SKY", flip = 1, fuse = nil }
	for key, value in more do
		s[key] = value
	end
	return s
end
local function draw(id: string, i: number, t: number, s: any): buffer
	local set = BalloonArt.sets[id]
	local g = buffer.create(W * H * 2)
	set.paint(g, i, set.frame(i, t, s), {})
	return g
end

if process.args[1] == "dump" then
	local lines = {}
	for index, color in BalloonArt.palette do
		table.insert(lines, `{index} {color:ToHex()}`)
	end
	for _, item in Config.Skins do
		if BalloonArt.sets[item.id] then
			local set = BalloonArt.sets[item.id]
			for i = 1, 3 do
				for column = 0, 3 do
					local g
					if column < 3 then
						g = draw(
							item.id,
							i,
							1.3 + column * 1.7,
							moment({
								climb = if column == 1 then 1 else 0,
								rush = column * 1.7,
								scared = column == 2,
								x = (i - 2) * 38,
								y = -69 - (if i == 2 then 15 else 0),
								word = ({ "SKY", "WOW", "OOF" })[column + 1],
								fuse = 1 - column * 0.4,
							})
						)
					else
						g = buffer.create(W * H * 2)
						set.pop(
							g,
							i,
							0.05 + i * 0.12,
							set.frame(i, 1, moment({ word = "OOF" })),
							{ x = 0, y = 0, turn = 0, scale = 1 },
							function() end
						)
					end
					local cells = {}
					for n = 0, W * H - 1 do
						table.insert(cells, tostring(buffer.readu16(g, n * 2)))
					end
					table.insert(lines, `{item.id} {i} {column} {table.concat(cells, ",")}`)
				end
			end
		end
	end
	fs.writeFile(process.args[2], table.concat(lines, "\n"))
	return
end

-- The colour a canvas shows in the middle of a pixel, as the engine blends its strips.
local function seen(canvas: any): { [number]: any }
	local cells = {}
	local strips = {}
	for _, strip in canvas:GetChildren() do
		if strip:IsA("Frame") then
			table.insert(strips, strip)
		end
	end
	table.sort(strips, function(a, b)
		return a.ZIndex < b.ZIndex
	end)
	for _, strip in strips do
		local y = strip.Position.Y.Offset / 2 + BalloonArt.CY
		assert(strip.Position.X.Offset == -W and strip.Size == roblox.UDim2.fromOffset(W * 2, 2))
		assert(y == math.floor(y) and y >= 0 and y < H, "A strip lies on one row of the grid")
		local gradient = strip:FindFirstChildWhichIsA("UIGradient")
		local colors, clears = gradient.Color.Keypoints, gradient.Transparency.Keypoints
		assert(#colors <= 20 and #clears <= 20, "A gradient holds 20 keys")
		for x = 0, W - 1 do
			local at = (x + 0.5) / W
			local function before(keys: { any }): any
				local found = keys[1]
				for _, key in keys do
					if key.Time <= at then
						found = key
					end
				end
				return found.Value
			end
			local clear = before(clears)
			if clear < 1 then
				cells[y * W + x] = { color = before(colors), clear = clear }
			end
		end
	end
	return cells
end

local sets = 0
for index, item in Config.Skins do
	assert(item.price % 50 == 0, `{item.id}: a round price`)
	sets += 1
	assert(BalloonArt.sets[item.id], `{item.id} is drawn`)
	assert(item.name and item.blurb, `{item.id} has a name and a line for the Shop`)
	assert(index == 1 or item.price > Config.Skins[index - 1].price, "The shelf runs from cheap to dear")
end
assert(sets == 10, "Ten sets")
for id in BalloonArt.sets do
	local listed = false
	for _, item in Config.Skins do
		listed = listed or item.id == id
	end
	assert(listed, `{id} can be had`)
end
assert(Config.Skins[1].id == "Classics" and Config.Skins[1].price == 0, "Everyone starts with the Classics")
assert(Config.Skins[2].id == "Crew" and Config.Skins[2].price > 0, "The Crew is the first set to save up for")

for id, set in BalloonArt.sets do
	local host = roblox.Instance.new("Frame")
	local bundle = build(host)
	bundle.skin(id)
	local holder = bundle.root:FindFirstChild(id)
	local canvases = {}
	local time = 5
	local pictures: { [string]: boolean } = {}
	for step = 1, 400 do
		time += 1 / 30
		local climb = if step > 120 and step < 220 then 1 else 0
		if step == 120 then
			bundle.cheer()
		elseif step == 260 then
			bundle.pop(3, 3)
		end
		bundle.clock(if step > 200 then nil else 1 - step / 200)
		bundle.update(time, if step >= 260 then 2 else 3, climb, false, 0, 0)
		if step == 1 then
			for _, child in holder:GetChildren() do
				if child.Name == "Balloon" then
					table.insert(canvases, child)
				end
			end
			assert(#canvases == 3)
		end
		if step % 20 == 0 then
			for i, canvas in canvases do
				local cells = seen(canvas)
				local count, key = 0, {}
				for n, cell in cells do
					count += 1
					local x, y = n % W, n // W
					assert(
						x > 0 and x < W - 1 and (y > 0 or id == "ShortFuse" or id == "Twisties") and y < H - 1,
						`{id} {i}: nothing is cut off by the grid`
					)
					table.insert(key, `{n}{cell.color:ToHex()}`)
				end
				assert(not canvas.Visible or count > 40, `{id} {i}: a balloon is there ({count})`)
				table.sort(key)
				pictures[table.concat(key, ",")] = true
			end
		end
		if step == 263 then
			assert(holder.Popped.Visible, `{id}: the pop is on screen`)
			assert(not canvases[3].Visible, `{id}: the popped balloon is gone`)
		elseif step == 320 then
			assert(not holder.Popped.Visible, `{id}: the pop has ended`)
			for _, child in holder:GetChildren() do
				assert(child.Name ~= "PopPixel" or not child.Visible, `{id}: no loose pixel stays`)
			end
		end
	end
	local distinct = 0
	for _ in pictures do
		distinct += 1
	end
	if id == "Classics" then
		assert(distinct == 3, "The Classics never change")
	else
		assert(distinct > 3, `{id} moves ({distinct} pictures)`)
	end

	-- What the strips show is what was drawn, for each of the three.
	bundle = build(roblox.Instance.new("Frame"))
	bundle.skin(id)
	bundle.update(1, 3, 0, false, 0, 0)
	table.clear(canvases)
	for _, child in bundle.root:FindFirstChild(id):GetChildren() do
		if child.Name == "Balloon" then
			table.insert(canvases, child)
		end
	end
	for i = 1, 3 do
		local still = 9 + i
		for n = 1, 2 do
			bundle.update(still, 3, 0, false, 0, 0) -- twice: no time passes on the second, so it shows this very moment
			if n == 2 then
				local form = canvases[i].Position
				local want = draw(
					id,
					i,
					math.floor(still * 12 + i / 3) / 12,
					moment({ rush = 0, x = form.X.Offset, y = form.Y.Offset, word = "SKY" })
				)
				if id ~= "LoudLetters" and id ~= "SkyHoles" then
					local cells = seen(canvases[i])
					for cell = 0, W * H - 1 do
						local c = buffer.readu16(want, cell * 2)
						local shown = cells[cell]
						assert((c ~= 0) == (shown ~= nil), `{id} {i}: pixel {cell % W},{cell // W}`)
						if c ~= 0 then
							local faint = c >= BalloonArt.FAINT
							assert(
								shown.color == BalloonArt.palette[if faint then c - BalloonArt.FAINT else c]
									and (shown.clear > 0) == faint,
								`{id} {i}: colour of {cell % W},{cell // W}`
							)
						end
					end
				end
			end
		end
	end
end

-- Changing balloons leaves nothing behind, and an id that is no longer sold wears the starter.
do
	local bundle = build(roblox.Instance.new("Frame"))
	for _, id in { "Sunrise", "SkyHoles", "Starlight", "Mint", "Twisties", "Twisties", "Crew", "Classics" } do
		bundle.skin(id)
		bundle.update(3, 3, 0, false, 0, 0)
		local want = if BalloonArt.sets[id] then id else "Classics"
		local held = bundle.root:GetChildren()
		assert(#held == 1 and held[1].Name == want, `{id} shows {want}`)
	end
end

for count = 1, 4 do
	for _, mood in { "idle", "good", "lost" } do
		assert(#BalloonArt.word(count, mood) == math.min(count, 3), "A letter for every balloon")
	end
end
print("Balloons.spec passed")
