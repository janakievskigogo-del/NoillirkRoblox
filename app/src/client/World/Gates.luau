--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Art = require(script.Parent.Art)
local Bands = require(script.Parent.Bands)

local PULSE_SECONDS = 0.6
local LABEL_FADE_SECONDS = 0.15
local LABEL_BACKGROUND = 0.18
-- Milestones are spaced at least MIN_GAP track pixels apart, so two lines cover any viewport.
local POOL_SIZE = 2
local MIN_GAP = 560
local CANDIDATES = {
	1500,
	2000,
	2500,
	3000,
	4000,
	5000,
	6000,
	8000,
	10000,
	12500,
	15000,
	20000,
	25000,
	30000,
	40000,
	50000,
	60000,
	75000,
	100000,
}
local RIM, GLOW = Theme.Mint, Theme.Gold
-- A clean horizontal milestone line: two thin rails with a gap for the mascot, plus end ticks.
-- { x scale, y offset, width scale, height }
local STEPS = {
	{ 0, -1, 0.4, 2 },
	{ 0.6, -1, 0.4, 2 },
	{ 0, -5, 0.006, 10 },
	{ 0.994, -5, 0.006, 10 },
}

type Mark = { pixels: number, label: string, run: number, pulse: number, at: number }
type Gate = {
	root: Frame,
	label: TextLabel,
	clear: boolean,
	rim: { Frame },
	glow: { UIStroke },
	sparks: { Frame },
	mark: number,
	progress: number,
}

local function build(track: Frame): Gate
	local root = Screen.frame(track, {
		Name = "MilestoneGate",
		Size = UDim2.fromScale(0.9, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		Visible = false,
	})
	local rim: { Frame } = {}
	local glow: { UIStroke } = {}
	for i, step in STEPS do
		local bar = Art.box(root, 0, 0, 0, step[4], RIM)
		bar.Position = UDim2.new(step[1], 0, 0, step[2])
		bar.Size = UDim2.new(step[3], 0, 0, step[4])
		bar.BackgroundTransparency = 0.38
		bar.Name = "MilestoneLine"
		local stroke = Instance.new("UIStroke")
		stroke.Color, stroke.Thickness, stroke.Transparency = GLOW, 2, 0.76
		stroke.Parent = bar
		rim[i], glow[i] = bar, stroke
	end
	local label = Screen.label(root, "", {
		Name = "Altitude",
		Font = Theme.Title,
		TextColor3 = Theme.Gold,
		MaxTextSize = 13,
		Size = UDim2.fromOffset(78, 17),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 0, -6),
		BackgroundColor3 = Theme.Slate,
		BackgroundTransparency = LABEL_BACKGROUND,
	})
	local sparks: { Frame } = {}
	for i = 1, 8 do
		local spark = Art.box(root, 0, 0, 3 + i % 2, 3 + i % 2, if i % 3 == 0 then RIM else GLOW)
		spark.Name = "GateSpark"
		spark.Visible = false
		sparks[i] = spark
	end
	return {
		root = root,
		label = label,
		clear = true,
		rim = rim,
		glow = glow,
		sparks = sparks,
		mark = 0,
		progress = 1,
	}
end

local Gates = {}

function Gates.create(track: Frame, floorPadding: number)
	local marks: { Mark } = {}
	local function add(altitude: number, pixels: number)
		table.insert(marks, {
			pixels = pixels,
			label = Screen.format(altitude) .. " m",
			run = 0,
			pulse = 0,
			at = 0,
		})
	end
	for _, altitude in { 100, 250, 500, 750, 1000 } do
		add(altitude, Bands.altitudeToPixels(altitude))
	end
	for _, altitude in CANDIDATES do
		if altitude > Config.MaxAltitude then
			break
		end
		local pixels = Bands.altitudeToPixels(altitude)
		if pixels - marks[#marks].pixels >= MIN_GAP then
			add(altitude, pixels)
		end
	end
	local pool: { Gate } = {}
	for i = 1, POOL_SIZE do
		pool[i] = build(track)
	end
	local labelFade, labelFrom, labelTarget, labelStart, lastTime = 0, 0, 0, 0, 0
	local function paintLabels(fade: number)
		if fade == labelFade then
			return
		end
		labelFade = fade
		for _, gate in pool do
			gate.label.TextTransparency = fade
			gate.label.BackgroundTransparency = LABEL_BACKGROUND + (1 - LABEL_BACKGROUND) * fade
			local shown = fade < 1 and gate.clear
			if gate.label.Visible ~= shown then
				gate.label.Visible = shown
			end
		end
	end

	local function setLabels(visible: boolean)
		local target = if visible then 0 else 1
		if target ~= labelTarget then
			labelFrom, labelTarget, labelStart = labelFade, target, lastTime
		end
		if Screen.reduceMotion then
			paintLabels(target)
		end
	end

	-- First mark strictly above the camera. Exact starting positions therefore never count as crossings.
	local function above(pixels: number): number
		local low, high = 1, #marks + 1
		while low < high do
			local middle = math.floor((low + high) / 2)
			if marks[middle].pixels <= pixels then
				low = middle + 1
			else
				high = middle
			end
		end
		return low
	end

	local run, pulse, previous, nextMark = 1, 1, 0, 1
	local function seek(pixels: number)
		pulse += 1
		previous, nextMark = pixels, above(pixels)
	end

	return {
		seek = seek,
		setLabels = setLabels,
		reset = function()
			run += 1
			seek(0)
			setLabels(true)
			paintLabels(0)
			for _, gate in pool do
				gate.root.Visible = false
			end
		end,
		update = function(
			pixels: number,
			center: number,
			height: number,
			time: number,
			reduced: boolean,
			crossing: boolean,
			headroom: number?
		)
			lastTime = time
			if labelFade ~= labelTarget then
				local u = math.clamp((time - labelStart) / LABEL_FADE_SECONDS, 0, 1)
				paintLabels(
					if reduced or u == 1 then labelTarget else labelFrom + (labelTarget - labelFrom) * u
				)
			end
			if pixels < previous or not crossing then
				if pixels ~= previous then
					nextMark = above(pixels)
				end
			else
				while nextMark <= #marks and marks[nextMark].pixels <= pixels do
					local mark = marks[nextMark]
					if mark.run ~= run then
						mark.run = run
						if not reduced then
							mark.pulse, mark.at = pulse, time
						end
					end
					nextMark += 1
				end
			end
			previous = pixels

			-- Choose the nearest three in track space without sorting or allocating each frame.
			local below, aboveCenter = nextMark - 1, nextMark
			for _, gate in pool do
				local low, high = marks[below], marks[aboveCenter]
				local index, mark = below, low
				if high and (not low or high.pixels - pixels < pixels - low.pixels) then
					index, mark = aboveCenter, high
					aboveCenter += 1
				else
					below -= 1
				end
				local y = if mark then center + pixels - mark.pixels else math.huge
				local visible = y >= -55 and y <= height + 55
				gate.root.Visible = visible
				if not visible or not mark then
					continue
				end
				-- The number never peeks out from behind the top row of the HUD.
				local clear = y - 23 >= (headroom or -math.huge)
				if gate.clear ~= clear then
					gate.clear = clear
					gate.label.Visible = clear and labelFade < 1
				end
				if gate.mark ~= index then
					gate.mark = index
					gate.root.Position = UDim2.new(0.5, 0, 1, -floorPadding - mark.pixels)
					gate.label.Text = mark.label
				end
				local age = time - mark.at
				local bursting = not reduced and mark.pulse == pulse and age < PULSE_SECONDS
				local progress = if bursting then age / PULSE_SECONDS else 1
				if progress == gate.progress then
					continue
				end
				gate.progress = progress
				local strength = 1 - progress
				for i, bar in gate.rim do
					bar.BackgroundColor3 = RIM:Lerp(GLOW, strength)
					bar.BackgroundTransparency = 0.38 * progress
					gate.glow[i].Transparency = 0.76 * progress
				end
				for i, spark in gate.sparks do
					spark.Visible = bursting
					if bursting then
						local side = if i % 2 == 0 then 1 else -1
						spark.Position = UDim2.new(
							0.5 + side * (0.14 + (i % 4) * 0.09),
							side * progress * 46,
							0,
							-progress * (14 + i * 4)
						)
						spark.BackgroundTransparency = progress
					end
				end
			end
		end,
	}
end

return Gates
