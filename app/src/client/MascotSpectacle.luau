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
	update: (dt: number, t: number, climbAlpha: number) -> (),
	destroy: () -> (),
}

local function makePlume(
	parent: Instance,
	x: number,
	y: number,
	side: number,
	layers: { { w: number, h: number, dx: number, dy: number, color: Color3, alpha: number? } }
): Frame
	local pivot = Screen.frame(parent, {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(1, 1),
	})
	for _, seg in layers do
		local f =
			Art.box(pivot, if side > 0 then seg.dx else -seg.dx - seg.w, seg.dy, seg.w, seg.h, seg.color)
		f.BackgroundTransparency = seg.alpha or 0
	end
	return pivot
end

local function makeRing(
	parent: Instance,
	color: Color3,
	thickness: number,
	z: number
): { frame: Frame, stroke: UIStroke }
	local ring = Screen.frame(parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(0, 0),
		Visible = false,
		ZIndex = z,
	})
	Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = ring })
	local stroke = Ui.stroke(color, thickness) :: UIStroke
	stroke.Parent = ring
	return { frame = ring, stroke = stroke }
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
		-- Massive multi-layered fire wings spreading wide across the sky + rising embers.
		local wingSpec = {
			{ w = 195, h = 24, dx = 12, dy = -48, color = Color3.fromHex("#C92B2B"), alpha = 0.08 },
			{ w = 165, h = 26, dx = 10, dy = -26, color = Color3.fromHex("#D8352A"), alpha = 0.05 },
			{ w = 140, h = 24, dx = 14, dy = -4, color = Color3.fromHex("#F06A2A"), alpha = 0.06 },
			{ w = 115, h = 20, dx = 18, dy = 18, color = Color3.fromHex("#FF4D8D"), alpha = 0.14 },
			{ w = 148, h = 20, dx = 8, dy = -38, color = Color3.fromHex("#FF8A3C"), alpha = 0.04 },
			{ w = 120, h = 22, dx = 8, dy = -16, color = Color3.fromHex("#FFD15A"), alpha = 0.02 },
			{ w = 85, h = 18, dx = 6, dy = -26, color = Color3.fromHex("#FFF6C2"), alpha = 0.05 },
			{ w = 52, h = 14, dx = 4, dy = -10, color = Color3.fromHex("#FFFFFF"), alpha = 0.1 },
		}
		local leftUpper = makePlume(backLayer, -8, -4, -1, wingSpec)
		local rightUpper = makePlume(backLayer, 8, -4, 1, wingSpec)
		local flareSpec = {
			{ w = 110, h = 14, dx = 22, dy = 12, color = Color3.fromHex("#FF8A3C"), alpha = 0.15 },
			{ w = 80, h = 12, dx = 16, dy = 28, color = Color3.fromHex("#D8352A"), alpha = 0.2 },
			{ w = 64, h = 10, dx = 12, dy = -56, color = Color3.fromHex("#FFD15A"), alpha = 0.12 },
		}
		local leftLower = makePlume(backLayer, -8, 2, -1, flareSpec)
		local rightLower = makePlume(backLayer, 8, 2, 1, flareSpec)
		local flameCore = Art.box(backLayer, -22, -22, 44, 44, Color3.fromHex("#FFD15A"))
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = flameCore })
		flameCore.BackgroundTransparency = 0.55

		table.insert(updaters, function(t, alpha)
			local flap = math.sin(t * 2.5) * 16 - 14
			leftUpper.Rotation = flap
			rightUpper.Rotation = -flap
			leftLower.Rotation = flap * 0.75 - 18
			rightLower.Rotation = -leftLower.Rotation
			local pulse = 1 + 0.08 * math.sin(t * 6)
			backScale.Scale = (0.45 + 0.65 * alpha) * pulse
			flameCore.BackgroundTransparency = 1 - alpha * (0.45 + 0.18 * math.sin(t * 9))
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
		Ui.stroke(Color3.fromHex("#FFD15A"), 5).Parent = innerRing

		local lensedArcs = {
			makeRing(backLayer, Color3.fromHex("#FFE799"), 3, 1),
			makeRing(backLayer, Color3.fromHex("#7D4DFF"), 2, 1),
		}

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
			local angle = t * (1.8 + (i % 3) * 0.5) + i * 0.7
			local radius = 56 + (i % 5) * 18
			p.frame.Position = UDim2.fromOffset(math.cos(angle) * radius, math.sin(angle) * radius * 0.45)
			p.frame.BackgroundTransparency = 1 - alpha * (0.6 + 0.35 * math.sin(t * 5 + i))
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
	elseif mascotId == "BoneDragon" then
		-- Skeletal wing sweeps + rising spectral blue flames.
		local boneWingSpec = {
			{ w = 148, h = 10, dx = 14, dy = -34, color = Color3.fromHex("#EDE6D3") },
			{ w = 112, h = 8, dx = 12, dy = -18, color = Color3.fromHex("#A79F8A") },
			{ w = 88, h = 8, dx = 16, dy = -2, color = Color3.fromHex("#4DE8FF"), alpha = 0.32 },
			{ w = 130, h = 6, dx = 18, dy = -26, color = Color3.fromHex("#9CF6FF"), alpha = 0.4 },
		}
		local leftWing = makePlume(backLayer, -10, -8, -1, boneWingSpec)
		local rightWing = makePlume(backLayer, 10, -8, 1, boneWingSpec)
		local aura = makeRing(backLayer, Color3.fromHex("#4DE8FF"), 3, 1)

		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.55 + 0.55 * alpha
			local sweep = math.sin(t * 3.1) * 26 - 10
			leftWing.Rotation = sweep
			rightWing.Rotation = -sweep
			local ringAge = (t * 0.85) % 1
			aura.frame.Visible = true
			local sz = 75 + ringAge * 130
			aura.frame.Size = UDim2.fromOffset(sz, sz * 0.6)
			aura.stroke.Transparency = 1 - alpha * (1 - ringAge) * 0.75
		end)

		local flameColors = {
			Color3.fromHex("#4DE8FF"),
			Color3.fromHex("#9CF6FF"),
			Color3.fromHex("#2B7CFF"),
			Color3.fromHex("#E0FBFF"),
		}
		addParticles(18, function(i)
			local w = 5 + (i % 3) * 3
			local h = 10 + (i % 4) * 5
			local f = Art.box(frontLayer, 0, 0, w, h, flameColors[i % #flameColors + 1])
			Ui.corner(3).Parent = f
			return { frame = f, seed = i * 0.29, speed = 0.8 + (i % 3) * 0.22, spanX = 95, spanY = 125 }
		end, function(p, i, t, alpha)
			local life = (t * p.speed + p.seed) % 1
			local x = ((i % 9) - 4) * 22 + math.sin(t * 5 + i) * 8
			local y = 32 - life * p.spanY
			p.frame.Position = UDim2.fromOffset(x, y)
			p.frame.BackgroundTransparency = 1 - alpha * (1 - life) * 0.9
		end)
	elseif mascotId == "MoonFisher" then
		-- Glowing crescent halo + expanding starlight rings + twinkling constellation stars.
		local moonHalo = Screen.frame(backLayer, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(124, 124),
			BackgroundColor3 = Color3.fromHex("#F4E7A1"),
			BackgroundTransparency = 0.68,
		})
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = moonHalo })
		local rings = {
			makeRing(backLayer, Color3.fromHex("#F4E7A1"), 3, 1),
			makeRing(backLayer, Color3.fromHex("#9FB7FF"), 2, 1),
		}
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.6 + 0.5 * alpha
			moonHalo.BackgroundTransparency = 1 - alpha * (0.28 + 0.1 * math.sin(t * 3))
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
	elseif mascotId == "Albatross" then
		-- Supersonic slipstream cones + twin Mach shockwave rings.
		local wingStream = {
			{ w = 135, h = 6, dx = 16, dy = -12, color = Color3.fromHex("#FFFFFF"), alpha = 0.2 },
			{ w = 110, h = 5, dx = 20, dy = 4, color = Color3.fromHex("#9FD8FF"), alpha = 0.25 },
		}
		local leftJet = makePlume(backLayer, -8, -4, -1, wingStream)
		local rightJet = makePlume(backLayer, 8, -4, 1, wingStream)
		local mach = {
			makeRing(backLayer, Color3.fromHex("#FFFFFF"), 3, 1),
			makeRing(backLayer, Color3.fromHex("#9FD8FF"), 2, 1),
		}
		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.6 + 0.5 * alpha
			leftJet.Rotation = math.sin(t * 2.8) * 10 - 6
			rightJet.Rotation = -leftJet.Rotation
			for i, r in mach do
				local age = (t * 0.9 + (i - 1) * 0.45) % 1
				local sz = 68 + age * 150
				r.frame.Visible = true
				r.frame.Size = UDim2.fromOffset(sz, sz * 0.45)
				r.stroke.Transparency = 1 - alpha * (1 - age) * 0.88
			end
		end)
	else
		-- Rarity-scaled themed climb spectacles for every other mascot (Epic / Rare / Uncommon / Common).
		local ringCount = if rank >= 4 then 2 else 1
		local rings = {}
		for i = 1, ringCount do
			rings[i] = makeRing(backLayer, trail[(i - 1) % #trail + 1], if rank >= 4 then 3 else 2, 1)
		end
		-- Epic & Rare mascots get themed wing/aura plumes behind them.
		local leftPlume: Frame? = nil
		local rightPlume: Frame? = nil
		if rank >= 3 then
			local span = 44 + rank * 14
			local plumeSpec = {
				{ w = span, h = 10 + rank * 2, dx = 10, dy = -12, color = trail[1], alpha = 0.28 },
				{
					w = math.round(span * 0.72),
					h = 8 + rank,
					dx = 14,
					dy = 6,
					color = trail[2] or def.color,
					alpha = 0.35,
				},
			}
			leftPlume = makePlume(backLayer, -6, 0, -1, plumeSpec)
			rightPlume = makePlume(backLayer, 6, 0, 1, plumeSpec)
		end

		table.insert(updaters, function(t, alpha)
			backScale.Scale = 0.6 + 0.45 * alpha
			if leftPlume and rightPlume then
				local sway = math.sin(t * (3 + rank * 0.4)) * (10 + rank * 3)
				leftPlume.Rotation = sway
				rightPlume.Rotation = -sway
			end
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
			if isBubble then
				Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = f })
			end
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
