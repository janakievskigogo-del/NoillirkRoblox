--!strict
-- Dramatic per-mascot climb spectacles shared by Shop CLIMB previews and live round ascents.
-- Created once per equipped mascot change; updated smoothly by climbAlpha (0 = idle, 1 = full climb).

local Shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(Shared.Catalog)
local Art = require(script.Parent.World.Art)
local Screen = require(script.Parent.Screen)
local Ui = require(script.Parent.Ui)

local MascotSpectacle = {}

export type Controller = {
	-- True when the spectacle carries the mascot itself, so the generic balloon cluster hides on climb.
	ownsSky: boolean,
	update: (dt: number, t: number, climbAlpha: number) -> (),
	destroy: () -> (),
}

type WingSpec = {
	count: number,
	length: number,
	thick: number,
	spread: number,
	tilt: number,
	colors: { Color3 },
	tip: Color3,
	alpha: number?,
	tipAlpha: number?,
}
type Wing = { pivot: Frame, feathers: { Frame }, angles: { number }, side: number }

-- A fan of tapered, rounded, gradient feathers hinged at the shoulder: no flat rectangles.
local function featherWing(parent: Instance, x: number, y: number, side: number, spec: WingSpec): Wing
	local pivot = Screen.frame(parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(1, 1) })
	local feathers, angles = {}, {}
	for k = 1, spec.count do
		local u = (k - 1) / math.max(1, spec.count - 1)
		local feather = Screen.frame(pivot, {
			AnchorPoint = Vector2.new(if side > 0 then 0 else 1, 0.5),
			Size = UDim2.fromOffset(spec.length * (1 - 0.45 * u ^ 1.4), spec.thick * (1 - 0.3 * u)),
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.new(1, 1, 1),
		})
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = feather })
		Ui.make("UIGradient", {
			Rotation = if side > 0 then 0 else 180,
			Color = ColorSequence.new(spec.colors[(k - 1) % #spec.colors + 1], spec.tip),
			Transparency = NumberSequence.new(spec.alpha or 0, spec.tipAlpha or 0.35),
			Parent = feather,
		})
		feathers[k], angles[k] = feather, spec.tilt + (u - 0.5) * spec.spread
	end
	return { pivot = pivot, feathers = feathers, angles = angles, side = side }
end

-- flap > 0 is a downstroke; ripple makes each feather trail the one before it.
local function flapWing(wing: Wing, t: number, flap: number, ripple: number, alpha: number)
	wing.pivot.Rotation = wing.side * flap
	for k, feather in wing.feathers do
		feather.Rotation = wing.side * (wing.angles[k] + math.sin(t * 3 - k * 0.45) * ripple)
		feather.BackgroundTransparency = 1 - alpha
	end
end

local function soft(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	alpha: number?
): Frame
	local f = Screen.frame(parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundTransparency = alpha or 0,
		BackgroundColor3 = color,
	})
	Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = f })
	return f
end

-- A thin line between two points (constellation links, fishing line).
local function link(parent: Instance, a: Vector2, b: Vector2, color: Color3, alpha: number): Frame
	local delta = b - a
	local line = Screen.frame(parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2),
		Size = UDim2.fromOffset(delta.Magnitude, 1),
		Rotation = math.deg(math.atan2(delta.Y, delta.X)),
		BackgroundTransparency = alpha,
		BackgroundColor3 = color,
	})
	return line
end

-- Concentric rings around the mascot are retired (they read as clutter and cost fill-rate); climb
-- motion now comes from AirRush's downward wind streaks. Spectacles still drive these handles, but
-- they are never parented, so nothing renders.
-- shortcut: ring update code in each spectacle is dead but harmless; delete it per mascot when touched.
local function makeRing(
	_parent: Instance,
	_color: Color3,
	_thickness: number,
	_z: number
): { frame: Frame, stroke: UIStroke }
	return { frame = Instance.new("Frame"), stroke = Instance.new("UIStroke") }
end

function MascotSpectacle.create(root: Instance, mascotId: string): Controller
	local def = Catalog.mascot(mascotId)
	local rank = Catalog.rank(def.rarity)
	local trail: { Color3 } = def.trail or { def.color, Color3.new(1, 1, 1) }

	local backLayer = Screen.frame(
		root,
		{ Name = "SpectacleBack", Size = UDim2.fromOffset(1, 1), ZIndex = 1, Visible = false }
	)
	local frontLayer = Screen.frame(
		root,
		{ Name = "SpectacleFront", Size = UDim2.fromOffset(1, 1), ZIndex = 5, Visible = false }
	)
	local backScale = Instance.new("UIScale")
	backScale.Parent = backLayer

	local updaters: { (number, number) -> () } = {}

	-- Helper for rising/drifting pooled particle sprites.
	local function addParticles(
		count: number,
		build: (
			number
		) -> { frame: Frame, seed: number, speed: number, spanX: number, spanY: number },
		stepParticle: (any, number, number, number) -> ()
	)
		local list = {}
		for i = 1, count do
			list[i] = build(i)
		end
		table.insert(updaters, function(t, alpha)
			for i, p in list do
				stepParticle(p, i, t, alpha)
			end
		end)
	end

	if mascotId == "Phoenix" then
		-- Massive multi-layered organic fire wings: tapered gradient flame-feathers in three sweeps.
		local fire = {
			{
				count = 11,
				length = 205,
				thick = 24,
				spread = 90,
				tilt = 5,
				colors = { Color3.fromHex("#B8321E"), Color3.fromHex("#D8352A"), Color3.fromHex("#F06A2A") },
				tip = Color3.fromHex("#FFD15A"),
				alpha = 0.05,
				tipAlpha = 0.55,
			},
			{
				count = 9,
				length = 145,
				thick = 20,
				spread = 75,
				tilt = 8,
				colors = { Color3.fromHex("#FF8A3C"), Color3.fromHex("#F06A2A") },
				tip = Color3.fromHex("#FFF1A8"),
				alpha = 0.05,
				tipAlpha = 0.4,
			},
			{
				count = 7,
				length = 85,
				thick = 15,
				spread = 60,
				tilt = 10,
				colors = { Color3.fromHex("#FFD15A") },
				tip = Color3.fromHex("#FFFFFF"),
				alpha = 0.1,
				tipAlpha = 0.35,
			},
		}
		local wings: { Wing } = {}
		for layer, spec in fire do
			for _, side in { -1, 1 } do
				table.insert(wings, featherWing(backLayer, side * 6, -4 + layer * 2, side, spec :: any))
			end
		end
		local flameCore = soft(backLayer, 0, 0, 52, 52, Color3.fromHex("#FFD15A"), 0.55)
		Ui.make("UIGradient", {
			Color = ColorSequence.new(Color3.fromHex("#FFFFFF"), Color3.fromHex("#FF8A3C")),
			Transparency = NumberSequence.new(0, 0.6),
			Rotation = 90,
			Parent = flameCore,
		})

		table.insert(updaters, function(t, alpha)
			for i, wing in wings do
				local layer = math.ceil(i / 2)
				flapWing(
					wing,
					t * 1.4 + layer * 0.5,
					math.sin(t * 2.5 - layer * 0.35) * 18 - 6,
					6 + layer,
					alpha
				)
			end
			local pulse = 1 + 0.08 * math.sin(t * 6)
			backScale.Scale = (0.45 + 0.65 * alpha) * pulse
			flameCore.BackgroundTransparency = 1 - alpha * (0.45 + 0.18 * math.sin(t * 9))
		end)
		addParticles(8, function(i)
			local f = Art.box(backLayer, 0, 0, 26, 70, Color3.fromHex("#FFE7A8"))
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = f })
			return { frame = f, seed = i / 8, speed = 0.35, spanX = 240, spanY = 120 }
		end, function(p, i, t, alpha)
			-- Heat shimmer: tall soft golden columns that wobble and rise behind the wings.
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position = UDim2.fromOffset(
				((i - 1) / 7 - 0.5) * p.spanX - 13 + math.sin(t * 3 + i) * 6,
				10 - life * p.spanY
			)
			p.frame.Size = UDim2.fromOffset(20 + math.sin(t * 5 + i) * 6, 70)
			p.frame.BackgroundTransparency = 1 - alpha * math.sin(life * math.pi) * 0.22
		end)

		local emberColors = {
			Color3.fromHex("#FFF6C2"),
			Color3.fromHex("#FFD15A"),
			Color3.fromHex("#FF8A3C"),
			Color3.fromHex("#FF4D8D"),
		}
		addParticles(20, function(i)
			local size = 3 + (i % 4) * 2
			local f = Art.box(frontLayer, 0, 0, size, size, emberColors[i % #emberColors + 1])
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = f })
			return { frame = f, seed = i * 0.37, speed = 0.7 + (i % 5) * 0.18, spanX = 160, spanY = 120 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			local x = math.sin(i * 2.1 + t * 2.4) * (24 + life * p.spanX)
			local y = 26 - life * p.spanY
			p.frame.Position = UDim2.fromOffset(x, y)
			p.frame.Rotation = t * 140 + i * 33
			p.frame.BackgroundTransparency = 1 - alpha * (1 - life) * 0.92
		end)
	elseif mascotId == "VoidCore" then
		-- Large glowing orange-gold accretion disk + dark event horizon + gravitational light rings.
		local outerGlow = Screen.frame(backLayer, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(220, 96),
			BackgroundColor3 = Color3.fromHex("#FF6B2B"),
			BackgroundTransparency = 0.65,
		})
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = outerGlow })

		local disk = Screen.frame(backLayer, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(186, 62),
			BackgroundColor3 = Color3.fromHex("#FFB347"),
			BackgroundTransparency = 0.25,
		})
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = disk })
		Ui.stroke(Color3.fromHex("#FFE799"), 4).Parent = disk

		local innerRing = Screen.frame(backLayer, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(122, 122),
			BackgroundColor3 = Color3.fromHex("#06050F"),
			BackgroundTransparency = 0.08,
			ZIndex = 2,
		})
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = innerRing })

		local lensedArcs = {
			makeRing(backLayer, Color3.fromHex("#FFE799"), 3, 1),
			makeRing(backLayer, Color3.fromHex("#7D4DFF"), 2, 1),
		}
		-- Concentric gravitational warp rings that contract toward the horizon.
		local warps = {}
		for i = 1, 4 do
			warps[i] =
				makeRing(backLayer, Color3.fromHex(if i % 2 == 0 then "#B79BFF" else "#FFD9A0"), 1.5, 1)
		end
		-- Relativistic beams: long horizontal light bands blazing out through the disk plane.
		local beams = {}
		for i = 1, 3 do
			local beam = Screen.frame(backLayer, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(520 - i * 90, 6 - i),
				BackgroundColor3 = Color3.fromHex(if i == 1 then "#FFF3C4" else "#FFB347"),
				BackgroundTransparency = 1,
				ZIndex = 2,
			})
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = beam })
			Ui.make("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Parent = beam,
			})
			beams[i] = beam
		end

		table.insert(updaters, function(t, alpha)
			for i, beam in beams do
				beam.Position = UDim2.fromOffset(0, (i - 2) * 5)
				beam.Rotation = -16 + math.sin(t * 1.4) * 5
				beam.BackgroundTransparency = 1 - alpha * (0.55 + 0.35 * math.sin(t * 5 + i))
			end
			for i, w in warps do
				local age = 1 - ((t * 0.45 + i / 4) % 1)
				local sz = 120 + age * 260
				w.frame.Visible = true
				w.frame.Size = UDim2.fromOffset(sz, sz * 0.7)
				w.frame.Rotation = -16
				w.stroke.Transparency = 1 - alpha * math.sin(age * math.pi) * 0.6
			end
		end)
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.4 + 0.72 * alpha
			disk.Rotation = -16 + math.sin(t * 1.4) * 5
			outerGlow.Rotation = disk.Rotation
			outerGlow.BackgroundTransparency = 1 - alpha * (0.42 + 0.14 * math.sin(t * 4))
			disk.BackgroundTransparency = 1 - alpha * 0.78
			innerRing.BackgroundTransparency = 1 - alpha * 0.92
			for i, ring in lensedArcs do
				local age = (t * 0.65 + (i - 1) * 0.5) % 1
				local size = 105 + age * 145
				ring.frame.Visible = true
				ring.frame.Size = UDim2.fromOffset(size, size * (if i == 1 then 0.92 else 0.62))
				ring.frame.Rotation = (if i == 1 then 12 else -18) + t * 25
				ring.stroke.Transparency = 1 - alpha * (1 - age) * 0.85
			end
		end)

		local voidColors = { Color3.fromHex("#FFE799"), Color3.fromHex("#FFB347"), Color3.fromHex("#9E7BFF") }
		addParticles(18, function(i)
			local s = 3 + (i % 3) * 2
			local f = Art.box(frontLayer, 0, 0, s, s, voidColors[i % #voidColors + 1])
			return { frame = f, seed = i * 0.41, speed = 0.8 + (i % 4) * 0.2, spanX = 120, spanY = 75 }
		end, function(p, i, t, alpha)
			-- Stars spiral inward and speed up as gravity pulls them into the event horizon.
			local life = (t * p.speed * 0.5 + p.seed) % 1
			local radius = 150 - life * 105
			local angle = i * 0.7 + t * 0.6 + life * life * 7
			p.frame.Position = UDim2.fromOffset(math.cos(angle) * radius, math.sin(angle) * radius * 0.45)
			p.frame.BackgroundTransparency = 1 - alpha * math.min(1, life * 4) * math.min(1, (1 - life) * 1.4)
		end)
	elseif mascotId == "RedBalloon" then
		-- Clusters of rising glossy red balloons surrounding the mascot.
		local balloons = {}
		for i = 1, 14 do
			local scale = 0.65 + (i % 4) * 0.22
			local w, h = math.round(18 * scale), math.round(22 * scale)
			local wrap = Screen.frame(if i % 3 == 0 then frontLayer else backLayer, {
				Size = UDim2.fromOffset(w, h + 14),
			})
			local bulb = Screen.frame(wrap, {
				Size = UDim2.fromOffset(w, h),
				BackgroundColor3 = if i % 2 == 0
					then Color3.fromHex("#C8102E")
					else Color3.fromHex("#E31B3D"),
				BackgroundTransparency = 0.05,
			})
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = bulb })
			Ui.stroke(Color3.fromHex("#7E0A1C"), 1.5).Parent = bulb
			local shine = Art.box(
				bulb,
				math.round(w * 0.2),
				math.round(h * 0.2),
				math.max(3, math.round(w * 0.26)),
				math.max(3, math.round(h * 0.24)),
				Color3.fromHex("#FF9AA8")
			)
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = shine })
			Art.box(wrap, math.floor(w / 2), h, 1, 13, Color3.fromHex("#2B1A20")).BackgroundTransparency =
				0.25
			balloons[i] = { wrap = wrap, bulb = bulb, side = if i % 2 == 0 then -1 else 1, lane = (i % 7) }
		end
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.75 + 0.35 * alpha
			for i, b in balloons do
				local cycle = (t * (0.38 + (i % 4) * 0.08) + i * 0.13) % 1
				local x = b.side * (32 + b.lane * 16) + math.sin(t * 2 + i) * 8
				local y = 78 - cycle * 175
				b.wrap.Position = UDim2.fromOffset(x, y)
				b.wrap.Rotation = math.sin(t * 1.8 + i) * 9
				b.bulb.BackgroundTransparency = 1 - alpha * (1 - math.max(0, cycle - 0.75) / 0.25) * 0.95
			end
		end)
		local confettiColors = {
			Color3.fromHex("#FFD15A"),
			Color3.fromHex("#FFFFFF"),
			Color3.fromHex("#FF9AA8"),
			Color3.fromHex("#5CE1E6"),
			Color3.fromHex("#E31B3D"),
		}
		addParticles(24, function(i)
			local f = Art.box(frontLayer, 0, 0, 4 + i % 3, 7 - i % 3, confettiColors[i % #confettiColors + 1])
			return { frame = f, seed = (i % 3) * 0.33, speed = 0.55, spanX = 120 + (i % 4) * 20, spanY = 90 }
		end, function(p, i, t, alpha)
			-- Three staggered bursts: shoot outward, then flutter down.
			local life = (t * p.speed + p.seed) % 1
			local angle = i * 2.39996
			local reach = 1 - (1 - math.min(1, life * 2.5)) ^ 3
			p.frame.Position = UDim2.fromOffset(
				math.cos(angle) * reach * p.spanX * 0.6 + math.sin(t * 6 + i) * 4 * life,
				-20 + math.sin(angle) * reach * p.spanY * 0.5 + life * life * 60
			)
			p.frame.Rotation = t * 300 + i * 47
			p.frame.BackgroundTransparency = 1 - alpha * (1 - life) * 0.95
		end)
		-- Soft sky clouds drifting down past the rising cluster.
		addParticles(5, function(i)
			local cloud = Screen.frame(backLayer, { Size = UDim2.fromOffset(1, 1) })
			for _, spec in { { -16, 3, 30 }, { 0, -4, 36 }, { 16, 3, 28 } } do
				soft(cloud, spec[1], spec[2], spec[3], spec[3] * 0.62, Color3.fromHex("#FFFFFF"), 1)
			end
			return { frame = cloud, seed = i / 5, speed = 0.18, spanX = 220, spanY = 240 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position =
				UDim2.fromOffset(((i * 53) % 220) - 110 + math.sin(t * 0.6 + i) * 10, -110 + life * p.spanY)
			for _, puff in p.frame:GetChildren() do
				if puff:IsA("Frame") then
					puff.BackgroundTransparency = 1 - alpha * math.sin(life * math.pi) * 0.75
				end
			end
		end)
		-- Celebratory sparkle bursts: four-point twinkles popping around the balloons.
		addParticles(8, function(i)
			local star = Screen.frame(frontLayer, { Size = UDim2.fromOffset(1, 1) })
			for _, rot in { 0, 90 } do
				local ray =
					soft(star, 0, 0, 14, 3, Color3.fromHex(if i % 2 == 0 then "#FFF6C2" else "#FFFFFF"), 1)
				ray.Rotation = rot
			end
			return { frame = star, seed = i / 8, speed = 0.7, spanX = 180, spanY = 160 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			local cycle = math.floor(t * p.speed + p.seed)
			p.frame.Position = UDim2.fromOffset(
				math.sin(i * 3.1 + cycle * 1.7) * p.spanX * 0.5,
				math.cos(i * 2.3 + cycle * 2.9) * p.spanY * 0.4 - 20
			)
			local pop = math.sin(math.min(1, life * 2) * math.pi)
			p.frame.Rotation = life * 90
			for _, ray in p.frame:GetChildren() do
				if ray:IsA("Frame") then
					ray.Size = UDim2.fromOffset(6 + pop * 12, 3)
					ray.BackgroundTransparency = 1 - alpha * pop
				end
			end
		end)
	elseif mascotId == "BoneDragon" then
		-- A massive spectral bone dragon rises behind: undulating spine, glowing ribcage and skull,
		-- skeletal wings with ghostly membranes, animated blue soul flames and swirling soul wisps.
		local BONE = Color3.fromHex("#EDE6D3")
		local GHOST = Color3.fromHex("#4DE8FF")
		local dragon = Screen.frame(backLayer, { Size = UDim2.fromOffset(1, 1) })
		local haze = soft(dragon, 0, -30, 220, 260, Color3.fromHex("#0E3A5A"), 1)
		Ui.make("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0.35),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = haze,
		})
		local spine = {}
		for k = 1, 18 do
			local size = 20 - k * 0.6
			local vertebra = soft(dragon, 0, 0, size, size * 0.7, BONE, 1)
			Ui.stroke(GHOST, 1).Parent = vertebra
			spine[k] = vertebra
		end
		-- Ribcage: hollow glowing arcs hung from vertebrae 5-10.
		local ribs = {}
		for k = 1, 6 do
			local rib = Screen.frame(dragon, { AnchorPoint = Vector2.new(0.5, 0.5) })
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = rib })
			local stroke = Ui.stroke(Color3.fromHex("#BDF7FF"), 2) :: UIStroke
			stroke.Parent = rib
			ribs[k] = { frame = rib, stroke = stroke, w = 70 - k * 7 }
		end
		-- Skull with a hinged jaw and glowing sockets.
		local skull = soft(dragon, 0, 0, 46, 32, Color3.fromHex("#E8FBFF"), 1)
		Ui.stroke(GHOST, 1.5).Parent = skull
		local eyes = { soft(skull, 13, 12, 9, 7, GHOST, 0), soft(skull, 33, 12, 9, 7, GHOST, 0) }
		local jaw = soft(skull, 23, 34, 34, 10, BONE, 0)
		for _, horn in { -1, 1 } do
			local h = soft(skull, 23 + horn * 18, -4, 6, 18, BONE, 0)
			h.Rotation = horn * 30
		end
		-- Skeletal wings: long finger bones with translucent ghost membranes between them.
		local membrane = {
			count = 5,
			length = 150,
			thick = 34,
			spread = 80,
			tilt = -10,
			colors = { GHOST },
			tip = Color3.fromHex("#2B7CFF"),
			alpha = 0.6,
			tipAlpha = 0.92,
		}
		local bones = {
			count = 5,
			length = 156,
			thick = 4,
			spread = 80,
			tilt = -10,
			colors = { BONE },
			tip = Color3.fromHex("#A79F8A"),
			alpha = 0,
			tipAlpha = 0.15,
		}
		local wingRoot = Screen.frame(dragon, { Size = UDim2.fromOffset(1, 1) })
		local wings: { Wing } = {}
		for _, spec in { membrane, bones } do
			for _, side in { -1, 1 } do
				table.insert(wings, featherWing(wingRoot, side * 8, 0, side, spec :: any))
			end
		end
		local aura = makeRing(backLayer, GHOST, 3, 1)

		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.55 + 0.6 * alpha
			-- The dragon surges up from below as the climb builds, then sways in place.
			local rise = (1 - alpha) * 140
			dragon.Position = UDim2.fromOffset(0, rise)
			haze.BackgroundTransparency = 1 - alpha * 0.55
			local points = {}
			for k, vertebra in spine do
				local x = math.sin(t * 1.5 - k * 0.45) * (12 + k * 2.4)
				local y = 110 - k * 10
				points[k] = Vector2.new(x, y)
				vertebra.Position = UDim2.fromOffset(x, y)
				vertebra.BackgroundTransparency = 1 - alpha * 0.55
			end
			for k, rib in ribs do
				local at = points[4 + k]
				local breathe = 1 + 0.06 * math.sin(t * 2.4 + k)
				rib.frame.Position = UDim2.fromOffset(at.X, at.Y + 6)
				rib.frame.Size = UDim2.fromOffset(rib.w * breathe, 16)
				rib.stroke.Transparency = 1 - alpha * (0.55 + 0.25 * math.sin(t * 3 + k))
			end
			local neck = points[#points]
			skull.Position = UDim2.fromOffset(neck.X, neck.Y - 26)
			skull.Rotation = math.sin(t * 1.5) * 8
			skull.BackgroundTransparency = 1 - alpha * 0.75
			jaw.Position = UDim2.fromOffset(23, 32 + math.max(0, math.sin(t * 2.2)) * 6)
			for _, eye in eyes do
				eye.BackgroundTransparency = 1 - alpha * (0.6 + 0.4 * math.sin(t * 5))
			end
			local shoulders = points[12]
			wingRoot.Position = UDim2.fromOffset(shoulders.X, shoulders.Y)
			for _, wing in wings do
				flapWing(wing, t, math.sin(t * 2.4) * 26 - 6, 6, alpha)
			end
			local ringAge = (t * 0.7) % 1
			aura.frame.Visible = true
			local sz = 90 + ringAge * 160
			aura.frame.Size = UDim2.fromOffset(sz, sz * 0.6)
			aura.stroke.Transparency = 1 - alpha * (1 - ringAge) * 0.7
		end)

		-- Animated ghost flames licking up around the mascot.
		local flameColors = {
			Color3.fromHex("#4DE8FF"),
			Color3.fromHex("#9CF6FF"),
			Color3.fromHex("#2B7CFF"),
			Color3.fromHex("#E0FBFF"),
		}
		addParticles(18, function(i)
			local w = 6 + (i % 3) * 3
			local h = 12 + (i % 4) * 5
			local f = Art.box(frontLayer, 0, 0, w, h, flameColors[i % #flameColors + 1])
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = f })
			Ui.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.65, 0), Parent = f })
			return { frame = f, seed = i * 0.29, speed = 0.8 + (i % 3) * 0.22, spanX = 95, spanY = 110 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position =
				UDim2.fromOffset(((i % 9) - 4) * 20 + math.sin(t * 6 + i) * 7, 40 - life * p.spanY)
			p.frame.Size = UDim2.fromOffset(p.frame.Size.X.Offset, (12 + (i % 4) * 5) * (1 - life * 0.6))
			p.frame.Rotation = math.sin(t * 8 + i) * 12
			p.frame.BackgroundTransparency = 1 - alpha * (1 - life) * 0.9
		end)
		-- Soul wisps: small glowing orbs spiralling upward around the dragon.
		addParticles(14, function(i)
			local wisp =
				soft(frontLayer, 0, 0, 6, 6, Color3.fromHex(if i % 2 == 0 then "#BDF7FF" else "#7FD8FF"), 1)
			Ui.stroke(Color3.fromHex("#4DE8FF"), 1).Parent = wisp
			return { frame = wisp, seed = i / 14, speed = 0.3 + (i % 4) * 0.05, spanX = 120, spanY = 220 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			local angle = life * 9 + i
			p.frame.Position = UDim2.fromOffset(
				math.cos(angle) * (30 + life * 60),
				80 - life * p.spanY + math.sin(angle) * 10
			)
			local glow = math.sin(life * math.pi)
			p.frame.BackgroundTransparency = 1 - alpha * glow * 0.85
			local stroke = p.frame:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Transparency = 1 - alpha * glow * 0.6
			end
		end)
	elseif mascotId == "MoonFisher" then
		-- Glowing crescent halo + expanding starlight rings + twinkling constellation stars.
		local night = soft(backLayer, 0, 0, 230, 190, Color3.fromHex("#141B4A"), 0.35)
		Ui.make("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.9),
				NumberSequenceKeypoint.new(0.5, 0.1),
				NumberSequenceKeypoint.new(1, 0.9),
			}),
			Parent = night,
		})
		local moonHalo = soft(backLayer, 0, 0, 124, 124, Color3.fromHex("#F4E7A1"), 0.68)
		-- Crescent moon: a gold disc bitten by a night-coloured disc.
		local moon = soft(backLayer, -70, -62, 34, 34, Color3.fromHex("#FFE38A"), 0)
		soft(moon, 24, 12, 30, 30, Color3.fromHex("#141B4A"), 0)
		-- Two crab-like (Cancer) constellation clusters joined by faint lines.
		local clusters = {
			{
				Vector2.new(46, -70),
				Vector2.new(62, -52),
				Vector2.new(84, -60),
				Vector2.new(70, -34),
				Vector2.new(96, -30),
			},
			{
				Vector2.new(-96, 10),
				Vector2.new(-78, -6),
				Vector2.new(-60, 4),
				Vector2.new(-74, 26),
				Vector2.new(-52, 30),
			},
		}
		local constellationStars = {}
		for _, points in clusters do
			for k = 2, #points do
				link(
					backLayer,
					points[if k == 4 then 2 else k - 1],
					points[k],
					Color3.fromHex("#B8C8FF"),
					0.45
				)
			end
			for _, point in points do
				table.insert(
					constellationStars,
					soft(backLayer, point.X, point.Y, 6, 6, Color3.fromHex("#FFF6C2"), 0)
				)
			end
		end
		local rings = {
			makeRing(backLayer, Color3.fromHex("#F4E7A1"), 3, 1),
			makeRing(backLayer, Color3.fromHex("#9FB7FF"), 2, 1),
		}
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.6 + 0.5 * alpha
			moonHalo.BackgroundTransparency = 1 - alpha * (0.28 + 0.1 * math.sin(t * 3))
			night.BackgroundTransparency = 1 - alpha * 0.65
			moon.Rotation = math.sin(t * 0.8) * 8
			for k, star in constellationStars do
				star.BackgroundTransparency = 1 - alpha * (0.6 + 0.4 * math.sin(t * 3 + k * 1.3))
			end
			for i, r in rings do
				local age = (t * 0.6 + (i - 1) * 0.5) % 1
				local sz = 80 + age * 140
				r.frame.Visible = true
				r.frame.Size = UDim2.fromOffset(sz, sz)
				r.stroke.Transparency = 1 - alpha * (1 - age) * 0.85
			end
		end)
		addParticles(16, function(i)
			local s = 3 + (i % 3) * 2
			local f = Art.box(
				frontLayer,
				0,
				0,
				s,
				s,
				if i % 2 == 0 then Color3.fromHex("#F4E7A1") else Color3.fromHex("#9FB7FF")
			)
			return { frame = f, seed = i * 0.33, speed = 0.5 + (i % 4) * 0.15, spanX = 110, spanY = 120 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			local angle = i * 0.8 + t * 0.8
			local dist = 36 + (i % 5) * 18
			p.frame.Position =
				UDim2.fromOffset(math.cos(angle) * dist, math.sin(angle) * dist * 0.6 - life * 30)
			p.frame.Rotation = t * 90 + i * 25
			p.frame.BackgroundTransparency = 1 - alpha * (0.45 + 0.55 * math.sin(t * 7 + i))
		end)
		-- Cast line: a sagging dotted line from the rod tip to a glowing star lure with a starlight trail.
		local lineDots = {}
		for i = 1, 12 do
			lineDots[i] = Art.box(frontLayer, 0, 0, 2, 2, Color3.fromHex("#E8E4FF"))
		end
		local lure = Screen.frame(frontLayer, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(16, 16),
			BackgroundColor3 = Color3.fromHex("#FFF6C2"),
		})
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = lure })
		local lureGlow = Ui.stroke(Color3.fromHex("#F4E7A1"), 4) :: UIStroke
		lureGlow.Parent = lure
		local trailDots = {}
		for i = 1, 10 do
			trailDots[i] =
				Art.box(frontLayer, 0, 0, 4, 4, Color3.fromHex(if i % 2 == 0 then "#F4E7A1" else "#9FB7FF"))
		end
		local history: { Vector2 } = {}
		table.insert(updaters, function(t, alpha)
			local tipX, tipY = 18, -30
			local cast = math.min(1, alpha * 1.4)
			local lureX = tipX + (50 + math.sin(t * 1.3) * 26) * cast
			local lureY = tipY + (70 + math.cos(t * 1.7) * 14) * cast
			for i, dot in lineDots do
				local u = i / #lineDots
				dot.Position = UDim2.fromOffset(
					tipX + (lureX - tipX) * u,
					tipY + (lureY - tipY) * u + math.sin(u * math.pi) * 10
				)
				dot.BackgroundTransparency = 1 - alpha * 0.8
			end
			lure.Position = UDim2.fromOffset(lureX, lureY)
			lure.Rotation = t * 90
			lure.BackgroundTransparency = 1 - alpha
			lureGlow.Transparency = 1 - alpha * (0.5 + 0.4 * math.sin(t * 6))
			table.insert(history, 1, Vector2.new(lureX, lureY))
			if #history > 40 then
				table.remove(history)
			end
			for i, dot in trailDots do
				local at = history[math.min(#history, i * 4)]
				dot.Position = UDim2.fromOffset(at.X - 2, at.Y - 2)
				dot.BackgroundTransparency = 1 - alpha * (1 - i / #trailDots) * 0.9
			end
		end)
	elseif mascotId == "Albatross" then
		-- Long sculpted feathered wings banking through slipstream arcs + Mach rings.
		local primaries = {
			count = 9,
			length = 180,
			thick = 12,
			spread = 38,
			tilt = -6,
			colors = { Color3.fromHex("#FFFFFF"), Color3.fromHex("#E8EEF5") },
			tip = Color3.fromHex("#2E3B4E"),
			alpha = 0,
			tipAlpha = 0.05,
		}
		local coverts = {
			count = 6,
			length = 92,
			thick = 14,
			spread = 34,
			tilt = -2,
			colors = { Color3.fromHex("#C9D6E4") },
			tip = Color3.fromHex("#FFFFFF"),
			alpha = 0,
			tipAlpha = 0.1,
		}
		local wings: { Wing } = {}
		for _, spec in { primaries, coverts } do
			for _, side in { -1, 1 } do
				table.insert(wings, featherWing(backLayer, side * 6, -4, side, spec :: any))
			end
		end
		local mach = {
			makeRing(backLayer, Color3.fromHex("#FFFFFF"), 3, 1),
			makeRing(backLayer, Color3.fromHex("#9FD8FF"), 2, 1),
		}
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.6 + 0.5 * alpha
			local bank = math.sin(t * 0.9) * 9
			for _, wing in wings do
				flapWing(wing, t, math.sin(t * 2.2) * 8 + wing.side * bank, 3, alpha)
			end
			for i, r in mach do
				local age = (t * 0.9 + (i - 1) * 0.45) % 1
				local sz = 68 + age * 150
				r.frame.Visible = true
				r.frame.Size = UDim2.fromOffset(sz, sz * 0.45)
				r.stroke.Transparency = 1 - alpha * (1 - age) * 0.88
			end
		end)
		-- Slipstream: long wind arcs peel off the wingtips and sweep past while it banks.
		addParticles(12, function(i)
			local f = Art.box(
				backLayer,
				0,
				0,
				40 + (i % 3) * 22,
				3,
				if i % 2 == 0 then Color3.fromHex("#FFFFFF") else Color3.fromHex("#BFE6FF")
			)
			Ui.corner(2).Parent = f
			return { frame = f, seed = i * 0.29, speed = 1.1 + (i % 3) * 0.3, spanX = 180, spanY = 160 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			local side = if i % 2 == 0 then 1 else -1
			p.frame.Position = UDim2.fromOffset(
				side * (40 + math.sin(life * math.pi) * 60) - p.frame.Size.X.Offset / 2,
				-70 + life * p.spanY
			)
			p.frame.Rotation = side * (20 - life * 40) + math.sin(t * 1.2) * 12
			p.frame.BackgroundTransparency = 1 - alpha * math.sin(life * math.pi) * 0.85
		end)
	elseif mascotId == "CloudShiba" then
		-- Rides a glowing nimbus cloud with streaming wind ribbons.
		local nimbus = Screen.frame(backLayer, { Size = UDim2.fromOffset(1, 1) })
		local glow = Screen.frame(nimbus, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(-4, 34),
			Size = UDim2.fromOffset(150, 56),
			BackgroundColor3 = Color3.fromHex("#FFE7A8"),
			BackgroundTransparency = 0.7,
		})
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = glow })
		local puffs = {}
		for i, spec in { { -46, 4, 40 }, { -20, -4, 48 }, { 10, -2, 44 }, { 36, 6, 36 }, { -8, 12, 58 } } do
			local puff = Screen.frame(nimbus, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(spec[1], 30 + spec[2]),
				Size = UDim2.fromOffset(spec[3], math.round(spec[3] * 0.62)),
				BackgroundColor3 = if i == 5 then Color3.fromHex("#DCEBFF") else Color3.fromHex("#FFFFFF"),
				BackgroundTransparency = 0.05,
			})
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = puff })
			puffs[i] = puff
		end
		local ribbons = {}
		for i = 1, 4 do
			local ribbon = Art.box(
				backLayer,
				0,
				0,
				70 + i * 14,
				4,
				if i % 2 == 0 then Color3.fromHex("#9FD8FF") else Color3.fromHex("#FFFFFF")
			)
			Ui.corner(2).Parent = ribbon
			ribbons[i] = ribbon
		end
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.6 + 0.5 * alpha
			nimbus.Position = UDim2.fromOffset(0, math.sin(t * 2.2) * 3)
			for i, puff in puffs do
				puff.Rotation = math.sin(t * 1.6 + i) * 4
				puff.BackgroundTransparency = 1 - alpha * 0.95
			end
			glow.BackgroundTransparency = 1 - alpha * (0.3 + 0.12 * math.sin(t * 4))
			for i, ribbon in ribbons do
				local phase = (t * 0.9 + i * 0.25) % 1
				ribbon.Position = UDim2.fromOffset(
					(if i % 2 == 0 then 1 else -1) * (30 + phase * 60) - ribbon.Size.X.Offset / 2,
					26 + i * 6 + math.sin(t * 5 + i) * 6
				)
				ribbon.Rotation = math.sin(t * 3 + i) * 8
				ribbon.BackgroundTransparency = 1 - alpha * (1 - phase) * 0.8
			end
		end)
	elseif mascotId == "HotAirBalloon" then
		-- Billowing burner flame bursts with rising heat rings and puffs.
		local burner = Screen.frame(frontLayer, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromOffset(0, 6),
			Size = UDim2.fromOffset(16, 24),
			BackgroundColor3 = Color3.fromHex("#FFD15A"),
		})
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = burner })
		local core = Screen.frame(burner, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromScale(0.5, 0.6),
			BackgroundColor3 = Color3.fromHex("#FFF6C2"),
		})
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = core })
		local heat = makeRing(backLayer, Color3.fromHex("#FFB347"), 2, 1)
		-- Warm envelope glow lit from the burner below.
		local warmth = soft(backLayer, 0, -18, 96, 84, Color3.fromHex("#FFB347"), 1)
		Ui.make("UIGradient", {
			Rotation = -90,
			Color = ColorSequence.new(Color3.fromHex("#FFF1A8"), Color3.fromHex("#FF8A3C")),
			Transparency = NumberSequence.new(0.2, 1),
			Parent = warmth,
		})
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.6 + 0.5 * alpha
			local roar = 0.6 + 0.4 * math.abs(math.sin(t * 7))
			warmth.BackgroundTransparency = 1 - alpha * (0.35 + 0.25 * roar)
			burner.Size = UDim2.fromOffset(14 + roar * 6, 14 + roar * 22)
			burner.BackgroundTransparency = 1 - alpha * 0.9
			core.BackgroundTransparency = 1 - alpha
			local age = (t * 0.8) % 1
			heat.frame.Visible = true
			heat.frame.Position = UDim2.fromOffset(0, -20 - age * 50)
			heat.frame.Size = UDim2.fromOffset(60 + age * 80, 24 + age * 30)
			heat.stroke.Transparency = 1 - alpha * (1 - age) * 0.7
		end)
		addParticles(14, function(i)
			local s = 8 + (i % 3) * 5
			local f = Art.box(
				backLayer,
				0,
				0,
				s,
				s,
				if i % 2 == 0 then Color3.fromHex("#FFFFFF") else Color3.fromHex("#FFE3A8")
			)
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = f })
			return { frame = f, seed = i * 0.31, speed = 0.5 + (i % 4) * 0.12, spanX = 120, spanY = 140 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position =
				UDim2.fromOffset(((i % 7) - 3) * 22 + math.sin(t + i) * 10, 60 - life * p.spanY)
			p.frame.BackgroundTransparency = 1 - alpha * (1 - life) * 0.55
		end)
	elseif mascotId == "Balloon" then
		-- Buoyant sway: the whole scene bobs on a slow swell while cloud puffs rise past.
		local puffs = {}
		for i = 1, 6 do
			local cluster = Screen.frame(backLayer, { Size = UDim2.fromOffset(1, 1) })
			local s = 0.7 + (i % 3) * 0.25
			for _, spec in { { -10, 2, 20 }, { 2, -3, 24 }, { 13, 3, 18 } } do
				soft(
					cluster,
					spec[1] * s,
					spec[2] * s,
					spec[3] * s,
					spec[3] * s * 0.7,
					Color3.fromHex(if i % 2 == 0 then "#FFFFFF" else "#EAF6FF"),
					0
				)
			end
			puffs[i] = cluster
		end
		local shimmer = makeRing(backLayer, Color3.fromHex("#BFE6FF"), 2, 1)
		table.insert(updaters, function(t, alpha)
			backScale.Scale = (0.6 + 0.45 * alpha) * (1 + 0.04 * math.sin(t * 1.6))
			for i, cluster in puffs do
				local life = (t * (0.2 + (i % 3) * 0.05) + i / 6) % 1
				cluster.Position = UDim2.fromOffset(
					(if i % 2 == 0 then 1 else -1) * (46 + (i % 3) * 18) + math.sin(t * 1.2 + i) * 8,
					80 - life * 190
				)
				for _, puff in cluster:GetChildren() do
					if puff:IsA("Frame") then
						puff.BackgroundTransparency = 1 - alpha * math.sin(life * math.pi) * 0.85
					end
				end
			end
			local age = (t * 0.6) % 1
			shimmer.frame.Visible = true
			shimmer.frame.Position = UDim2.fromOffset(0, 24 + age * 20)
			shimmer.frame.Size = UDim2.fromOffset(40 + age * 70, 14 + age * 18)
			shimmer.stroke.Transparency = 1 - alpha * (1 - age) * 0.7
		end)
		addParticles(8, function(i)
			local f =
				soft(frontLayer, 0, 0, 4, 4, Color3.fromHex(if i % 2 == 0 then "#FFFFFF" else "#FFE38A"), 1)
			return { frame = f, seed = i / 8, speed = 0.4, spanX = 120, spanY = 110 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position = UDim2.fromOffset(math.sin(i * 2.4 + t) * p.spanX * 0.5, 40 - life * p.spanY)
			p.frame.BackgroundTransparency = 1 - alpha * (1 - life) * (0.5 + 0.5 * math.sin(t * 8 + i))
		end)
	elseif mascotId == "Macaw" then
		-- Sculpted rainbow wings: red coverts over gold and blue primaries.
		local primaries = {
			count = 9,
			length = 150,
			thick = 15,
			spread = 65,
			tilt = 0,
			colors = {
				Color3.fromHex("#D8352A"),
				Color3.fromHex("#F2C230"),
				Color3.fromHex("#2F64C8"),
				Color3.fromHex("#2F64C8"),
			},
			tip = Color3.fromHex("#1E3F8F"),
			alpha = 0,
			tipAlpha = 0.1,
		}
		local coverts = {
			count = 6,
			length = 82,
			thick = 15,
			spread = 55,
			tilt = 4,
			colors = { Color3.fromHex("#D8352A") },
			tip = Color3.fromHex("#F2C230"),
			alpha = 0,
			tipAlpha = 0.05,
		}
		local wings: { Wing } = {}
		for _, spec in { primaries, coverts } do
			for _, side in { -1, 1 } do
				table.insert(wings, featherWing(backLayer, side * 6, -2, side, spec :: any))
			end
		end
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.5 + 0.55 * alpha
			for _, wing in wings do
				flapWing(wing, t, math.sin(t * 5.2) * 22 - 4, 5, alpha)
			end
		end)
		local featherColors = {
			Color3.fromHex("#D8352A"),
			Color3.fromHex("#F2C230"),
			Color3.fromHex("#2F64C8"),
			Color3.fromHex("#36B37E"),
		}
		addParticles(14, function(i)
			local f = Art.box(frontLayer, 0, 0, 10, 4, featherColors[i % #featherColors + 1])
			Ui.corner(2).Parent = f
			return { frame = f, seed = i * 0.23, speed = 0.45 + (i % 3) * 0.15, spanX = 140, spanY = 120 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position =
				UDim2.fromOffset(((i % 9) - 4) * 18 + math.sin(t * 3 + i) * 14, -30 + life * p.spanY)
			p.frame.Rotation = math.sin(t * 4 + i) * 50
			p.frame.BackgroundTransparency = 1 - alpha * (1 - life) * 0.9
		end)
	elseif mascotId == "Dragonfly" then
		-- Four shimmering glass wings humming wide + skimming ripple rings.
		-- Wings 1-4 hum; 5-8 are faint echoes held at the stroke extremes so the hum reads as a blur.
		local wings = {}
		for n = 1, 8 do
			local i = (n - 1) % 4 + 1
			local wing = Screen.frame(backLayer, {
				AnchorPoint = Vector2.new(if i <= 2 then 1 else 0, 0.5),
				Position = UDim2.fromOffset(if i <= 2 then -4 else 4, if i % 2 == 1 then -10 else 4),
				Size = UDim2.fromOffset(if i % 2 == 1 then 92 else 74, 18),
				BackgroundColor3 = Color3.fromHex(if i % 2 == 1 then "#C8FFF8" else "#8FE3FF"),
				BackgroundTransparency = 0.45,
			})
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = wing })
			Ui.make("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromHex("#C8FFF8")),
					ColorSequenceKeypoint.new(0.5, Color3.fromHex("#E7B8FF")),
					ColorSequenceKeypoint.new(1, Color3.fromHex("#FFE7A8")),
				}),
				Transparency = NumberSequence.new(0.1, 0.7),
				Rotation = if i <= 2 then 180 else 0,
				Parent = wing,
			})
			wings[n] = wing
		end
		local ripples = {
			makeRing(backLayer, Color3.fromHex("#5CE1E6"), 2, 1),
			makeRing(backLayer, Color3.fromHex("#C8F4FF"), 2, 1),
		}
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.55 + 0.5 * alpha
			for n, wing in wings do
				local i = (n - 1) % 4 + 1
				local echo = n > 4
				local hum = if echo then (if i % 2 == 1 then 16 else -16) else math.sin(t * 34 + i) * 16
				wing.Rotation = (if i <= 2 then -1 else 1) * ((if i % 2 == 1 then 12 else -10) + hum)
				wing.BackgroundTransparency = if echo
					then 1 - alpha * 0.15
					else 1 - alpha * (0.4 + 0.2 * math.sin(t * 9 + i))
				-- Iridescent shimmer: the colour band slides along the wing.
				local grad = wing:FindFirstChildOfClass("UIGradient")
				if grad then
					grad.Offset = Vector2.new(math.sin(t * 3 + n) * 0.3, 0)
				end
			end
			for i, r in ripples do
				local age = (t * 0.75 + (i - 1) * 0.5) % 1
				r.frame.Visible = true
				r.frame.Position = UDim2.fromOffset(0, 40)
				r.frame.Size = UDim2.fromOffset(50 + age * 140, 12 + age * 26)
				r.stroke.Transparency = 1 - alpha * (1 - age) * 0.8
			end
		end)
		addParticles(10, function(i)
			local f = Art.box(
				frontLayer,
				0,
				0,
				22 + (i % 3) * 8,
				2,
				Color3.fromHex(if i % 2 == 0 then "#C8FFF8" else "#FFE7A8")
			)
			Ui.make("UIGradient", { Transparency = NumberSequence.new(1, 0), Parent = f })
			return { frame = f, seed = i * 0.31, speed = 1.4 + (i % 3) * 0.4, spanX = 160, spanY = 90 }
		end, function(p, i, t, alpha)
			-- Darting pond-light trails zipping past.
			local life = (t * p.speed + p.seed) % 1
			local side = if i % 2 == 0 then 1 else -1
			p.frame.Position = UDim2.fromOffset(side * (-80 + life * p.spanX), 30 - (i % 5) * 18 - life * 20)
			p.frame.Rotation = side * -12
			p.frame.BackgroundTransparency = 1 - alpha * math.sin(life * math.pi) * 0.9
		end)
	elseif mascotId == "TungTungSahur" then
		-- Over-the-top drum showcase: swinging wooden bat, beat shockwaves, rhythm notes and sparks.
		local batPivot =
			Screen.frame(frontLayer, { Position = UDim2.fromOffset(22, 4), Size = UDim2.fromOffset(1, 1) })
		local bat = Art.box(batPivot, -6, -58, 12, 58, Color3.fromHex("#C98A52"))
		Ui.corner(5).Parent = bat
		Ui.stroke(Color3.fromHex("#6B4426"), 2).Parent = bat
		Art.box(bat, 2, 6, 3, 40, Color3.fromHex("#E2B07A"))
		local drum = Screen.frame(backLayer, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(0, 40),
			Size = UDim2.fromOffset(64, 26),
			BackgroundColor3 = Color3.fromHex("#8E2F2A"),
		})
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = drum })
		Ui.stroke(Color3.fromHex("#F2B134"), 3).Parent = drum
		local shocks = {
			makeRing(backLayer, Color3.fromHex("#F2B134"), 4, 1),
			makeRing(backLayer, Color3.fromHex("#FFE6A8"), 3, 1),
			makeRing(backLayer, Color3.fromHex("#BD8150"), 2, 1),
		}
		table.insert(updaters, function(t, alpha)
			local beat = (t * 1.6) % 1
			local thump = math.max(0, 1 - beat * 5)
			backScale.Scale = (0.6 + 0.5 * alpha) * (1 + thump * 0.08)
			-- Fast downswing on the beat, slow wind-up afterwards.
			batPivot.Rotation = if beat < 0.2 then 25 - beat / 0.2 * 95 else -70 + (beat - 0.2) / 0.8 * 95
			bat.BackgroundTransparency = 1 - alpha
			drum.BackgroundTransparency = 1 - alpha * 0.95
			drum.Size = UDim2.fromOffset(64 + thump * 10, 26 - thump * 4)
			for i, r in shocks do
				local age = (t * 1.6 - (i - 1) * 0.12) % 1
				r.frame.Visible = true
				r.frame.Position = UDim2.fromOffset(0, 40)
				r.frame.Size = UDim2.fromOffset(60 + age * 220, 22 + age * 70)
				r.stroke.Transparency = 1 - alpha * (1 - age) * 0.9
			end
		end)
		-- Brainrot characters orbit him: each prop has eyes and scampering legs, and on its beat gets
		-- smacked skyward with a spin, a golden impact burst and speed lines.
		local props = {}
		for k, look in
			{
				{ "#F2D24B", 26, 11 }, -- banana
				{ "#7FB7E8", 28, 14 }, -- fish
				{ "#E85A4F", 24, 13 }, -- sneaker
				{ "#9A6A42", 16, 20 }, -- coffee cup
				{ "#8E9AA8", 28, 16 }, -- shark fin
				{ "#7BC86C", 22, 16 }, -- crocodile plane
			}
		do
			local holder = Screen.frame(frontLayer, { Size = UDim2.fromOffset(1, 1) })
			local legs = {}
			for _, side in { -1, 1 } do
				local leg =
					soft(holder, side * look[2] * 0.22, look[3] * 0.55, 4, 9, Color3.fromHex("#1A1012"), 0)
				table.insert(legs, leg)
			end
			local prop = soft(holder, 0, 0, look[2], look[3], Color3.fromHex(look[1]), 0)
			Ui.stroke(Color3.fromHex("#1A1012"), 1.5).Parent = prop
			soft(prop, look[2] * 0.3, look[3] * 0.4, 5, 5, Color3.fromHex("#FFFFFF"), 0)
			soft(prop, look[2] * 0.3, look[3] * 0.4, 2, 2, Color3.fromHex("#1A1012"), 0)
			soft(prop, look[2] * 0.62, look[3] * 0.4, 5, 5, Color3.fromHex("#FFFFFF"), 0)
			soft(prop, look[2] * 0.62, look[3] * 0.4, 2, 2, Color3.fromHex("#1A1012"), 0)
			-- Impact burst: a gold ring plus eight rays, flashed where the bat connects.
			local burst = Screen.frame(frontLayer, { Size = UDim2.fromOffset(1, 1), Visible = false })
			local ring = makeRing(burst, Color3.fromHex("#FFD15A"), 3, 1)
			ring.frame.Visible = true
			local rays = {}
			for r = 1, 8 do
				local ray =
					soft(burst, 0, 0, 14, 3, Color3.fromHex(if r % 2 == 0 then "#FFF1A8" else "#F2B134"), 0)
				ray.Rotation = r * 45
				rays[r] = ray
			end
			local streaks = {}
			for s = 1, 3 do
				streaks[s] = soft(frontLayer, 0, 0, 3, 26, Color3.fromHex("#FFF6C2"), 1)
			end
			props[k] = {
				holder = holder,
				prop = prop,
				legs = legs,
				burst = burst,
				ring = ring,
				rays = rays,
				streaks = streaks,
			}
		end
		table.insert(updaters, function(t, alpha)
			for k, p in props do
				local cycle = (t * 0.32 + k / #props) % 1
				local flying = cycle >= 0.72
				local f = if flying then (cycle - 0.72) / 0.28 else 0
				if not flying then
					local angle = t * 1.6 + k * math.pi * 2 / #props
					p.holder.Position = UDim2.fromOffset(math.cos(angle) * 82, 12 + math.sin(angle) * 32)
					p.holder.Rotation = math.sin(t * 3 + k) * 12
					for side, leg in p.legs do
						leg.Rotation = math.sin(t * 14 + k + side * math.pi) * 35
						leg.BackgroundTransparency = 1 - alpha
					end
				else
					p.holder.Position = UDim2.fromOffset(40 + f * 60, -10 - f * 170)
					p.holder.Rotation = f * 720
					for _, leg in p.legs do
						leg.BackgroundTransparency = 1 - alpha * (1 - f)
					end
				end
				p.prop.BackgroundTransparency = 1 - alpha * (1 - f)
				-- Golden impact burst right at the moment of the smack.
				local hit = if flying and f < 0.3 then f / 0.3 else -1
				p.burst.Visible = hit >= 0
				if hit >= 0 then
					p.burst.Position = UDim2.fromOffset(38, -8)
					local sz = 16 + hit * 60
					p.ring.frame.Size = UDim2.fromOffset(sz, sz)
					p.ring.stroke.Transparency = 1 - alpha * (1 - hit)
					for _, ray in p.rays do
						ray.Size = UDim2.fromOffset(10 + hit * 30, 3)
						ray.BackgroundTransparency = 1 - alpha * (1 - hit)
					end
				end
				-- Speed lines trail the launched character.
				for s, streak in p.streaks do
					if flying then
						streak.Position =
							UDim2.fromOffset(40 + f * 60 + (s - 2) * 8, -10 - f * 170 + 26 + s * 4)
						streak.Rotation = 20
						streak.BackgroundTransparency = 1 - alpha * (1 - f) * 0.8
					else
						streak.BackgroundTransparency = 1
					end
				end
			end
		end)
		local sparkColors = {
			Color3.fromHex("#F2B134"),
			Color3.fromHex("#FFE6A8"),
			Color3.fromHex("#FF8A3C"),
			Color3.fromHex("#FFFFFF"),
		}
		addParticles(18, function(i)
			local note = i % 3 == 0
			local size = if note then 7 else 4
			local f = Art.box(frontLayer, 0, 0, size, size, sparkColors[i % #sparkColors + 1])
			if note then
				Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = f })
				Art.box(f, 5, -9, 2, 10, sparkColors[i % #sparkColors + 1])
			end
			return { frame = f, seed = i * 0.19, speed = 0.7 + (i % 4) * 0.2, spanX = 150, spanY = 130 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			local angle = i * 2.4
			p.frame.Position = UDim2.fromOffset(
				math.cos(angle) * life * p.spanX * 0.6,
				30 + math.sin(angle) * life * 40 - life * p.spanY * 0.6
			)
			p.frame.Rotation = t * 60 + i * 30
			p.frame.BackgroundTransparency = 1 - alpha * (1 - life) * 0.95
		end)
	elseif mascotId == "Capybara" then
		-- Relaxed float: a yuzu bobbing on its head, breeze leaves and a lazy ripple ring.
		local yuzu = soft(frontLayer, -2, -24, 15, 14, Color3.fromHex("#F7B32B"), 0)
		Ui.stroke(Color3.fromHex("#0B0B12"), 1).Parent = yuzu
		soft(yuzu, 4, 4, 4, 3, Color3.fromHex("#FFE08A"), 0)
		local leaf = soft(yuzu, 11, -2, 8, 4, Color3.fromHex("#4FA43C"), 0)
		leaf.Rotation = -30
		local ripple = makeRing(backLayer, Color3.fromHex("#BFE8FF"), 2, 1)
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.7 + 0.3 * alpha
			yuzu.Position =
				UDim2.fromOffset(-2 + math.sin(t * 1.3) * 2, -26 - math.abs(math.sin(t * 2.6)) * 5 * alpha)
			yuzu.Rotation = math.sin(t * 1.3) * 10
			yuzu.BackgroundTransparency = 0
			local age = (t * 0.5) % 1
			ripple.frame.Visible = true
			ripple.frame.Position = UDim2.fromOffset(0, 30)
			ripple.frame.Size = UDim2.fromOffset(40 + age * 90, 10 + age * 16)
			ripple.stroke.Transparency = 1 - alpha * (1 - age) * 0.7
		end)
		addParticles(9, function(i)
			local f =
				soft(frontLayer, 0, 0, 9, 4, Color3.fromHex(if i % 3 == 0 then "#F2C94C" else "#6AD483"), 0)
			return { frame = f, seed = i / 9, speed = 0.35 + (i % 3) * 0.1, spanX = 200, spanY = 60 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position =
				UDim2.fromOffset(-100 + life * p.spanX, -30 + (i % 4) * 16 + math.sin(t * 2 + i) * 8)
			p.frame.Rotation = math.sin(t * 3 + i) * 60
			p.frame.BackgroundTransparency = 1 - alpha * math.sin(life * math.pi) * 0.9
		end)
		-- Soft pond mist drifting up from the ripple, with twinkling sparkles inside it.
		addParticles(12, function(i)
			local mist = i % 3 ~= 0
			local f = soft(
				backLayer,
				0,
				0,
				if mist then 22 + (i % 4) * 6 else 4,
				if mist then 9 else 4,
				Color3.fromHex(if mist then "#E6FAFF" else "#FFFFFF"),
				1
			)
			return { frame = f, seed = i / 12, speed = 0.3 + (i % 4) * 0.06, spanX = 110, spanY = 70 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			local mist = i % 3 ~= 0
			p.frame.Position =
				UDim2.fromOffset(math.sin(i * 2.1) * p.spanX * 0.5 + math.sin(t + i) * 6, 34 - life * p.spanY)
			p.frame.BackgroundTransparency = if mist
				then 1 - alpha * math.sin(life * math.pi) * 0.45
				else 1 - alpha * math.sin(life * math.pi) * (0.5 + 0.5 * math.sin(t * 9 + i))
		end)
	elseif mascotId == "Ladybug" or mascotId == "Monarch" then
		-- Fluttering curved patterned wings: spotted shells for Ladybug, veined orange for Monarch.
		local monarch = mascotId == "Monarch"
		local hinges = {}
		for _, side in { -1, 1 } do
			for tier = 1, 2 do
				local hinge = Screen.frame(backLayer, {
					Position = UDim2.fromOffset(side * 4, if tier == 1 then -6 else 6),
					Size = UDim2.fromOffset(1, 1),
				})
				local w, h = if tier == 1 then 58 else 44, if tier == 1 then 40 else 32
				local wing = soft(
					hinge,
					side * w / 2,
					(if tier == 1 then -1 else 1) * h * 0.25,
					w,
					h,
					if monarch
						then Color3.fromHex("#F08A24")
						elseif tier == 1 then Color3.fromHex("#D7322E")
						else Color3.fromHex("#E8F4FF"),
					if not monarch and tier == 2 then 0.45 else 0
				)
				Ui.stroke(Color3.fromHex("#0B0B12"), if monarch then 2.5 else 1.5).Parent = wing
				if monarch then
					Ui.make("UIGradient", {
						Color = ColorSequence.new(Color3.fromHex("#FFB347"), Color3.fromHex("#C4501A")),
						Rotation = if side > 0 then 0 else 180,
						Parent = wing,
					})
					for k = 1, 3 do
						soft(
							wing,
							w * (if side > 0 then 0.75 else 0.25),
							h * k / 4,
							4,
							4,
							Color3.fromHex("#FFFFFF"),
							0
						)
					end
					link(
						wing,
						Vector2.new(w / 2, h / 2),
						Vector2.new(if side > 0 then w - 6 else 6, 6),
						Color3.fromHex("#0B0B12"),
						0
					)
				elseif tier == 1 then
					for _, dot in { { 0.3, 0.35 }, { 0.65, 0.3 }, { 0.5, 0.7 } } do
						soft(wing, w * dot[1], h * dot[2], 9, 9, Color3.fromHex("#0B0B12"), 0)
					end
				end
				table.insert(hinges, { frame = hinge, wing = wing, w = w, tier = tier })
			end
		end
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.55 + 0.5 * alpha
			-- Butterfly flap: wings fold toward the body by narrowing, with a slight lift.
			local fold = 0.25 + 0.75 * math.abs(math.cos(t * (if monarch then 5 else 8)))
			for _, h in hinges do
				h.frame.Rotation = math.sin(t * 2 + h.tier) * 6
				local side = if h.frame.Position.X.Offset < 0 then -1 else 1
				h.wing.Size = UDim2.fromOffset(h.w * fold, h.wing.Size.Y.Offset)
				h.wing.Position = UDim2.fromOffset(side * h.w * fold / 2, h.wing.Position.Y.Offset)
			end
		end)
		addParticles(8, function(i)
			local f =
				soft(frontLayer, 0, 0, 5, 5, Color3.fromHex(if monarch then "#FFD6A8" else "#FFE36E"), 0)
			return { frame = f, seed = i / 8, speed = 0.5, spanX = 110, spanY = 100 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position = UDim2.fromOffset(math.sin(i * 2 + t) * p.spanX * 0.5, 30 - life * p.spanY)
			p.frame.BackgroundTransparency = 1 - alpha * (1 - life) * 0.85
		end)
	elseif mascotId == "Squirrel" then
		-- Tail swoosh arcs sweeping around it and an acorn trail tumbling behind.
		local swooshes = {}
		for i = 1, 2 do
			local arc = makeRing(backLayer, Color3.fromHex(if i == 1 then "#E0892F" else "#FFE7C2"), 4, 1)
			Ui.make("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.45, 1),
					NumberSequenceKeypoint.new(0.7, 0),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Parent = arc.stroke,
			})
			swooshes[i] = arc
		end
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.6 + 0.45 * alpha
			for i, arc in swooshes do
				arc.frame.Visible = true
				arc.frame.Size = UDim2.fromOffset(90 + i * 24, 70 + i * 18)
				arc.frame.Rotation = t * (if i == 1 then 260 else -200)
				arc.stroke.Transparency = 1 - alpha
			end
		end)
		addParticles(7, function(i)
			local acorn = soft(frontLayer, 0, 0, 8, 9, Color3.fromHex("#C9874A"), 0)
			Ui.stroke(Color3.fromHex("#0B0B12"), 1).Parent = acorn
			local cap = soft(acorn, 4, 1, 10, 5, Color3.fromHex("#6E3F24"), 0)
			cap.ZIndex = 2
			return { frame = acorn, seed = i / 7, speed = 0.55, spanX = 60, spanY = 120 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position = UDim2.fromOffset(math.sin(life * 6 + i) * 22, 20 + life * p.spanY)
			p.frame.Rotation = life * 540
			p.frame.BackgroundTransparency = 1 - alpha * (1 - life)
		end)
		-- Floating autumn leaves see-sawing down through the tail swish.
		local leafColors = { "#E0892F", "#C9592A", "#F2B134", "#B5452A" }
		addParticles(10, function(i)
			local leaf = soft(frontLayer, 0, 0, 10, 5, Color3.fromHex(leafColors[i % #leafColors + 1]), 0)
			return { frame = leaf, seed = i / 10, speed = 0.22 + (i % 3) * 0.06, spanX = 170, spanY = 130 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position =
				UDim2.fromOffset(-85 + (i * 41) % 170 + math.sin(life * 9 + i) * 18, -70 + life * p.spanY)
			p.frame.Rotation = math.sin(life * 9 + i) * 55
			p.frame.BackgroundTransparency = 1 - alpha * math.sin(life * math.pi)
		end)
	elseif mascotId == "PaperPlane" then
		-- No wings: a squadron of mini paper planes darts upward on curved slipstream trails.
		local planes = {}
		for i = 1, 6 do
			local plane = Screen.frame(frontLayer, { Size = UDim2.fromOffset(1, 1) })
			local body = soft(plane, 0, 0, 16, 6, Color3.fromHex("#FFFFFF"), 0)
			body.Rotation = -18
			Ui.stroke(Color3.fromHex("#8A97A8"), 1).Parent = body
			local fold = soft(plane, -2, 2, 12, 3, Color3.fromHex("#D6DEE8"), 0)
			fold.Rotation = 12
			local streak = {}
			for k = 1, 5 do
				streak[k] = soft(backLayer, 0, 0, 4, 2, Color3.fromHex("#BFE6FF"), 0)
			end
			planes[i] = { plane = plane, trail = streak, parts = { body, fold } }
		end
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 1
			for i, entry in planes do
				local side = if i % 2 == 0 then 1 else -1
				for k = 0, 5 do
					local life = (t * 0.6 + i / 6 - k * 0.025) % 1
					local x = side * (30 + (i % 3) * 22) + math.sin(life * 5 + i) * 30
					local y = 50 - life * 200
					if k == 0 then
						entry.plane.Position = UDim2.fromOffset(x, y)
						entry.plane.Rotation = -60 + math.cos(life * 5 + i) * 25 * side
						for _, part in entry.parts do
							part.BackgroundTransparency = 1 - alpha * math.sin(life * math.pi)
						end
					else
						local dot = entry.trail[k]
						dot.Position = UDim2.fromOffset(x, y)
						dot.BackgroundTransparency = 1 - alpha * math.sin(life * math.pi) * (1 - k / 6) * 0.8
					end
				end
			end
		end)
	elseif mascotId == "JellyPuff" then
		-- No wings: pulses upward trailing glowing tentacles, with translucent bubbles rising.
		local strands = {}
		for k = 1, 6 do
			local strand = Screen.frame(backLayer, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(-18 + k * 6, 14),
				Size = UDim2.fromOffset(3, 40),
				BackgroundTransparency = 0,
				BackgroundColor3 = Color3.fromHex("#FF9AD8"),
			})
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = strand })
			Ui.make("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new(0.1, 1),
				Color = ColorSequence.new(Color3.fromHex("#FFE1F2"), Color3.fromHex("#C774B8")),
				Parent = strand,
			})
			strands[k] = strand
		end
		local glow = soft(backLayer, 0, 0, 70, 60, Color3.fromHex("#FFB8E4"), 0.7)
		table.insert(updaters, function(t, alpha)
			local pulse = math.max(0, math.sin(t * 4))
			backScale.Scale = 0.8 + 0.2 * alpha
			glow.BackgroundTransparency = 1 - alpha * (0.2 + pulse * 0.25)
			glow.Size = UDim2.fromOffset(66 + pulse * 14, 56 + pulse * 10)
			for k, strand in strands do
				strand.Size = UDim2.fromOffset(3, 36 + pulse * 26 + (k % 3) * 6)
				strand.Rotation = math.sin(t * 3 + k * 0.8) * 14
				strand.BackgroundTransparency = 1 - alpha
			end
		end)
		addParticles(12, function(i)
			local b =
				soft(frontLayer, 0, 0, 6 + (i % 3) * 3, 6 + (i % 3) * 3, Color3.fromHex("#E6FAFF"), 0.75)
			Ui.stroke(Color3.fromHex("#FFFFFF"), 1).Parent = b
			return { frame = b, seed = i / 12, speed = 0.45 + (i % 3) * 0.12, spanX = 120, spanY = 150 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position =
				UDim2.fromOffset(math.sin(i * 1.7 + t * 1.5) * p.spanX * 0.45, 40 - life * p.spanY)
			p.frame.BackgroundTransparency = 1 - alpha * (1 - life) * 0.3
			local stroke = p.frame:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Transparency = 1 - alpha * (1 - life)
			end
		end)
	elseif mascotId == "Axolotl" then
		-- No wings: swims through shimmering water ripples, pink bubble rings and sparkles.
		local ripples = {
			makeRing(backLayer, Color3.fromHex("#BFF4FF"), 2, 1),
			makeRing(backLayer, Color3.fromHex("#5CE1E6"), 2, 1),
		}
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.6 + 0.45 * alpha
			for i, r in ripples do
				local age = (t * 0.7 + (i - 1) * 0.5) % 1
				r.frame.Visible = true
				r.frame.Size = UDim2.fromOffset(60 + age * 120, 26 + age * 40)
				r.stroke.Transparency = 1 - alpha * (1 - age) * 0.8
			end
		end)
		addParticles(14, function(i)
			local sparkle = i % 3 == 0
			local f = soft(
				frontLayer,
				0,
				0,
				if sparkle then 4 else 10,
				if sparkle then 4 else 10,
				Color3.fromHex(if sparkle then "#FFFFFF" else "#F2B8C6"),
				if sparkle then 0 else 1
			)
			if not sparkle then
				Ui.stroke(Color3.fromHex("#F27BA0"), 2).Parent = f
			end
			return { frame = f, seed = i / 14, speed = 0.5 + (i % 4) * 0.1, spanX = 130, spanY = 140 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position =
				UDim2.fromOffset(math.sin(i * 2.3 + t * 1.2) * p.spanX * 0.45, 36 - life * p.spanY)
			local stroke = p.frame:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Transparency = 1 - alpha * (1 - life)
			else
				p.frame.BackgroundTransparency = 1 - alpha * (0.5 + 0.5 * math.sin(t * 8 + i))
			end
		end)
	elseif mascotId == "Bumblebee" then
		-- No wings: rapid wing-blur shimmer, dripping golden honey and honeycomb sparkles.
		-- Delicate wing blur: per side, a fore and hind glassy oval plus two faint echoes at the stroke
		-- extremes, so the eye reads a fast flutter arc rather than a solid shape.
		local blurs = {}
		for _, side in { -1, 1 } do
			for k = 1, 4 do
				local fore = k <= 2
				local hinge = Screen.frame(backLayer, {
					Position = UDim2.fromOffset(side * 3, if fore then -14 else -9),
					Size = UDim2.fromOffset(1, 1),
				})
				local w, h = if fore then 26 else 18, if fore then 13 else 10
				local blade = soft(hinge, side * w / 2, -h / 3, w, h, Color3.fromHex("#E8F7FF"), 1)
				Ui.make("UIGradient", {
					Color = ColorSequence.new(Color3.fromHex("#FFFFFF"), Color3.fromHex("#BFE6FF")),
					Transparency = NumberSequence.new(0.15, 0.75),
					Rotation = if side > 0 then 0 else 180,
					Parent = blade,
				})
				table.insert(
					blurs,
					{ hinge = hinge, blade = blade, side = side, echo = k % 2 == 0, fore = fore }
				)
			end
		end
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 1
			for _, b in blurs do
				local stroke = math.sin(t * 46 + (if b.fore then 0 else 0.7))
				local angle = if b.echo then (if b.fore then 34 else -14) else 10 + stroke * 22
				b.hinge.Rotation = b.side * -angle
				b.blade.BackgroundTransparency = 1 - alpha * (if b.echo then 0.18 else 0.55)
			end
		end)
		addParticles(14, function(i)
			local comb = i % 2 == 0
			local f
			if comb then
				f = Art.box(frontLayer, 0, 0, 8, 8, Color3.fromHex("#FFE36E"))
				f.BackgroundTransparency = 1
				Ui.stroke(Color3.fromHex("#F2B134"), 1.5).Parent = f
				f.Rotation = 45
			else
				f = soft(frontLayer, 0, 0, 6, 9, Color3.fromHex("#F2B134"), 0)
				Ui.make("UIGradient", {
					Rotation = 90,
					Color = ColorSequence.new(Color3.fromHex("#FFE36E"), Color3.fromHex("#D98E04")),
					Parent = f,
				})
			end
			return { frame = f, seed = i / 14, speed = 0.55, spanX = 120, spanY = 110 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			local stroke = p.frame:FindFirstChildOfClass("UIStroke")
			if stroke then
				-- Honeycomb sparkles twinkle in a loose ring.
				local angle = i * 0.9 + t * 0.8
				p.frame.Position = UDim2.fromOffset(math.cos(angle) * 60, math.sin(angle) * 40)
				stroke.Transparency = 1 - alpha * (0.4 + 0.6 * math.sin(t * 5 + i))
			else
				-- Honey drips fall from beneath, stretching as they go.
				p.frame.Position = UDim2.fromOffset(((i % 5) - 2) * 9, 20 + life * p.spanY)
				p.frame.Size = UDim2.fromOffset(6, 8 + life * 6)
				p.frame.BackgroundTransparency = 1 - alpha * (1 - life)
			end
		end)
	elseif mascotId == "Owl" then
		-- No wings: silent moonlit feather drift, glowing golden eyes and nocturnal wind rings.
		local moon = soft(backLayer, 0, -6, 96, 96, Color3.fromHex("#F4E7A1"), 0.75)
		local eyes = {
			soft(frontLayer, -7, -7, 12, 12, Color3.fromHex("#FFD15A"), 0.6),
			soft(frontLayer, 6, -7, 12, 12, Color3.fromHex("#FFD15A"), 0.6),
		}
		local winds = {
			makeRing(backLayer, Color3.fromHex("#C9D6F2"), 2, 1),
			makeRing(backLayer, Color3.fromHex("#9FB7FF"), 2, 1),
		}
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.6 + 0.45 * alpha
			moon.BackgroundTransparency = 1 - alpha * 0.3
			for _, eye in eyes do
				eye.BackgroundTransparency = 1 - alpha * (0.3 + 0.25 * math.sin(t * 2.5))
			end
			for i, r in winds do
				local age = (t * 0.55 + (i - 1) * 0.5) % 1
				r.frame.Visible = true
				r.frame.Size = UDim2.fromOffset(70 + age * 150, 28 + age * 40)
				r.frame.Rotation = -8
				r.stroke.Transparency = 1 - alpha * (1 - age) * 0.7
			end
		end)
		addParticles(9, function(i)
			local f =
				soft(frontLayer, 0, 0, 5, 16, Color3.fromHex(if i % 2 == 0 then "#E9D9B8" else "#8A6440"), 0)
			Ui.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 0.6), Parent = f })
			return { frame = f, seed = i / 9, speed = 0.25, spanX = 150, spanY = 120 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			p.frame.Position =
				UDim2.fromOffset(-75 + (i * 37) % 150 + math.sin(t * 1.4 + i) * 16, -60 + life * p.spanY)
			p.frame.Rotation = math.sin(t * 1.4 + i) * 50
			p.frame.BackgroundTransparency = 1 - alpha * math.sin(life * math.pi)
		end)
	else
		-- Rarity-scaled themed climb spectacles for every other mascot (CLOUD NINE / KITE / TREETOP / GROUNDED).
		local ringCount = if rank >= 4 then 2 else 1
		local rings = {}
		for i = 1, ringCount do
			rings[i] = makeRing(backLayer, trail[(i - 1) % #trail + 1], if rank >= 4 then 3 else 2, 1)
		end
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.6 + 0.45 * alpha
			for i, r in rings do
				local age = (t * (0.65 + rank * 0.08) + (i - 1) * 0.45) % 1
				local sz = 46 + age * (70 + rank * 18)
				r.frame.Visible = true
				r.frame.Size = UDim2.fromOffset(sz, sz * 0.56)
				r.stroke.Transparency = 1 - alpha * (1 - age) * (0.55 + rank * 0.06)
			end
		end)

		local particleCount = 6 + rank * 2
		local isBubble = def.motif == "bubbles" or def.motif == "drops"
		local isLine = def.motif == "wind" or def.motif == "ripples"
		addParticles(particleCount, function(i)
			local w = if isLine then 4 else 4 + (i % 3) * 2
			local h = if isLine then 18 + (i % 3) * 8 else w
			local f = Art.box(frontLayer, 0, 0, w, h, trail[i % #trail + 1])
			Ui.make("UICorner", { CornerRadius = UDim.new(if isBubble then 0.5 else 0.3, 0), Parent = f })
			return {
				frame = f,
				seed = i * 0.27,
				speed = 0.6 + (i % 4) * 0.16,
				spanX = 50 + rank * 10,
				spanY = 80 + rank * 10,
			}
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			local x = math.sin(i * 1.9 + t * 2.2) * p.spanX * 0.55
			local y = 24 - life * p.spanY
			p.frame.Position = UDim2.fromOffset(x, y)
			p.frame.Rotation = if isLine then 0 else (t * 80 + i * 24)
			p.frame.BackgroundTransparency = 1 - alpha * (1 - life) * 0.88
		end)
	end

	return {
		ownsSky = rank >= 4,
		update = function(_dt: number, t: number, climbAlpha: number)
			local active = climbAlpha > 0.02 and not Screen.reduceMotion
			backLayer.Visible = active
			frontLayer.Visible = active
			if not active then
				return
			end
			for _, fn in updaters do
				fn(t, climbAlpha)
			end
		end,
		destroy = function()
			backLayer:Destroy()
			frontLayer:Destroy()
		end,
	}
end

return MascotSpectacle
