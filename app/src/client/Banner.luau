--!strict
-- Room nameplate: full-bleed animated/illustrated theme art per mascot, clean mascot on the left
-- (no box behind it), and username styled to match the mascot with crisp contrast (no black box).
-- All nameplates share one Heartbeat animator; each removes itself when destroyed.

local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(Shared.Catalog)
local Theme = require(Shared.Theme)
local buildMascot = require(script.Parent.Mascots)
local Screen = require(script.Parent.Screen)
local Ui = require(script.Parent.Ui)

type Particle = {
	frame: Frame,
	seed: Vector2,
	dx: number,
	dy: number,
	twinkle: boolean?,
	sway: boolean?,
	baseH: number,
	pulse: boolean?,
}
type Live = { plate: Frame, particles: { Particle }, speed: number }

local live: { Live } = {}
local connection: RBXScriptConnection? = nil
local clock = 0

local function step(dt: number)
	clock += dt
	if Screen.reduceMotion then
		return
	end
	for _, entry in live do
		if not entry.plate.Visible or entry.plate.AbsoluteSize.X <= 0 then
			continue
		end
		for i, p in entry.particles do
			local travel = clock * entry.speed * (0.65 + (i % 3) * 0.22)
			local x = (
				p.seed.X
				+ travel * p.dx * 0.14
				+ (if p.sway then math.sin(clock * 2.2 + i) * 0.02 else 0)
			) % 1
			local y = (p.seed.Y + travel * p.dy * 0.32) % 1
			p.frame.Position = UDim2.fromScale(x, y)
			if p.twinkle then
				p.frame.BackgroundTransparency = 0.12 + 0.58 * (0.5 + 0.5 * math.sin(clock * 6 + i * 1.7))
			end
			if p.pulse then
				local h = math.max(4, math.round(p.baseH * (0.7 + 0.5 * math.sin(clock * 7 + i * 1.3))))
				p.frame.Size = UDim2.fromOffset(p.frame.Size.X.Offset, h)
			end
		end
	end
end

local function track(entry: Live)
	table.insert(live, entry)
	if not connection then
		connection = RunService.Heartbeat:Connect(step)
	end
	entry.plate.Destroying:Once(function()
		local index = table.find(live, entry)
		if index then
			table.remove(live, index)
		end
		if #live == 0 and connection then
			connection:Disconnect()
			connection = nil
		end
	end)
end

local function makeBox(
	parent: Instance,
	pos: UDim2,
	size: UDim2,
	color: Color3,
	alpha: number?,
	corner: number?,
	z: number?
): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	f.BackgroundTransparency = alpha or 0
	f.ZIndex = z or 1
	f.Parent = parent
	if corner then
		Ui.make("UICorner", { CornerRadius = UDim.new(corner, 0), Parent = f })
	end
	return f
end

local BACKDROPS: { [string]: { left: string, mid: string, right: string, text: string } } = {
	Phoenix = { left = "#3B0909", mid = "#B83214", right = "#F58A1F", text = "#FFE89E" },
	VoidCore = { left = "#060510", mid = "#170D36", right = "#2A154A", text = "#FFD280" },
	RedBalloon = { left = "#24060E", mid = "#630F21", right = "#8F1830", text = "#FFD4DC" },
	BoneDragon = { left = "#07111F", mid = "#0E253D", right = "#153A57", text = "#A8F5FF" },
	MoonFisher = { left = "#0B0D24", mid = "#1E1B4B", right = "#312C73", text = "#FFF0A8" },
	Albatross = { left = "#18335C", mid = "#2D5F8F", right = "#4E8EC2", text = "#E8F6FF" },
	HotAirBalloon = { left = "#2D182E", mid = "#8A3229", right = "#D97538", text = "#FFE3A8" },
	Macaw = { left = "#102F42", mid = "#1E5B4F", right = "#9E2E2B", text = "#FFF3C4" },
	Dragonfly = { left = "#0A2830", mid = "#15575B", right = "#23807E", text = "#C8FFF8" },
	CloudShiba = { left = "#263B59", mid = "#466B96", right = "#759DC4", text = "#FFF6E5" },
	Bumblebee = { left = "#2B200B", mid = "#6B4F10", right = "#A67C16", text = "#FFF2A6" },
}

local MOTIF_COLORS: { [string]: { colors: { string }, dx: number, dy: number, w: number, h: number, twinkle: boolean? } } =
	{
		leaves = { colors = { "#6AD483", "#3FA34D" }, dx = 1, dy = 0.35, w = 6, h = 4 },
		drops = { colors = { "#A6E3F2", "#FFFFFF" }, dx = 0, dy = 1, w = 3, h = 6 },
		spirals = { colors = { "#F2CF8A", "#C9822E" }, dx = 1, dy = 0, w = 5, h = 5 },
		spots = { colors = { "#1E1A1D", "#F7E9E4" }, dx = 0.6, dy = 0, w = 5, h = 5 },
		bubbles = { colors = { "#FFFFFF", "#C8F4FF" }, dx = 0.1, dy = -1, w = 6, h = 6 },
		petals = { colors = { "#FFD6E8", "#F7B85B" }, dx = 1, dy = 0.3, w = 6, h = 4 },
		honey = { colors = { "#F2C230", "#FFE36E" }, dx = 0.5, dy = -0.3, w = 6, h = 6 },
		stars = { colors = { "#FFF6C2", "#9FB7FF" }, dx = 0.15, dy = 0, w = 3, h = 3, twinkle = true },
		wind = { colors = { "#FFFFFF", "#9FD8FF" }, dx = 1.8, dy = 0, w = 22, h = 2 },
		ripples = { colors = { "#C8F4FF", "#5CE1E6" }, dx = 1.2, dy = 0, w = 14, h = 2 },
		feathers = { colors = { "#2F64C8", "#F2C230", "#D8352A" }, dx = 1, dy = 0.4, w = 8, h = 3 },
		flames = {
			colors = { "#FFD15A", "#FF8A3C", "#FF4D8D" },
			dx = 0,
			dy = -1.2,
			w = 5,
			h = 8,
			twinkle = true,
		},
		clouds = { colors = { "#FFFFFF", "#F2E2C4" }, dx = 0.7, dy = 0, w = 16, h = 6 },
		wisps = { colors = { "#4DE8FF", "#9CF6FF" }, dx = 0.1, dy = -1.0, w = 4, h = 9, twinkle = true },
		blackhole = {
			colors = { "#FFE799", "#FFB347", "#9E7BFF" },
			dx = 0.25,
			dy = 0,
			w = 3,
			h = 3,
			twinkle = true,
		},
		notes = { colors = { "#F2B134", "#FFE6A8" }, dx = 1, dy = -0.6, w = 5, h = 7 },
	}

local Banner = {}

function Banner.create(parent: Instance, mascotId: string, name: string, props: { [string]: any }?): Frame
	local def = Catalog.mascot(mascotId)
	local rank = Catalog.rank(def.rarity)
	local values: { [string]: any } = { Name = "Banner", Size = UDim2.new(1, 0, 0, 44) }
	for key, value in (props or {}) :: { [string]: any } do
		values[key] = value
	end
	local edge = def.color:Lerp(Color3.new(1, 1, 1), if rank >= 5 then 0.35 else 0.15)
	local plate = Screen.panel(parent, values, edge)
	plate.ClipsDescendants = true
	plate.BackgroundColor3 = Color3.new(1, 1, 1)

	local trail = def.trail or { def.color, def.color }
	local backdrop = BACKDROPS[def.id]
	local leftCol = if backdrop
		then Color3.fromHex(backdrop.left)
		else def.color:Lerp(Color3.new(0, 0, 0), 0.58)
	local midCol = if backdrop
		then Color3.fromHex(backdrop.mid)
		else def.color:Lerp(Color3.new(0, 0, 0), 0.34)
	local rightCol = if backdrop
		then Color3.fromHex(backdrop.right)
		else (trail[2] or def.color):Lerp(Color3.new(0, 0, 0), 0.22)

	Ui.make("UIGradient", {
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, leftCol),
			ColorSequenceKeypoint.new(0.52, midCol),
			ColorSequenceKeypoint.new(1, rightCol),
		}),
		Parent = plate,
	})
	local stroke = plate:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Thickness = if rank >= 5 then 3 else 2
	end

	-- Full-banner custom illustrated & animated background art (no opaque boxes behind icon or name).
	local art = Screen.frame(plate, { Name = "Art", Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	local particles: { Particle } = {}
	local rng = Random.new(#def.id * 131 + rank)

	if def.id == "Phoenix" then
		-- Blazing fire waves across the bottom & right + rising glowing embers.
		local flamePalette = {
			Color3.fromHex("#FF4D8D"),
			Color3.fromHex("#F06A2A"),
			Color3.fromHex("#FFD15A"),
			Color3.fromHex("#FFF6C2"),
		}
		for i = 1, 22 do
			local x = (i - 1) / 21
			local baseH = 12 + (i % 4) * 5
			local flame = makeBox(
				art,
				UDim2.new(x, -4, 1, -baseH),
				UDim2.fromOffset(14, baseH + 6),
				flamePalette[i % #flamePalette + 1],
				0.22,
				0.25,
				1
			)
			flame.AnchorPoint = Vector2.new(0, 0.5)
			table.insert(particles, {
				frame = flame,
				seed = Vector2.new(x, 0.88),
				dx = 0,
				dy = 0,
				baseH = baseH,
				pulse = true,
			})
		end
		for i = 1, 16 do
			local sz = 3 + (i % 3) * 2
			local ember = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(sz, sz),
				flamePalette[i % #flamePalette + 1],
				0.15,
				nil,
				1
			)
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			ember.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(
				particles,
				{ frame = ember, seed = seed, dx = 0.2, dy = -1.4, twinkle = true, sway = true, baseH = sz }
			)
		end
	elseif def.id == "VoidCore" then
		-- Illustrated glowing orange-gold accretion disk & dark event horizon + twinkling starfield.
		local glow = makeBox(
			art,
			UDim2.fromScale(0.68, 0.5),
			UDim2.fromOffset(78, 34),
			Color3.fromHex("#FF6B2B"),
			0.52,
			0.5,
			1
		)
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Rotation = -14
		local disk = makeBox(
			art,
			UDim2.fromScale(0.68, 0.5),
			UDim2.fromOffset(64, 20),
			Color3.fromHex("#FFB347"),
			0.2,
			0.5,
			1
		)
		disk.AnchorPoint = Vector2.new(0.5, 0.5)
		disk.Rotation = -14
		Ui.stroke(Color3.fromHex("#FFE799"), 2).Parent = disk
		local horizon = makeBox(
			art,
			UDim2.fromScale(0.68, 0.5),
			UDim2.fromOffset(32, 32),
			Color3.fromHex("#05040C"),
			0.05,
			0.5,
			2
		)
		horizon.AnchorPoint = Vector2.new(0.5, 0.5)
		Ui.stroke(Color3.fromHex("#FFD15A"), 2).Parent = horizon
		for i = 1, 20 do
			local sz = if i % 5 == 0 then 4 else 2
			local star = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(sz, sz),
				Color3.fromHex(if i % 3 == 0 then "#FFE799" else "#B8A6FF"),
				0.2,
				nil,
				1
			)
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			star.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(
				particles,
				{ frame = star, seed = seed, dx = 0.25, dy = 0, twinkle = true, baseH = sz }
			)
		end
	elseif def.id == "RedBalloon" then
		-- Floating glossy red balloons with highlights & strings across the banner.
		for i = 1, 11 do
			local w, h = 10 + (i % 3) * 3, 12 + (i % 3) * 4
			local wrap = Screen.frame(art, { Size = UDim2.fromOffset(w, h + 8), ZIndex = 1 })
			local bulb = makeBox(
				wrap,
				UDim2.fromOffset(0, 0),
				UDim2.fromOffset(w, h),
				if i % 2 == 0 then Color3.fromHex("#C8102E") else Color3.fromHex("#E81E40"),
				0.08,
				0.5,
				1
			)
			Ui.stroke(Color3.fromHex("#7E0A1C"), 1).Parent = bulb
			makeBox(
				bulb,
				UDim2.fromOffset(2, 2),
				UDim2.fromOffset(3, 3),
				Color3.fromHex("#FF9AA8"),
				0.1,
				0.5,
				1
			)
			makeBox(
				wrap,
				UDim2.fromOffset(math.floor(w / 2), h),
				UDim2.fromOffset(1, 7),
				Color3.fromHex("#1F1216"),
				0.3,
				nil,
				1
			)
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			wrap.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(
				particles,
				{ frame = wrap, seed = seed, dx = 0.06, dy = -1.1, sway = true, baseH = h }
			)
		end
	elseif def.id == "BoneDragon" then
		-- Illustrated skeletal rib stripes + rising spectral blue flames across the banner.
		for r = 1, 5 do
			makeBox(
				art,
				UDim2.fromScale(0.56 + r * 0.07, 0.2),
				UDim2.fromOffset(4, 26),
				Color3.fromHex("#EDE6D3"),
				0.72,
				0.3,
				1
			).Rotation =
				16
		end
		local blueFlames = { Color3.fromHex("#4DE8FF"), Color3.fromHex("#9CF6FF"), Color3.fromHex("#2B7CFF") }
		for i = 1, 18 do
			local w, h = 4 + (i % 3) * 2, 7 + (i % 4) * 3
			local flame = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(w, h),
				blueFlames[i % #blueFlames + 1],
				0.18,
				0.3,
				1
			)
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			flame.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(
				particles,
				{ frame = flame, seed = seed, dx = 0.08, dy = -1.2, twinkle = true, sway = true, baseH = h }
			)
		end
	elseif def.id == "MoonFisher" then
		-- Crescent moon silhouette + twinkling starfield.
		local moon = makeBox(
			art,
			UDim2.fromScale(0.76, 0.5),
			UDim2.fromOffset(26, 26),
			Color3.fromHex("#F4E7A1"),
			0.18,
			0.5,
			1
		)
		moon.AnchorPoint = Vector2.new(0.5, 0.5)
		local cutout = makeBox(moon, UDim2.fromOffset(8, -2), UDim2.fromOffset(22, 22), rightCol, 0, 0.5, 1)
		cutout.ZIndex = 1
		for i = 1, 18 do
			local sz = if i % 4 == 0 then 4 else 2
			local star = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(sz, sz),
				Color3.fromHex(if i % 2 == 0 then "#F4E7A1" else "#9FB7FF"),
				0.2,
				nil,
				1
			)
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			star.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(
				particles,
				{ frame = star, seed = seed, dx = 0.15, dy = 0, twinkle = true, baseH = sz }
			)
		end
	else
		local motif = MOTIF_COLORS[def.motif or ""] or MOTIF_COLORS.leaves
		local isRound = def.motif == "bubbles" or def.motif == "spots" or def.motif == "clouds"
		for i = 1, 10 + rank * 2 do
			local bit = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(motif.w, motif.h),
				Color3.fromHex(motif.colors[i % #motif.colors + 1]),
				0.24,
				if isRound then 0.5 else nil,
				1
			)
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			bit.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(particles, {
				frame = bit,
				seed = seed,
				dx = motif.dx,
				dy = motif.dy,
				twinkle = motif.twinkle,
				baseH = motif.h,
			})
		end
	end

	track({ plate = plate, particles = particles, speed = 0.6 + rank * 0.12 })

	-- Clean mascot on the left with NO background box.
	local badge = Screen.frame(plate, {
		Name = "Badge",
		Position = UDim2.fromOffset(4, 0),
		Size = UDim2.new(0, 44, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 3,
	})
	local holder =
		Screen.frame(badge, { Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromOffset(1, 1) })
	local _, animate = buildMascot(holder, def.id)
	animate(0, "idle")
	Ui.make("UIScale", { Scale = 0.44, Parent = holder })

	-- Clean username directly on the themed art (NO black box behind the name).
	local nameplate = Screen.frame(plate, {
		Name = "Name",
		Position = UDim2.fromOffset(50, 0),
		Size = UDim2.new(1, -114, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 4,
	})
	local nameColor = if backdrop
		then Color3.fromHex(backdrop.text)
		else def.color:Lerp(Color3.new(1, 1, 1), 0.65)
	local label = Screen.label(nameplate, name, {
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = nameColor,
		Font = Theme.Title,
		MaxTextSize = 16,
		ZIndex = 4,
	})
	label.TextStrokeTransparency = 0.08
	label.TextStrokeColor3 = Color3.fromHex("#070A12")

	local rarity = Screen.label(plate, Catalog.mark(def.rarity), {
		Name = "Rarity",
		Position = UDim2.new(1, -66, 0, 0),
		Size = UDim2.new(0, 60, 1, 0),
		Font = Theme.Mono,
		TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Right,
		MaxTextSize = 12,
		ZIndex = 4,
	})
	rarity.TextStrokeTransparency = 0.15
	rarity.TextStrokeColor3 = Color3.fromHex("#070A12")
	return plate
end

return Banner
