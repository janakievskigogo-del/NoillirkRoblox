--!strict
-- The same animated altitude drives the world, ruler ticks and local readout. The ruler is laid out
-- on the shared AltitudeCurve (a fixed number of pixels per effective point), so every answer scrolls
-- it by its tier's share whether the climb starts at 0 m, in the village, or past 20,000 m.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local AltitudeCurve = require(Shared.AltitudeCurve)
local Config = require(Shared.Config)
local Landmarks = require(Shared.Landmarks)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Screen)
local buildMascot = require(script.Parent.Mascots)
local Ui = require(script.Parent.Ui)

local STEM_X = 25
local DOT_SIZE = 7
local TICK_HEIGHT = 14
local PIXELS_PER_POINT = 2
local TICK_POINTS = 14 -- about one labelled tick per 28 px of ruler
local NICE = { 1, 2, 5, 10, 25, 50, 100, 250, 500, 1000, 2500, 5000, 10000 }

-- Fixed tick values, evenly spread along the curve and rounded to a step that suits each height.
local TICKS: { { meters: number, points: number } } = {}
do
	local last = -1
	local topPoints = AltitudeCurve.points(Config.MaxAltitude)
	for p = 0, topPoints + TICK_POINTS, TICK_POINTS do
		local meters = AltitudeCurve.altitude(p)
		local span = AltitudeCurve.altitude(p + TICK_POINTS) - meters
		local step = NICE[#NICE]
		for _, nice in NICE do
			if nice >= span * 0.75 then
				step = nice
				break
			end
		end
		local rounded = math.min(Config.MaxAltitude, math.floor(meters / step + 0.5) * step)
		if rounded > last then
			last = rounded
			table.insert(TICKS, { meters = rounded, points = AltitudeCurve.points(rounded) })
		end
	end
end
local mascotColors: { [string]: Color3 } = {}
for _, mascot in Config.Mascots do
	mascotColors[mascot.id] = mascot.color
end

type Marker = {
	frame: Frame,
	value: NumberValue,
	target: number,
	lane: number,
	tween: Tween?,
	mascot: string?,
}
type Tick = { root: Frame, label: TextLabel, meters: number }
type Climber = { userId: number, altitude: number, mascot: string? }
local AltitudeBar = {}

local function stop(marker: Marker)
	if marker.tween then
		marker.tween:Cancel()
		marker.tween:Destroy()
		marker.tween = nil
	end
end

function AltitudeBar.width(viewportWidth: number): number
	return if viewportWidth < 640 then 78 else 98
end

function AltitudeBar.create(parent: Instance)
	local root = Screen.panel(
		parent,
		{ Name = "AltitudeRuler", AnchorPoint = Vector2.new(1, 0), ClipsDescendants = true },
		Theme.PromptEdge
	)
	root.BackgroundColor3 = Theme.PanelDeep
	Screen.frame(root, {
		Position = UDim2.fromOffset(STEM_X, 3),
		Size = UDim2.new(0, 1, 1, -6),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.PromptEdge,
	})
	local pill = Screen.frame(root, {
		Name = "CurrentAltitude",
		Size = UDim2.new(1, -STEM_X - 4, 0, 22),
		Position = UDim2.new(0, STEM_X, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Theme.Gold,
		BackgroundTransparency = 0,
		ZIndex = 4,
	})
	Ui.corner(11).Parent = pill
	local readout = Screen.label(pill, "0m", {
		TextColor3 = Theme.Ink,
		Font = Theme.Mono,
		MaxTextSize = 13,
		Size = UDim2.new(1, -5, 1, 0),
	})

	-- NEXT landmark readout pinned to the top of the ruler.
	local nextPanel = Screen.frame(root, {
		Name = "NextLandmark",
		Size = UDim2.new(1, -4, 0, 30),
		Position = UDim2.fromOffset(2, 2),
		BackgroundTransparency = 0.1,
		BackgroundColor3 = Theme.PanelDeep,
		ZIndex = 6,
	})
	local nextName = Screen.label(nextPanel, "", {
		Size = UDim2.new(1, -4, 0, 15),
		Position = UDim2.fromOffset(2, 0),
		TextColor3 = Theme.Gold,
		MaxTextSize = 11,
		ZIndex = 7,
	})
	local nextDistance = Screen.label(nextPanel, "", {
		Size = UDim2.new(1, -4, 0, 14),
		Position = UDim2.fromOffset(2, 15),
		Font = Theme.Mono,
		TextColor3 = Theme.InkOnDark,
		MaxTextSize = 10,
		ZIndex = 7,
	})
	local notches = {}
	for i, landmark in Landmarks do
		local notch = Screen.frame(
			root,
			{ Name = "Landmark", Size = UDim2.new(1, -4, 0, 12), Visible = false, ZIndex = 3 }
		)
		Screen.frame(notch, {
			Position = UDim2.fromOffset(STEM_X - 4, 3),
			Size = UDim2.fromOffset(9, 6),
			BackgroundTransparency = 0,
			BackgroundColor3 = Theme.Gold,
		})
		local label = Screen.label(notch, landmark.name, {
			Position = UDim2.fromOffset(STEM_X + 8, 0),
			Size = UDim2.new(1, -STEM_X - 10, 1, 0),
			TextColor3 = Theme.Gold,
			TextXAlignment = Enum.TextXAlignment.Right,
			MaxTextSize = 10,
		})
		notches[i] = { root = notch, label = label, height = landmark.height }
	end
	local ticks: { Tick } = {}
	local markers: { [number]: Marker } = {}
	local spare: { Marker } = {}
	local created = 0
	local localId = Players.LocalPlayer.UserId
	local pixelsPerPoint, tickCount, height = PIXELS_PER_POINT, 0, 0
	local drawnAltitude = -1

	local function addTick()
		local tick = Screen.row(root, TICK_HEIGHT)
		tick.Name = "Tick"
		Screen.frame(tick, {
			Position = UDim2.fromOffset(STEM_X, TICK_HEIGHT / 2),
			Size = UDim2.fromOffset(6, 1),
			BackgroundTransparency = 0,
			BackgroundColor3 = Theme.PromptEdge,
		})
		local label = Screen.label(tick, "", {
			Font = Theme.Mono,
			TextColor3 = Theme.MutedOnDark,
			MaxTextSize = 11,
			Position = UDim2.fromOffset(STEM_X + 8, 0),
			Size = UDim2.new(1, -STEM_X - 13, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		table.insert(ticks, { root = tick, label = label, meters = -1 })
	end

	local function acquireMarker(altitude: number): Marker
		local cached = table.remove(spare)
		if cached then
			cached.value.Value, cached.target = altitude, altitude
			return cached
		end
		local dot = Screen.frame(root, {
			Name = "ClimberDot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 0,
			Size = UDim2.fromOffset(DOT_SIZE, DOT_SIZE),
			Visible = false,
			ZIndex = 5,
		})
		Ui.corner(DOT_SIZE).Parent = dot
		Ui.stroke(Theme.PanelDeep, 1).Parent = dot
		local value = Instance.new("NumberValue")
		value.Value = altitude
		value.Parent = dot
		local lane = created % 3
		created += 1
		return { frame = dot, value = value, target = altitude, lane = lane, tween = nil, mascot = nil }
	end

	local function drawMarker(marker: Marker, points: number)
		local y = height / 2 + (points - AltitudeCurve.points(marker.value.Value)) * pixelsPerPoint
		marker.frame.Position = UDim2.fromOffset(
			5 + marker.lane * 7,
			math.clamp(y, DOT_SIZE / 2 + 2, math.max(DOT_SIZE / 2 + 2, height - DOT_SIZE / 2 - 2))
		)
	end

	return {
		root = root,
		layout = function(width: number, right: number, top: number, availableHeight: number)
			local narrow = width < 640
			height = math.max(0, availableHeight)
			root.Position = UDim2.new(1, -right, 0, top)
			root.Size = UDim2.fromOffset(AltitudeBar.width(width), height)
			pixelsPerPoint = if narrow then PIXELS_PER_POINT * 0.85 else PIXELS_PER_POINT
			tickCount = math.ceil(height / (TICK_POINTS * pixelsPerPoint * 0.5)) + 2
			for _ = #ticks + 1, tickCount do
				addTick()
			end
			for i = tickCount + 1, #ticks do
				ticks[i].root.Visible = false
			end
		end,
		applyMotionPreference = function()
			if Screen.reduceMotion then
				for _, marker in markers do
					stop(marker)
					marker.value.Value = marker.target
				end
			end
		end,
		players = function(list: { Climber })
			local keep: { [number]: boolean } = {}
			for _, player in list do
				keep[player.userId] = true
			end
			for id, marker in markers do
				if not keep[id] then
					stop(marker)
					marker.frame.Visible = false
					table.insert(spare, marker)
					markers[id] = nil
				end
			end
			for _, player in list do
				local userId = player.userId
				if userId == localId then
					continue
				end
				local marker = markers[userId] or acquireMarker(player.altitude)
				markers[userId] = marker
				marker.frame.BackgroundColor3 = mascotColors[player.mascot or ""] or Config.Mascots[1].color
				-- Each climber is drawn as their own tiny mascot riding the ruler.
				local mascotId = player.mascot or Config.Mascots[1].id
				if marker.mascot ~= mascotId then
					marker.mascot = mascotId
					local old = marker.frame:FindFirstChild("Sprite")
					if old then
						old:Destroy()
					end
					local sprite = Screen.frame(marker.frame, {
						Name = "Sprite",
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromOffset(1, 1),
					})
					Ui.make("UIScale", { Scale = 0.26, Parent = sprite })
					local _, animate = buildMascot(sprite, mascotId)
					animate(0, "idle")
				end
				if marker.target ~= player.altitude then
					stop(marker)
					marker.target = player.altitude
					if Screen.reduceMotion then
						marker.value.Value = marker.target
						continue
					end
					local duration =
						math.clamp(1.4 + math.abs(marker.target - marker.value.Value) / 600, 1.4, 2.2)
					local tween = TweenService:Create(
						marker.value,
						TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{ Value = marker.target }
					)
					marker.tween = tween
					tween:Play()
				end
			end
		end,
		update = function(altitude: number)
			local half = height / 2
			local points = AltitudeCurve.points(altitude)
			local used = 0
			for _, mark in TICKS do
				local y = half + (points - mark.points) * pixelsPerPoint
				if y >= TICK_HEIGHT / 2 and y <= height - TICK_HEIGHT / 2 and used < tickCount then
					used += 1
					local tick = ticks[used]
					tick.root.Visible = true
					tick.label.Visible = true
					tick.root.Position = UDim2.fromOffset(0, y - TICK_HEIGHT / 2)
					if tick.meters ~= mark.meters then
						tick.meters = mark.meters
						tick.label.Text = Screen.format(mark.meters) .. "m"
					end
				end
			end
			for i = used + 1, tickCount do
				ticks[i].root.Visible = false
			end
			-- Landmark notches sit at their true heights; a label that would collide with the one
			-- above it is dropped (the notch stays), and tick labels under a landmark are hidden.
			local lastLabelY = -math.huge
			local nextLandmark = nil
			for _, notch in notches do
				local y = half + (points - AltitudeCurve.points(notch.height)) * pixelsPerPoint
				notch.root.Visible = y >= 32 and y <= height - 6
				if notch.root.Visible then
					notch.root.Position = UDim2.fromOffset(2, y - 6)
					notch.label.Visible = math.abs(y - lastLabelY) >= 13
					if notch.label.Visible then
						lastLabelY = y
					end
					for i = 1, tickCount do
						local tick = ticks[i]
						if
							tick.root.Visible
							and math.abs(tick.root.Position.Y.Offset + TICK_HEIGHT / 2 - y) < 12
						then
							tick.label.Visible = false
						end
					end
				end
				if not nextLandmark and notch.height > altitude + 0.5 then
					nextLandmark = notch
				end
			end
			if nextLandmark then
				nextName.Text = string.upper(Landmarks[table.find(notches, nextLandmark) or 1].name)
				nextDistance.Text = `{Screen.format(nextLandmark.height - altitude)}m to go`
			else
				nextName.Text, nextDistance.Text = "MOON GATE", "reached"
			end
			local rounded = math.round(altitude)
			if rounded ~= drawnAltitude then
				drawnAltitude = rounded
				readout.Text = Screen.format(rounded) .. "m"
			end
			for _, marker in markers do
				drawMarker(marker, points)
				marker.frame.Visible = height >= DOT_SIZE
			end
		end,
		destroy = function()
			for _, marker in markers do
				stop(marker)
			end
		end,
	}
end

return AltitudeBar
