--!strict
local Pixel = require(script.Parent.Pixel)
local Kit = require(script.Parent.Parent.Spectacles.Kit)
local Screen = require(script.Parent.Parent.Screen)

local CENTER = Vector2.new(0.5, 0.5)
local GRIP = Vector2.new(23, -4)
local ROD_TIP = Vector2.new(32, -34)
local THREAD = Color3.fromHex("#FFF6CC")
local THREAD_GLOW = Color3.fromHex("#96B5FF")
local MOON = {
	"...............lllss...............",
	"...........lllllssss...............",
	".........llllllsss.................",
	".......lllllllsss..................",
	"......lllllllsss...................",
	".....lllllllsss....................",
	"....llllllbbss.....................",
	"...llllllbbsss.....................",
	"...lllllbbbss......................",
	"..lllllbbbsss......................",
	"..llllbbbbss.......................",
	".lllllbbbbss.......................",
	".llllbbbbbss.......................",
	".llllbbbbgss.......................",
	"lllllbbbggss.......................",
	"llllbbbbbbss.......................",
	"llllbbbbbbss.......................",
	"llllbbbbbbss.......................",
	"lllllbbbbbbss......................",
	".llllbbbbbbss......................",
	".llllbbbbbbsss.....................",
	".lllllbbbbbbbb.....................",
	"..llllbbbbbbbbb....................",
	"..cclllbbbbbbbbb...................",
	"...clllllllllllll..................",
	"...ccllllllllllllll................",
	"....cclllllllllllllbs..............",
	".....ccbbbbbbbbbggbbssss...........",
	"......ccbbbbbbbbbgbbbsssssscc......",
	".......cccbbbbbbbbbbbbbbbccc.......",
	".........cccbbbbbbbbbbbccc.........",
	"...........ccccccccccccc...........",
	"...............ccccc...............",
}
local CLOUD = {
	"......ww........",
	"....wwwwpp..ww..",
	"..wwwwwwppwwwpp.",
	".wwwppppppwppppp",
	".ppppppppppppppp",
	"...vvvppppvvvv..",
	"......vvvv......",
}
local OUTLINE = Color3.fromHex("#0B0B12")
local PALETTE = {
	outline = OUTLINE,
	palette = {
		c = Color3.fromHex("#8B82AF"),
		g = Color3.fromHex("#EFB936"),
		w = Color3.fromHex("#FAF5FF"),
		p = Color3.fromHex("#D8CAF6"),
		v = Color3.fromHex("#A49BD6"),
		-- Coat, ear, muzzle and highlight colors from the Capybara mascot.
		f = Color3.fromHex("#B88560"),
		d = Color3.fromHex("#77543F"),
		h = Color3.fromHex("#DBA77A"),
		k = Color3.fromHex("#362B35"),
	},
}
local SEGMENTS = 5

local function rotated(vector: Vector2, degrees: number): Vector2
	local angle = math.rad(degrees)
	local sine, cosine = math.sin(angle), math.cos(angle)
	return Vector2.new(vector.X * cosine - vector.Y * sine, vector.X * sine + vector.Y * cosine)
end

return function(parent: Instance): (Frame, Pixel.Animate)
	local onStage = parent.Name == "StageBody"
	local model, part = Pixel.rig(
		parent,
		"#FFD84D",
		"#E0A82E",
		"#FFF3B0",
		"#B2D7FF",
		if onStage then nil else 0.83,
		PALETTE,
		"scanlines"
	)

	local stars: { Frame } = {}
	for i, point in
		{
			Vector2.new(-66, -45),
			Vector2.new(-43, -63),
			Vector2.new(-12, -50),
			Vector2.new(8, -62),
			Vector2.new(35, -53),
			Vector2.new(62, -26),
			Vector2.new(-61, -18),
			Vector2.new(15, 34),
		}
	do
		local star = Screen.frame(model, {
			Name = "MoonStar",
			AnchorPoint = CENTER,
			Position = UDim2.fromOffset(point.X, point.Y),
			Size = UDim2.fromOffset(if i % 2 == 0 then 3 else 2, if i % 2 == 0 then 3 else 2),
			BackgroundColor3 = if i % 2 == 0 then THREAD else THREAD_GLOW,
			Rotation = 45,
		})
		stars[i] = star
	end
	local leftCloud = part(-72, 3, CLOUD, 0.30)
	local rightCloud = part(25, 7, CLOUD, 0.26)
	local moon = part(-53, -69, MOON)
	moon.Name = "GoldenCrescent"
	local frontCloud = part(-62, 18, CLOUD, 0.17)
	for _, cloud in { leftCloud, rightCloud, frontCloud } do
		cloud.Name = "MoonCloud"
	end

	local fisher = Screen.frame(model, { Name = "CapybaraFisher", Size = UDim2.fromOffset(1, 1), ZIndex = 2 })
	local ear = part(8, -24, { ".dd", "dfh", ".ff" })
	ear.Parent = fisher
	local farEar = part(17, -27, { ".dd", "dfh", ".ff" })
	farEar.Parent = fisher
	local haunch = part(-9, 8, { ".hff", "hffd", ".ddd" })
	haunch.Parent = fisher
	local coat = part(-11, -20, {
		"......hhhh...",
		".....hfffff..",
		"....hfffffff.",
		"..hhhffffffff",
		".hfffffffhhhd",
		"hffffffffhdd.",
		"hffffffffffd.",
		"fffffffffffd.",
		".dfffffffdd..",
		"..ddddddd....",
	})
	coat.Parent = fisher
	local muzzle = part(20, -10, { ".hh", "hfk", ".dd" })
	muzzle.Parent = fisher
	local openEye = part(15, -14, { "k" }, 0)
	openEye.Name = "OpenEye"
	openEye.Parent = fisher
	local squint = Screen.frame(fisher, {
		Name = "Squint",
		Position = UDim2.fromOffset(14, -12),
		Size = UDim2.fromOffset(5, 1),
		BackgroundColor3 = OUTLINE,
		BackgroundTransparency = 0,
		Visible = false,
	})

	local rod = Screen.frame(fisher, { Name = "FishingRod", Size = UDim2.fromOffset(0, 0) })
	local rim =
		Screen.frame(rod, { AnchorPoint = CENTER, BackgroundColor3 = OUTLINE, BackgroundTransparency = 0 })
	local wood = Screen.frame(rod, { AnchorPoint = CENTER, BackgroundTransparency = 0 })
	Kit.aim(rim, 0, 0, ROD_TIP.X, ROD_TIP.Y, 5)
	Kit.aim(wood, 0, 0, ROD_TIP.X, ROD_TIP.Y, 3)
	Kit.gradient(wood, Color3.fromHex("#895633"), Color3.fromHex("#E1B278"), 0)
	local paw = part(17, -3, { ".hh", "ffd", ".dd" })
	paw.Name = "RodPaw"
	paw.Parent = fisher
	local farPaw = part(13, 9, { "hf", "fd", ".d" })
	farPaw.Name = "RestingPaw"
	farPaw.Parent = fisher

	local line: { Frame } = {}
	local glow: { Frame } = {}
	for i = 1, SEGMENTS do
		glow[i] = Screen.frame(model, { AnchorPoint = CENTER, BackgroundColor3 = THREAD_GLOW, ZIndex = 2 })
	end
	for i = 1, SEGMENTS do
		line[i] = Screen.frame(
			model,
			{ Name = "StarlightLine", AnchorPoint = CENTER, BackgroundColor3 = THREAD, ZIndex = 2 }
		)
	end
	local tipAnchor = Screen.frame(model, { Name = "RodTip", Size = UDim2.fromOffset(0, 0) })
	local lure = Screen.frame(model, { Name = "Lure", Size = UDim2.fromOffset(1, 1), ZIndex = 2 })
	for i, width in { 3, 7, 9, 7, 3 } do
		Screen.frame(lure, {
			AnchorPoint = CENTER,
			Position = UDim2.fromOffset(0, (i - 3) * 2),
			Size = UDim2.fromOffset(width, 2),
			BackgroundColor3 = if i == 2
				then THREAD
				elseif i < 5 then Color3.fromHex("#FFD84D")
				else THREAD_GLOW,
			BackgroundTransparency = if i == 1 or i == 5 then 0.26 else 0,
		})
	end

	local random = Random.new(24157)
	local nextTug = random:NextNumber(3, 7)
	local tugAt = -1
	return model,
		Pixel.motion(function(_phase, _energy, flinch, lift, _brake, _flight, clock)
			while clock >= nextTug do
				tugAt = nextTug
				nextTug += random:NextNumber(3, 7)
			end
			local since = clock - tugAt
			local tug = if clock > 0 and since < 0.68
				then math.sin(math.pi * (since / 0.68) ^ 0.56) ^ 2
				else 0
			local bounce = -math.round(tug * 4)
			fisher.Position = UDim2.fromOffset(0, bounce)
			squint.Visible = tug > 0.32
			openEye.Visible = not squint.Visible

			local angle = 2 + math.sin(clock * 2.1) * 4 - 27 * tug
			rod.Position = UDim2.fromOffset(GRIP.X, GRIP.Y)
			rod.Rotation = angle
			model.Position = UDim2.fromOffset(0, math.sin(clock * 1.8) * 2 - 2 * lift + flinch * 3)
			model.Rotation = -2 * lift + flinch * 5
			leftCloud.Position = UDim2.fromOffset(-72 + math.round(math.sin(clock * 0.62) * 6), 3)
			rightCloud.Position = UDim2.fromOffset(25 - math.round(math.sin(clock * 0.71) * 6), 7)
			frontCloud.Position = UDim2.fromOffset(-62 + math.round(math.sin(clock * 0.87) * 5), 18)
			for i, star in stars do
				star.BackgroundTransparency = 0.27 + 0.24 * math.sin(clock * (1.8 + i * 0.18) + i)
			end

			local tip = GRIP + Vector2.new(0, bounce) + rotated(ROD_TIP, angle)
			local hook = Vector2.new(53 + math.sin(clock * 2.3) * (6 - 3 * tug) - 10 * tug, 34 - 19 * tug)
			tipAnchor.Position = UDim2.fromOffset(tip.X, tip.Y)
			lure.Position = UDim2.fromOffset(math.round(hook.X), math.round(hook.Y))

			local bow = (7 + 3 * math.sin(clock * 2.3)) * (1 - tug)
			local previous = tip
			for i, segment in line do
				local u = i / SEGMENTS
				local point = tip:Lerp(hook, u) + Vector2.new(bow * math.sin(u * math.pi), 0)
				Kit.aim(segment, previous.X, previous.Y, point.X, point.Y, if i % 2 == 0 then 1 else 2)
				local aura = glow[i]
				aura.Position, aura.Rotation = segment.Position, segment.Rotation
				aura.Size = UDim2.fromOffset(segment.Size.X.Offset, 4)
				aura.BackgroundTransparency = 0.80 - tug * 0.31
				previous = point
			end
		end, { model = model, crouch = 2, rise = 4, pitch = -3, stopPitch = 7 })
end
