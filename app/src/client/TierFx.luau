--!strict

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Screen = require(script.Parent.Screen)
local Ui = require(script.Parent.Ui)

local TAU = 2 * math.pi
local PIXELS = 57
local RINGS = 3
local CENTER = Vector2.new(0.5, 0.5)
local WHITE = Color3.fromHex("#FFF6ED")
local RED = Color3.fromHex("#FF435C")
local GOLD = Color3.fromHex("#FFCE58")
local AMBER = Color3.fromHex("#F59238")
local DARK = Color3.fromHex("#09091D")
local PRISM = { GOLD, Color3.fromHex("#FF85D5"), Color3.fromHex("#71E9FF") }

type Draw = (Vector2, Vector2, Color3, number, number?) -> ()
type Render = (Draw, number, Vector2, Vector2) -> ()
type Sequence = { duration: number, climax: number, render: Render, prismatic: boolean? }
type Options = {
	origin: () -> Vector2,
	current: () -> boolean,
	climax: () -> (),
	title: ((number, number) -> ())?,
	secondsAvailable: number?,
	compact: boolean?,
}

local function easeOut(progress: number): number
	return 1 - (1 - progress) ^ 3
end

local function unit(angle: number): Vector2
	return Vector2.new(math.cos(angle), math.sin(angle))
end

local function ray(origin: Vector2, direction: Vector2, reach: Vector2, age: number): Vector2
	return origin + direction * reach * age
end

local function jetStream(draw: Draw, t: number, origin: Vector2, size: Vector2)
	local width, height = size.X * 0.50, size.Y * 0.46
	local strength = math.min(1, t * 9) * math.clamp((1.2 - t) / 0.34, 0, 1)
	for i = 1, 21 do
		local age = (t * (1.7 + i % 4 * 0.18) + i * 0.37) % 1
		local x = origin.X + (age - 0.5) * width
		local y = origin.Y + (i - 11) / 21 * height
		draw(
			Vector2.new(x, y),
			Vector2.new(width * (0.16 + i % 4 * 0.038), 5 + i % 4 * 2),
			if i % 3 == 0 then RED else WHITE,
			math.sin(age * math.pi) * strength * 0.94
		)
	end

	local age = math.clamp((t - 0.24) / 0.96, 0, 1)
	for i = 1, 12 do
		local spread = (i - 6.5) / 6
		local x = width * (0.1 + i % 4 * 0.04 + easeOut(age) * 0.65)
		local y = spread * height * (0.09 + 0.41 * easeOut(age))
		draw(
			origin + Vector2.new(x, y),
			Vector2.new(width * (0.08 + i % 4 * 0.025), 6 + i % 3 * 2),
			if i % 2 == 0 then RED else WHITE,
			strength * math.min(1, age * 13),
			spread * 10
		)
	end
end

local function skyHigh(draw: Draw, t: number, origin: Vector2, size: Vector2)
	local width, height = size.X * 0.49, size.Y * 0.5
	local baseline = origin.Y + height * 0.42
	for i = 1, 8 do
		local age = math.clamp((t - (i % 4) * 0.065) / 1.33, 0, 1)
		local x = origin.X + (i - 4.5) / 8 * width
		local length = height * (0.24 + i % 4 * 0.08)
		local y = baseline - height * 0.71 * easeOut(age)
		local opacity = math.sin(age * math.pi) ^ 0.7
		draw(Vector2.new(x, y), Vector2.new(14 + i % 3 * 5, length), GOLD, opacity * 0.62)
		draw(Vector2.new(x, y), Vector2.new(4 + i % 3 * 2, length * 0.92), WHITE, opacity)
	end
	for i = 1, 24 do
		local age = math.clamp((t - (i % 12) * 0.036) / 1.19, 0, 1)
		local angle = age * TAU * 0.79 + (i % 2) * math.pi + (i % 12) * 0.23
		local x = math.cos(angle) * width * (0.29 + 0.19 * age)
		local y = baseline - height * age + math.sin(angle) * 28
		local color = if i % 3 == 0 then WHITE elseif i % 3 == 1 then GOLD else AMBER
		draw(
			Vector2.new(origin.X + x, y),
			Vector2.new(8 + i % 4 * 5, 6 + i % 3 * 3),
			color,
			math.sin(age * math.pi)
		)
	end
end

local TRUE_CLIMAX = 0.85
local TRUE_DURATION = 3
local FEATHER_STEPS = { Vector2.new(-9, 7), Vector2.new(-3, 1), Vector2.new(3, -5), Vector2.new(8, -11) }

local function trueNoillirk(draw: Draw, t: number, origin: Vector2, size: Vector2)
	local reach = size * Vector2.new(0.33, 0.32)
	if t < TRUE_CLIMAX then
		for i = 1, 24 do
			local age = math.clamp((t - i % 6 * 0.021) / (TRUE_CLIMAX - 0.12), 0, 1)
			local angle = i / 24 * TAU - age * 1.65
			local direction = unit(angle)
			local point = ray(origin, direction, reach, (0.62 + i % 4 * 0.13) * (1 - age ^ 2))
			local rotated = direction * reach
			draw(
				point,
				Vector2.new(11 + (i % 4) * 6, 7 + i % 3 * 2),
				PRISM[i % 3 + 1],
				math.min(1, age * 7) * (1 - age * 0.25),
				math.deg(math.atan2(rotated.Y, rotated.X))
			)
		end
		local power = (t / TRUE_CLIMAX) ^ 2
		draw(origin, Vector2.new(12 + 80 * power, 8 + 9 * power), PRISM[3], power * 0.85)
		draw(origin, Vector2.new(8 + 10 * power, 12 + 70 * power), WHITE, power * 0.95)
		draw(origin, Vector2.one * (14 + 29 * power), GOLD, power)
		return
	end

	local elapsed = t - TRUE_CLIMAX
	local bloom = 0.26 + 0.74 * easeOut(math.clamp(elapsed / 0.77, 0, 1))
	local strength = math.clamp((TRUE_DURATION - t) / 0.98, 0, 1)
	local rayWidth = math.clamp(size.Y / 62, 6, 12)
	for i = 1, 12 do
		local direction = unit((i - 0.48) / 12 * TAU)
		local step = direction * reach
		local angle = math.deg(math.atan2(step.Y, step.X))
		for j = 1, 3 do
			local distance = (0.27 + j * 0.21 + i % 3 * 0.037) * bloom
			local length = math.max(12, step.Magnitude * (0.21 - j * 0.036) * bloom)
			draw(
				ray(origin, direction, reach, distance),
				Vector2.new(length, math.max(6, rayWidth - j + 1)),
				if j == 1 and i % 2 == 0 then WHITE else PRISM[(i + j - 1) % 3 + 1],
				strength * (1 - j * 0.07),
				angle
			)
		end
	end

	local drift = math.clamp(elapsed / 1.94, 0, 1)
	local opacity = math.min(1, elapsed * 13) * strength
	local sparkleScale = math.clamp(size.Y / 620, 0.7, 1.3)
	for i = 1, 3 do
		local direction = unit((i - 1) / 3 * TAU - 1.16)
		local star = ray(origin, direction, reach, 0.21 + 0.8 * easeOut(drift))
		draw(star, Vector2.new(8, 42) * sparkleScale, WHITE, opacity)
		draw(star, Vector2.new(36, 8) * sparkleScale, PRISM[i], opacity)
		local feather = ray(origin, -direction, reach, 0.15 + 0.69 * easeOut(drift))
			+ Vector2.new(0, 35 * drift ^ 2)
		for j, offset in FEATHER_STEPS do
			draw(
				feather + offset * sparkleScale,
				Vector2.new(if j == 4 then 10 else 20, 7) * sparkleScale,
				if j == 4 then WHITE else PRISM[i],
				opacity
			)
		end
	end
end

local SEQUENCES: { [string]: Sequence } = {
	["Jet Stream"] = { duration = 1.2, climax = 0.24, render = jetStream },
	["Sky High"] = { duration = 1.6, climax = 0.36, render = skyHigh },
	["True Noillirk"] = {
		duration = TRUE_DURATION,
		climax = TRUE_CLIMAX,
		render = trueNoillirk,
		prismatic = true,
	},
}

type Ring = { frame: Frame, edge: UIStroke }
type Pool = {
	host: Frame,
	field: Frame,
	vignette: { Frame },
	pixels: { Frame },
	rings: { Ring },
	title: Frame,
	titleScale: UIScale,
	headline: TextLabel,
	points: TextLabel,
}
local pool: Pool? = nil
local stopActive: (() -> ())? = nil
-- Room IDs and round numbers come from the server. One watermark per run also covers Endless.
local playedRound: { [number]: number } = {}

local function getPool(host: Frame): Pool
	if pool and pool.host == host then
		return pool
	end

	host.Name = "TierFx"
	host.Interactable = false
	local vignette: { Frame } = {}
	for i = 1, 2 do
		local shade = Screen.frame(host, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = DARK })
		Ui.make("UIGradient", {
			Rotation = (i - 1) * 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.24, 0.4),
				NumberSequenceKeypoint.new(0.5, 0.94),
				NumberSequenceKeypoint.new(0.76, 0.4),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Parent = shade,
		})
		vignette[i] = shade
	end
	local field = Screen.frame(host, { Name = "Effects", ClipsDescendants = true, ZIndex = 2 })
	local pixels: { Frame } = table.create(PIXELS)
	for i = 1, PIXELS do
		pixels[i] = Screen.frame(field, { AnchorPoint = CENTER, Visible = false, ZIndex = 2 })
	end
	local rings: { Ring } = table.create(RINGS)
	for i = 1, RINGS do
		local frame = Screen.frame(field, { AnchorPoint = CENTER, Visible = false })
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = frame })
		local edge = Ui.stroke(PRISM[i], 6 - i) :: UIStroke
		edge.Parent = frame
		rings[i] = { frame = frame, edge = edge }
	end

	-- The reward overlay owns the headline and can play without a Reveal title callback.
	local title = Screen.frame(field, {
		Name = "RewardTitle",
		AnchorPoint = CENTER,
		Position = UDim2.fromScale(0.5, 0.49),
		Size = UDim2.fromScale(0.9, 0.29),
		Visible = false,
		ZIndex = 3,
	})
	local titleScale: UIScale = Ui.make("UIScale", { Parent = title })
	local headline = Screen.label(title, "TRUE NOILLIRK", {
		Size = UDim2.fromScale(1, 0.63),
		Font = Theme.Title,
		MaxTextSize = 96,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = DARK,
	})
	local points = Screen.label(title, "+200", {
		Position = UDim2.fromScale(0, 0.56),
		Size = UDim2.fromScale(1, 0.44),
		Font = Theme.Title,
		MaxTextSize = 68,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = DARK,
	})
	local colors = ColorSequence.new({
		ColorSequenceKeypoint.new(0, PRISM[1]),
		ColorSequenceKeypoint.new(0.23, WHITE),
		ColorSequenceKeypoint.new(0.59, PRISM[2]),
		ColorSequenceKeypoint.new(1, PRISM[3]),
	})
	Ui.make("UIGradient", { Color = colors, Parent = headline })
	Ui.make("UIGradient", { Color = colors, Rotation = 16, Parent = points })

	local created = {
		host = host,
		field = field,
		vignette = vignette,
		pixels = pixels,
		rings = rings,
		title = title,
		titleScale = titleScale,
		headline = headline,
		points = points,
	}
	pool = created
	return created
end

local function showTitle(sprites: Pool, opacity: number, scale: number)
	sprites.title.Visible = opacity > 0
	sprites.titleScale.Scale = scale
	sprites.headline.TextTransparency, sprites.points.TextTransparency = 1 - opacity, 1 - opacity
	sprites.headline.TextStrokeTransparency = 1 - 0.89 * opacity
	sprites.points.TextStrokeTransparency = 1 - 0.89 * opacity
end

local function showVignette(sprites: Pool, opacity: number)
	for _, shade in sprites.vignette do
		shade.BackgroundTransparency = 1 - opacity
	end
end

local function showRings(sprites: Pool, t: number, origin: Vector2, size: Vector2)
	for i, ring in sprites.rings do
		local age = (t - TRUE_CLIMAX - (i - 1) * 0.15) / (1.39 + i * 0.1)
		ring.frame.Visible = age > 0 and age < 1
		if ring.frame.Visible then
			local span = (0.09 + 0.59 * easeOut(age)) * (1 - (i - 1) * 0.16)
			ring.frame.Position = UDim2.fromOffset(origin.X, origin.Y)
			ring.frame.Size = UDim2.fromOffset(size.X * span, size.Y * span)
			ring.edge.Transparency = 1 - math.min(1, age * 20) * (1 - age) ^ 0.68
		end
	end
end

local TierFx = {}

function TierFx.duration(tier: string): number?
	local sequence = SEQUENCES[tier]
	return if sequence then sequence.duration else nil
end

function TierFx.play(host: Frame, tier: string, room: number, round: number, options: Options): boolean
	local sequence = SEQUENCES[tier]
	if not sequence or round <= (playedRound[room] or 0) then
		return false
	end
	playedRound[room] = round
	if stopActive then
		stopActive()
	end

	local duration = math.max(0, math.min(sequence.duration, options.secondsAvailable or sequence.duration))
	local static = Screen.reduceMotion or duration < 0.8
	if duration <= 0 or (static and not sequence.prismatic) then
		options.climax()
		return true
	end

	local sprites = getPool(host)
	local used = 0
	local function draw(position: Vector2, size: Vector2, color: Color3, opacity: number, rotation: number?)
		if opacity <= 0.01 or used >= PIXELS then
			return
		end
		used += 1
		local pixel = sprites.pixels[used]
		pixel.Position = UDim2.fromOffset(math.round(position.X), math.round(position.Y))
		pixel.Size = UDim2.fromOffset(size.X, size.Y)
		pixel.BackgroundColor3 = color
		pixel.BackgroundTransparency = 1 - opacity
		pixel.Rotation = rotation or 0
		pixel.Visible = true
	end

	local start = os.clock()
	local staticUntil = start + math.min(1.35, duration)
	local revealed = false
	local connection: RBXScriptConnection? = nil
	local compact = options.compact == true
	local title = if compact then nil else options.title
	local function climax()
		if not revealed then
			revealed = true
			options.climax()
		end
	end
	local function stop()
		if connection then
			connection:Disconnect()
		end
		stopActive = nil
		if host.Parent then
			host.Visible = false
		end
		for i = 1, used do
			sprites.pixels[i].Visible = false
		end
		for _, ring in sprites.rings do
			ring.frame.Visible = false
		end
		if title and options.current() then
			title(1, 1)
		end
	end

	if title and sequence.prismatic then
		title(1, 0)
	end
	host.BackgroundTransparency = 1
	host.Visible = true
	stopActive = stop
	local function update()
		if not options.current() then
			stop()
			return
		end
		local now = os.clock()
		local t = (now - start) * sequence.duration / duration
		if not static and Screen.reduceMotion then
			static = true
			staticUntil = math.min(start + duration, now + 1.35)
		end
		if (static and (not sequence.prismatic or now >= staticUntil)) or t >= sequence.duration then
			climax()
			stop()
			return
		end

		local topLeft, bottomRight = GuiService:GetGuiInset()
		local available = host.AbsoluteSize - topLeft - bottomRight
		local size = Vector2.new(math.max(0, available.X), math.max(0, available.Y))
		local position = topLeft
		local pivot = options.origin() - host.AbsolutePosition
		if compact then
			size = Vector2.new(math.min(size.X, 440), math.min(size.Y, 300))
			position = Vector2.new(
				math.clamp(pivot.X - size.X / 2, topLeft.X, topLeft.X + math.max(0, available.X - size.X)),
				math.clamp(pivot.Y - size.Y / 2, topLeft.Y, topLeft.Y + math.max(0, available.Y - size.Y))
			)
		end
		sprites.field.Position = UDim2.fromOffset(position.X, position.Y)
		sprites.field.Size = UDim2.fromOffset(size.X, size.Y)
		local origin = pivot - position

		local previous = used
		used = 0
		if static then
			climax()
			showVignette(sprites, if compact then 0 else 0.62)
			showTitle(sprites, if compact then 0 else 1, 1)
			local pose = if compact then TRUE_CLIMAX + 0.38 else 0
			showRings(sprites, pose, origin, size)
			if compact and size.X > 0 and size.Y > 0 then
				sequence.render(draw, pose, origin, size)
			end
		else
			if t >= sequence.climax then
				climax()
			end
			if sequence.prismatic then
				local darken = easeOut(math.clamp(t / TRUE_CLIMAX, 0, 1))
				local fade = math.clamp((TRUE_DURATION - t) / 0.98, 0, 1)
				showVignette(sprites, if compact then 0 else 0.72 * darken * fade)
				showRings(sprites, t, origin, size)
				local progress = math.clamp((t - TRUE_CLIMAX) / 0.42, 0, 1)
				local scale = 0.63 + 0.37 * easeOut(progress) + math.sin(progress * math.pi) * 0.15
				showTitle(sprites, if compact then 0 else math.min(1, progress * 3) * fade, scale)
				if title then
					title(1, 1 - math.clamp((TRUE_DURATION - t) / 0.4, 0, 1))
				end
			else
				showVignette(sprites, 0)
				showTitle(sprites, 0, 1)
			end
			if size.X > 0 and size.Y > 0 then
				sequence.render(draw, t, origin, size)
			end
		end
		for i = used + 1, previous do
			sprites.pixels[i].Visible = false
		end
	end
	connection = RunService.PreRender:Connect(update)
	update()
	return true
end

return TierFx
