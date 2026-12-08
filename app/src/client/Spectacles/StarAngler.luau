--!strict
local Kit = require(script.Parent.Kit)
local Pixel = require(script.Parent.Parent.Mascots.Pixel)
local Screen = require(script.Parent.Parent.Screen)

local gold = Color3.fromHex("#FDE68A")
local cream = Color3.fromHex("#FFF8D5")
local cyan = Color3.fromHex("#67E8F9")
local shadow = Color3.fromHex("#344875")
local white = Color3.new(1, 1, 1)
local center = Vector2.new(0.5, 0.5)
local forward = Vector2.new(math.cos(math.rad(19)), math.sin(math.rad(19)))
local sliceWidth, sliceCount = 8, 13
local reach = sliceWidth * sliceCount

local function halfWidth(distance: number): number
	return 3.25 + distance * (2.5 / sliceWidth)
end

local function illumination(delta: Vector2, direction: Vector2, normal: Vector2): number
	local distance, across = delta:Dot(direction), math.abs(delta:Dot(normal))
	return math.clamp(1 - across / halfWidth(math.max(0, distance)), 0, 1)
		* math.clamp(distance / 9, 0, 1)
		* math.clamp(1 - distance / reach, 0, 1) ^ 0.6
end

local function fish(parent: Frame, index: number)
	local scale = ({ 0.61, 0.9, 0.71, 0.53 })[index]
	local model, part = Pixel.rig(parent, "#54B1C7", "#35648C", "#FDE68A", "#A5F3FC", scale, nil, "scanlines")
	model.Name = "AbyssFish"
	local tail = Pixel.hinge(
		part(-13, -5, {
			"l...",
			"bla.",
			".ssa",
			"bs..",
			"s...",
		}),
		-3,
		1
	)
	tail.Name = "FishTail"
	part(-5, -5, {
		"..lll..",
		".lbbbla",
		"bbbblka",
		".sbbbas",
		"..sss..",
	})
	local cells: { Frame } = {}
	for _, child in model:GetDescendants() do
		if child:IsA("Frame") and child:FindFirstChildOfClass("UIGradient") then
			table.insert(cells, child)
		end
	end
	return { model = model, tail = tail, cells = cells, facing = 1, travel = 0 }
end

return function(_kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local lure = Kit.bodyAnchor(ctx.body, "LureTip", ctx.front, Vector2.zero)
	local origin = Kit.bodyAnchor(ctx.body, "LureTip", ctx.back, Vector2.zero)
	local ahead = Kit.bodyAnchor(ctx.body, "LureTip", ctx.back, forward)
	local aheadLeft = Kit.bodyAnchor(ctx.body, "LureTip", ctx.back, Vector2.new(-forward.X, forward.Y))

	local lamp = Screen.frame(ctx.front, { Name = "LureGlow", Size = UDim2.fromOffset(1, 1) })
	local halo: { Frame } = {}
	for i, width in { 3, 7, 11, 17, 11, 7, 3 } do
		halo[i] = Screen.frame(lamp, {
			Name = "LureHalo",
			AnchorPoint = center,
			Position = UDim2.fromOffset(0, (i - 4) * 2),
			Size = UDim2.fromOffset(width, 2),
			BackgroundColor3 = gold:Lerp(cyan, math.abs(i - 4) / 4),
			BackgroundTransparency = 1,
		})
	end
	local core: { Frame } = {}
	for i, size in { Vector2.new(5, 1), Vector2.new(1, 5) } do
		core[i] = Screen.frame(lamp, {
			Name = "LureCore",
			AnchorPoint = center,
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundColor3 = cream,
		})
	end

	local beam = Kit.group(ctx.back, 0, 0)
	beam.Name = "LureBeam"
	beam.AnchorPoint = center
	local cone, dither = {}, {}
	local feather = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.29, 0.43),
		NumberSequenceKeypoint.new(0.50, 0),
		NumberSequenceKeypoint.new(0.71, 0.43),
		NumberSequenceKeypoint.new(1, 1),
	})
	for i = 1, sliceCount do
		local distance = (i - 0.5) * sliceWidth
		local width = halfWidth(distance)
		local tint = gold:Lerp(cyan, (i - 1) / (sliceCount - 1))
		local slice = Screen.frame(beam, {
			Name = "AnglerLightCone",
			AnchorPoint = center,
			Position = UDim2.fromOffset(distance, 0),
			Size = UDim2.fromOffset(sliceWidth, 2 * width),
			BackgroundTransparency = 1,
		})
		Kit.gradient(slice, tint, tint, 90).Transparency = feather
		cone[i] = slice
		dither[i] = Screen.frame(beam, {
			Position = UDim2.fromOffset(distance + i % 3 - 1, width * (i % 2 - 0.5)),
			Size = UDim2.fromOffset(2, 1),
			BackgroundColor3 = tint,
		})
	end
	local stars: { Frame } = {}
	for i = 1, 12 do
		stars[i] = Screen.frame(ctx.back, {
			Name = "LureStar",
			AnchorPoint = center,
			Position = UDim2.fromOffset(-66 + (i - 1) * 17, -36 + (i * 37) % 91),
			Size = UDim2.fromOffset(if i % 3 == 0 then 2 else 1, 1),
			BackgroundColor3 = cyan,
		})
	end
	local school = { fish(ctx.back, 1), fish(ctx.back, 2), fish(ctx.back, 3), fish(ctx.back, 4) }
	for i, sprite in school do
		sprite.travel = 0.07 + i * 0.23
	end
	local age, lastAge = 0, 0
	return {
		frequency = 1.05,
		step = function(dt)
			age += dt
		end,
		visibility = function(visible)
			if not visible then
				age = 0
			end
		end,
		afterBody = function()
			-- Gameplay climbs mirror and pitch Star Angler (the Shop leaves both at their defaults).
			local facing = (if ctx.body then ctx.body:GetAttribute("Facing") else nil) or 1
			local pitch = (if ctx.body then ctx.body:GetAttribute("Pitch") else nil) or 0
			local point, frontPoint = origin(), lure()
			local heading = (if facing < 0 then aheadLeft() else ahead()) - point
			local elapsed = age - lastAge
			if elapsed < 0 or elapsed > 0.5 then
				elapsed = 0
			end
			lastAge = age
			local direction = if heading.Magnitude > 0 then heading.Unit else forward
			local normal = Vector2.new(-direction.Y, direction.X)
			local still = ctx.reduceMotion()
			local charge = 1 - math.exp(-age * 2)
			local light = if still then 0.8 else 0.28 + charge * (0.55 + 0.17 * math.sin(age * 4.8))
			lamp.Position = UDim2.fromOffset(frontPoint.X, frontPoint.Y)
			for i, cell in halo do
				cell.BackgroundTransparency = 1 - light * (0.8 - math.abs(i - 4) * 0.19)
			end
			for _, cell in core do
				cell.BackgroundTransparency = 0.53 * (1 - light)
			end
			beam.Position = UDim2.fromOffset(point.X, point.Y)
			beam.Rotation = math.deg(math.atan2(direction.Y, direction.X))
			beam.Visible = not still
			for i, slice in cone do
				local strength = light * (1 - (i - 0.5) / sliceCount) ^ 1.25
				slice.BackgroundTransparency = 1 - strength * 0.42
				dither[i].BackgroundTransparency = 1 - strength * 0.56
			end
			for _, star in stars do
				local p = Vector2.new(star.Position.X.Offset, star.Position.Y.Offset)
				local lit = if still then 0 else light * illumination(p - point, direction, normal)
				star.BackgroundTransparency = 0.74 - math.min(0.68, lit * 1.2)
				star.BackgroundColor3 = cyan:Lerp(cream, lit)
			end
			for i, sprite in school do
				sprite.model.Visible = not still
				if not still then
					if sprite.facing ~= facing then
						Pixel.mirror(sprite.model)
						sprite.facing = facing
					end
					sprite.travel = (sprite.travel + facing * elapsed * (0.074 + i * 0.012)) % 1
					sprite.model.Rotation = pitch
					local p = Vector2.new(
						math.round(sprite.travel * 214 - 87),
						math.round(-8 + i * 9 + math.sin(age * 1.9 + i) * 5)
					)
					sprite.model.Position = UDim2.fromOffset(p.X, p.Y)
					sprite.tail.Rotation = math.sin(age * 13 + i * 2.4) * 24
					local tint = shadow:Lerp(
						white,
						math.min(1, light * illumination(p - point, direction, normal) * 2)
					)
					for _, cell in sprite.cells do
						cell.BackgroundColor3 = tint
					end
				end
			end
		end,
	}
end
