--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local modules: { [string]: any } = { Sounds = {} }
local shared = { Theme = "Theme", AltitudeCurve = "AltitudeCurve" }
local client = {
	Ui = "Ui",
	Screen = "Screen",
	Sounds = "Sounds",
	World = { Art = "Art" },
	Mascots = { Pixel = "Pixel" },
	Spectacles = { Kit = "Kit" },
}

local function loadModule(name: string, path: string, parent: any?)
	local env: { [string]: any } = table.clone(roblox)
	env.script = { Parent = parent or client }
	env.require = function(id: string)
		return assert(modules[id], id)
	end
	env.game = {
		GetService = function()
			return {
				Shared = shared,
				WaitForChild = function()
					return shared
				end,
			}
		end,
	}
	env.Random = {
		new = function(seed: number)
			local state = seed
			local function nextNumber(_self: any, low: number?, high: number?)
				local a, b = low or 0, high or 1
				state = state * 48271 % 2147483647
				return a + (b - a) * state / 2147483647
			end
			return {
				NextNumber = nextNumber,
				NextInteger = function(self: any, low: number, high: number)
					return math.floor(nextNumber(self, low, high + 1))
				end,
			}
		end,
	}
	modules[name] = luau.load(fs.readFile(path), { debugName = name, environment = env })()
end

loadModule("Theme", "src/shared/Theme.luau")
loadModule("AltitudeCurve", "src/shared/AltitudeCurve.luau")
loadModule("Ui", "src/client/Ui.luau")
loadModule("Screen", "src/client/Screen.luau")
loadModule("Bands", "src/client/World/Bands.luau")
loadModule("Art", "src/client/World/Art.luau", { Bands = "Bands" })
loadModule("Pixel", "src/client/Mascots/Pixel.luau", { Parent = client })
loadModule("Kit", "src/client/Spectacles/Kit.luau", { Parent = client })
loadModule("SkyTakeover", "src/client/SkyTakeover.luau")

local function named(root: any, name: string): { any }
	local matches = {}
	for _, node in root:GetDescendants() do
		if node.Name == name then
			table.insert(matches, node)
		end
	end
	return matches
end

local function palette(root: any): ({ [string]: boolean }, boolean)
	local colors: { [string]: boolean } = {}
	local gap = false
	for _, node in root:GetDescendants() do
		assert(not node:IsA("UICorner"), "The new scenes use square pixel art")
		if node:IsA("UIGradient") then
			local keys = node.Color.Keypoints
			assert(#keys <= 20 and #node.Transparency.Keypoints <= 20)
			for _, key in keys do
				colors[key.Value:ToHex():upper()] = true
			end
			for _, key in node.Transparency.Keypoints do
				gap = gap or (key.Time > 0 and key.Time < 1 and key.Value == 1)
			end
		end
	end
	return colors, gap
end

local function assertPalette(colors: { [string]: boolean }, expected: { string })
	for _, hex in expected do
		assert(colors[hex], "Missing pixel shade " .. hex)
	end
end

-- Sample the visible scanlines in sprite space. Transparent gradient stops and
-- hidden pool rows must remain holes in the silhouette.
local function silhouette(sprite: any, width: number, height: number)
	local rows = table.create(height)
	for y = 1, height do
		rows[y] = table.create(width, false)
	end
	for _, row in sprite:GetChildren() do
		if not row.Visible then
			continue
		end
		local keys = row:FindFirstChildOfClass("UIGradient").Transparency.Keypoints
		local y0 = math.round(row.Position.Y.Scale * height) + 1
		local y1 = math.round((row.Position.Y.Scale + row.Size.Y.Scale) * height)
		for i = 1, #keys - 1 do
			if keys[i].Value ~= 0 or keys[i + 1].Value ~= 0 then
				continue
			end
			local function column(t: number)
				return math.round((row.Position.X.Scale + t * row.Size.X.Scale) * width)
			end
			for x = column(keys[i].Time) + 1, column(keys[i + 1].Time) do
				for y = y0, y1 do
					rows[y][x] = true
				end
			end
		end
	end
	return rows
end

local function runs(row: { boolean }): number
	local count = 0
	for x, solid in row do
		if solid and not row[x - 1] then
			count += 1
		end
	end
	return count
end

local function waveShape(wave: any)
	local grid = silhouette(wave, 24, 9)
	local top, right, spans = 10, 0, 0
	for y, row in grid do
		top = if table.find(row, true) then math.min(top, y) else top
		spans = math.max(spans, runs(row))
		for x, solid in row do
			if solid then
				right = math.max(right, x)
			end
		end
	end
	return { top = top, right = right, spans = spans, height = wave.Size.Y.Offset * (10 - top) / 9 }
end

local Kit, Screen, SkyTakeover = modules.Kit, modules.Screen, modules.SkyTakeover
local host = roblox.Instance.new("Frame")
local sky = SkyTakeover.create(host, 2)
local root = host:FindFirstChild("SkyTakeover") :: any
root.AbsolutePosition = roblox.Vector2.zero
for _, width in { 375, 1600 } do
	root.AbsoluteSize = roblox.Vector2.new(width, 650)
	local anchor = roblox.Vector2.new(width / 2, 325)
	local function seek(id: string, seconds: number)
		sky.play(id, 1, anchor, nil, seconds)
		sky.update(1 / 60)
	end

	local prime = "NoillirkPrime"
	seek(prime, 0)
	local night = root:FindFirstChild(prime) :: any
	assert(night.BackgroundColor3 == roblox.Color3.fromHex("#090D26") and night.BackgroundTransparency < 0.1)
	local banks = { night.BackPuffs, night.MiddlePuffs, night.FrontPuffs }
	local positions = {}
	local previousHeight, previousLight = 0, 0
	for i, bank in banks do
		local mask = silhouette(bank, 200, 80)
		local columns = table.create(200, false)
		for _, row in mask do
			for x, solid in row do
				columns[x] = columns[x] or solid
			end
		end
		assert(runs(columns) >= 2, bank.Name .. " has sky gaps from top to bottom")
		local colors = palette(bank)
		local brightest = 0
		for hex in colors do
			brightest = math.max(brightest, roblox.Color3.fromHex(hex).R)
		end
		assert(
			brightest > previousLight and bank.Size.Y.Offset > previousHeight,
			"Nearer puffs are brighter and larger"
		)
		assert(bank.BackgroundTransparency == 1)
		previousHeight, previousLight = bank.Size.Y.Offset, brightest
		positions[i] = bank.Position.X.Offset
	end
	assertPalette(palette(banks[3]), { "FFFFFF", "CBD5E1", "94A3B8", "536277" })
	local stars, waves = named(night, "PrimeStar"), named(night, "CloudWave")
	assert(#stars == 15 and #waves == 3)
	assert(
		banks[1].ZIndex < banks[2].ZIndex
			and banks[2].ZIndex < waves[1].ZIndex
			and waves[1].ZIndex < banks[3].ZIndex
	)
	local allocated = sky.activeCount()
	assert(allocated == Kit.guiCount(root) + 1 and allocated <= SkyTakeover.activeLimit)
	local fade = stars[1].BackgroundTransparency
	seek(prime, 5)
	local speeds = {}
	for i, bank in banks do
		local delta = bank.Position.X.Offset - positions[i]
		assert(delta ~= 0 and not speeds[delta], "The three depths drift independently")
		speeds[delta] = true
	end
	assert(stars[1].BackgroundTransparency ~= fade)

	-- Observe the shared spawn cadence across the seeded schedule, including its wrap.
	local visible, born = {}, {}
	local starts, xValues = {}, {}
	local firstBirth, firstWave
	seek(prime, 0)
	for i, wave in waves do
		visible[i] = wave.Visible
	end
	for tick = 1, 2200 do
		local t = tick / 20
		seek(prime, t)
		for i, wave in waves do
			if wave.Visible and not visible[i] then
				born[i] = t
				table.insert(starts, t)
				xValues[wave.Position.X.Offset] = true
				if not firstBirth then
					firstBirth, firstWave = t, wave
				end
			elseif not wave.Visible and visible[i] and born[i] then
				assert(math.abs(t - born[i] - 2.6) <= 0.051, "Each pooled slot finishes its lifecycle")
			end
			visible[i] = wave.Visible
		end
	end
	assert(#starts >= 36 and firstBirth and firstWave)
	local minGap, maxGap, uniqueX = math.huge, 0, 0
	for i = 2, #starts do
		local gap = starts[i] - starts[i - 1]
		assert(gap >= 0.6 - 0.051 and gap <= 3 + 0.051, "Every start is 0.6 to 3 seconds after the last")
		minGap, maxGap = math.min(minGap, gap), math.max(maxGap, gap)
	end
	for _ in xValues do
		uniqueX += 1
	end
	assert(maxGap - minGap > 1 and uniqueX > 10, "Spawns vary in position and time")

	local function sample(fraction: number)
		seek(prime, firstBirth + 2.6 * fraction)
		assert(firstWave.Visible)
		return waveShape(firstWave)
	end
	local mound, rising, barrel = sample(0.05), sample(0.30), sample(0.53)
	local barrelPosition, barrelSize = firstWave.Position, firstWave.Size
	local breaking, foam = sample(0.78), sample(0.94)
	assert(mound.top > rising.top and rising.top > barrel.top and mound.height < rising.height)
	assert(
		rising.spans == 1 and barrel.spans == 2 and barrel.right > rising.right,
		"The lip pitches forward and hooks over open sky"
	)
	assert(barrel.height > 90 and barrelSize.X.Offset >= 145, "The expanded crest clears the cloud layer")
	assert(
		breaking.spans >= 3 and breaking.right > barrel.right and breaking.height < barrel.height,
		"The breaking lip separates into forward spray"
	)
	assert(foam.height < mound.height + 12 and foam.top > breaking.top, "The foam collapses into the bank")
	assertPalette(palette(firstWave), { "FFFFFF", "CBD5E1", "94A3B8", "536277" })
	sample(0.53)
	assert(
		firstWave.Position == barrelPosition and firstWave.Size == barrelSize,
		"Seeking restores the same seeded crest"
	)

	Screen.reduceMotion = true
	seek(prime, 22)
	local stillWaves, hiddenCost, staticCount = {}, 0, 0
	for i, wave in waves do
		stillWaves[i] = { wave.Visible, wave.Position, wave.Size }
		if wave.Visible then
			staticCount += 1
			assert(waveShape(wave).height > 75)
		else
			hiddenCost += 1 + Kit.guiCount(wave)
		end
	end
	assert(staticCount == 2 and sky.activeCount() == allocated - hiddenCost)
	for i, bank in banks do
		positions[i] = bank.Position
	end
	local stillFade = stars[1].BackgroundTransparency
	seek(prime, 90)
	for i, wave in waves do
		local saved = stillWaves[i]
		assert(wave.Visible == saved[1] and wave.Position == saved[2] and wave.Size == saved[3])
	end
	for i, bank in banks do
		assert(bank.Position == positions[i])
	end
	assert(stars[1].BackgroundTransparency == stillFade and Kit.guiCount(root) + 1 == allocated)
	Screen.reduceMotion = false
	sample(0.53)
	assert(firstWave.Position == barrelPosition and firstWave.Size == barrelSize)

	local astral = "AstralSovereign"
	seek(astral, 0)
	local canvas = root:FindFirstChild(astral) :: any
	assert(
		night.Parent == nil and firstWave.Parent == nil and banks[3].Parent == nil,
		"Switching releases the cloud pool"
	)
	assert(canvas.BackgroundTransparency == 0 and canvas.BackgroundColor3 == roblox.Color3.fromHex("#05070D"))
	assert(not canvas:FindFirstChild("NebulaMist", true) and not canvas:FindFirstChild("NebulaClouds", true))
	local astralStars = named(canvas, "SkyStar")
	assert(#astralStars >= 25 and #astralStars <= 35 and #canvas:GetChildren() == #astralStars)
	local quadrants = { 0, 0, 0, 0 }
	local crosses = 0
	for _, star in astralStars do
		assert(star.Size.X.Offset >= 1 and star.Size.X.Offset <= 3)
		local vertical = star:FindFirstChildWhichIsA("Frame")
		if vertical then
			crosses += 1
			assert(star.Size.Y.Offset == 1 and vertical.Size.X.Offset == 1 and vertical.Size.Y.Offset == 3)
		else
			assert(star.Size.X == star.Size.Y)
		end
		local quadrant = 1
			+ (if star.Position.X.Scale >= 0.5 then 1 else 0)
			+ (if star.Position.Y.Scale >= 0.5 then 2 else 0)
		quadrants[quadrant] += 1
	end
	assert(crosses >= 2 and crosses <= 5 and math.min(table.unpack(quadrants)) >= 5)
	local point = astralStars[1]
	local initialFade, initialPosition = point.BackgroundTransparency, point.Position
	seek(astral, 2.3)
	assert(point.Position == initialPosition and point.BackgroundTransparency ~= initialFade)
	local astralCount = sky.activeCount()
	assert(astralCount == Kit.guiCount(root) + 1 and astralCount <= SkyTakeover.activeLimit)
	Screen.reduceMotion = true
	seek(astral, 20)
	seek(astral, 90)
	assert(point.BackgroundTransparency == initialFade and point.Position == initialPosition)
	Screen.reduceMotion = false
	sky.reset()
	assert(canvas.Parent == nil and point.Parent == nil and #root:GetChildren() == 0)
end
sky.destroy()

local stage = roblox.Instance.new("Frame") :: any
local shopSky = SkyTakeover.create(host, 2, stage)
local shopRoot = host:FindFirstChild("SkyTakeover") :: any
shopRoot.AbsolutePosition = roblox.Vector2.new(4, 8)
shopRoot.AbsoluteSize = roblox.Vector2.new(375, 667)
stage.AbsolutePosition = shopRoot.AbsolutePosition + roblox.Vector2.new(12, 122)
stage.AbsoluteSize = roblox.Vector2.new(139, 369)
Screen.reduceMotion = true
local anchor = stage.AbsolutePosition + roblox.Vector2.new(70, 150)
for _, id in { "AstralSovereign", "NoillirkPrime" } do
	shopSky.play(id, 1, anchor)
	shopSky.update(0)
	local scene = assert(shopRoot:FindFirstChild(id))
	assert(scene.Visible and scene.GroupTransparency == 0, id .. " shows its full backdrop immediately")
end
local prime = shopRoot.NoillirkPrime
local function assertInStage(frame: Frame)
	local size = roblox.Vector2.new(frame.Size.X.Offset, frame.Size.Y.Offset)
	local position = roblox.Vector2.new(frame.Position.X.Offset, frame.Position.Y.Offset)
	local min = position - size * frame.AnchorPoint
	local max = min + size
	local start = stage.AbsolutePosition - shopRoot.AbsolutePosition
	local finish = start + stage.AbsoluteSize
	assert(
		min.X >= start.X and min.Y >= start.Y and max.X <= finish.X and max.Y <= finish.Y,
		frame.Name .. " fits Shop stage"
	)
end
for _ = 1, 2 do
	local visible = 0
	for _, wave in named(prime, "CloudWave") do
		if wave.Visible then
			visible += 1
			assertInStage(wave)
		end
	end
	assert(visible == 2)
	for _, bank in { prime.BackPuffs, prime.MiddlePuffs, prime.FrontPuffs } do
		assertInStage(bank)
	end
	stage.AbsolutePosition += roblox.Vector2.new(4, 45)
	stage.AbsoluteSize -= roblox.Vector2.new(8, 64)
	shopSky.update(0)
end
shopSky.destroy()
Screen.reduceMotion = false
assert(#host:GetChildren() == 0)
print(
	"Prime parallax puffs, seeded full-lifecycle waves, Astral stars, Reduce Motion and scene pooling passed"
)
