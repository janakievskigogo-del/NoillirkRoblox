--!strict
-- The first seconds of a session: the pet drops from the Moon Gate to the lobby through the live world while the
-- LOADING bar fills, then the lobby controls slide in. The bar keeps its own pace; the pet holds still, winds up, dives
-- and lands with the bar.

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Screen = require(script.Parent.Screen)
local WorldAnimator = require(script.Parent.World.WorldAnimator)

local Arrival = {}

local DROP = 3.1 -- s, from the Moon Gate to the pond
local PATIENCE = 8 -- s to wait for artwork before starting anyway
local CLEAR = 0.25 -- s the starry cover takes to lift; the bar and the pet wait for it
local STILL, GO = 0.35, 0.75 -- s the pet holds still, and when its wind-up ends and it dives
local HOLD, FADE = 0.15, 0.2 -- s the full bar stays, then fades
local LOBBY = 1.1 -- s after landing until every lobby control has arrived
local CALM = 0.9 -- s the bar takes under Reduce Motion, which skips the drop

-- { seconds, progress, speed }: 70% in the first second, one steady pace through the village and treetops, easing down
-- only on the last stretch. Speeds match at every join.
local STAGES = { { 0, 0.01, 0.9 }, { 1, 0.7, 0.1818 }, { 2.1, 0.9, 0.1818 }, { DROP, 1, 0.05 } }
function Arrival.progress(t: number): number
	if t <= 0 then
		return 0
	elseif t >= DROP then
		return 1
	end
	local i = 1
	while STAGES[i + 1][1] < t do
		i += 1
	end
	local a, b = STAGES[i], STAGES[i + 1]
	local h = b[1] - a[1]
	local u = (t - a[1]) / h
	local u2, u3 = u * u, u * u * u
	return (2 * u3 - 3 * u2 + 1) * a[2]
		+ (u3 - 2 * u2 + u) * h * a[3]
		+ (3 * u2 - 2 * u3) * b[2]
		+ (u3 - u2) * h * b[3]
end

-- Monotone cubic through { x, y } knots: never overshoots and never turns back.
local function curve(knots: { { number } }): (number) -> number
	local slopes, tangents = {}, {}
	for i = 1, #knots - 1 do
		slopes[i] = (knots[i + 1][2] - knots[i][2]) / (knots[i + 1][1] - knots[i][1])
	end
	for i = 1, #knots do
		tangents[i] = if i == 1
			then slopes[1]
			elseif i == #knots then slopes[i - 1]
			else 2 / (1 / slopes[i - 1] + 1 / slopes[i])
	end
	return function(x: number): number
		if x <= knots[1][1] then
			return knots[1][2]
		elseif x >= knots[#knots][1] then
			return knots[#knots][2]
		end
		local i = 1
		while knots[i + 1][1] < x do
			i += 1
		end
		local a, b = knots[i], knots[i + 1]
		local h = b[1] - a[1]
		local u = (x - a[1]) / h
		local u2, u3 = u * u, u * u * u
		return (2 * u3 - 3 * u2 + 1) * a[2]
			+ (u3 - 2 * u2 + u) * h * tangents[i]
			+ (3 * u2 - 2 * u3) * b[2]
			+ (u3 - u2) * h * tangents[i + 1]
	end
end

-- { progress, share of the track height }: space and mountains pass quickly, the village and forest get the time.
local TOP = 7225.6
local HEIGHTS = {
	{ 0, TOP },
	{ 0.12, 6500 },
	{ 0.5, 2300 },
	{ 0.6, 1700 },
	{ 0.7, 800 },
	{ 0.73, 710 },
	{ 0.8, 520 },
	{ 0.9, 250 },
	{ 1, 0 },
}
local fallen = curve(HEIGHTS)
-- Height above the pond, 1 at the Moon Gate and 0 in the lobby.
function Arrival.height(progress: number): number
	return fallen(progress) / TOP
end

-- { seconds, seconds along the fall }: nothing until the wind-up ends, then quickly through space and the mountains, back
-- to the calm pace for the village.
local dive =
	curve({ { GO, 0 }, { GO + 0.12, 0.08 }, { 1.27, 0.85 }, { 1.55, 1.28 }, { 2.1, 2.1 }, { DROP, DROP } })
function Arrival.fall(t: number): number
	-- The bar starts at 1%, the fall at the very top.
	local first = STAGES[1][2]
	return Arrival.height(if t <= GO then 0 else (Arrival.progress(dive(t)) - first) / (1 - first))
end

local function smooth(u: number): number
	local v = math.clamp(u, 0, 1)
	return v * v * (3 - 2 * v)
end
-- The pet over time: still, then legs in, up and leaning back, then nose first ahead of its balloons until it settles.
export type Pose = { up: number, lean: number, tuck: number, trail: number, still: number, center: number }
function Arrival.pose(t: number): Pose
	local still = 1 - smooth((t - GO - 0.35) / 0.6)
	-- Mid-screen for the drop; once landed it glides to its place in the lobby.
	local center = 1 - smooth((t - DROP - 0.1) / 0.5)
	if t <= STILL or t >= GO + 0.7 then
		return { up = 0, lean = 0, tuck = 0, trail = 0, still = still, center = center }
	elseif t < GO then
		local u = 1 - (1 - math.min(1, (t - STILL) / (GO - STILL - 0.06))) ^ 3
		return { up = 12 * u, lean = -13 * u, tuck = 3 * u, trail = -2 * u, still = still, center = center }
	end
	local snap, ease = smooth((t - GO) / 0.11), 1 - smooth((t - GO - 0.13) / 0.5)
	return {
		up = 12 + (-15 * ease - 12) * snap,
		lean = -13 + (17 * ease + 13) * snap,
		tuck = 3 * (1 - snap),
		trail = -2 + (3.5 * ease + 2) * snap,
		still = still,
		center = center,
	}
end

export type Context = {
	gui: ScreenGui?, -- the ReplicatedFirst loading screen
	world: any,
	top: number, -- track pixels at the Moon Gate
	artwork: { Instance }, -- wait for the images under these
	loaded: (() -> boolean)?, -- and for the player's own pet to be known
	intro: (seconds: number?, landed: number?) -> (), -- moves the lobby controls; nil, nil = at rest
	pose: (at: any) -> (), -- poses the pet; nil = at rest
	done: () -> (),
}

local function images(roots: { Instance }): { Instance }
	local seen: { [string]: boolean }, list = {}, {}
	for _, root in roots do
		for _, item in root:GetDescendants() do
			if item:IsA("ImageLabel") and item.Image ~= "" and not seen[item.Image] then
				seen[item.Image] = true
				table.insert(list, item)
			end
		end
	end
	return list
end

function Arrival.start(context: Context): { finish: () -> () }
	local gui = context.gui
	local bar = gui and gui:FindFirstChild("Bar") :: Frame?
	if not gui or not bar then
		context.done()
		return { finish = function() end }
	end
	gui:SetAttribute("Arriving", true)
	local cover = gui:FindFirstChild("Cover") :: CanvasGroup
	local track = bar:FindFirstChild("Track") :: Frame
	local fill = track:FindFirstChild("Fill") :: Frame
	local stripes = fill:FindFirstChild("Stripes") :: Frame
	local flash = track:FindFirstChild("Flash") :: Frame
	local percent = bar:FindFirstChild("Percent") :: TextLabel
	local rest = bar.Position

	-- Thin streaks of wind rise past the pet while it falls.
	local streaks: { Frame } = {}
	for i = 1, 22 do
		streaks[i] = Screen.frame(context.world.layer, {
			Name = "DropWind",
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(2, 90 + i * 53 % 120),
			Interactable = false,
			Visible = false,
			ZIndex = 4,
		})
	end

	local finished = false
	local connection: RBXScriptConnection
	local function finish()
		if finished then
			return
		end
		finished = true
		connection:Disconnect()
		context.world.drop(nil)
		context.pose(nil)
		context.intro(nil, nil)
		for _, streak in streaks do
			streak:Destroy()
		end
		gui:Destroy()
		context.done()
	end

	local ready = false
	local waited, warm = 0, 0
	local elapsed: number? = nil -- since the cover lifted
	local shownPercent = -1
	local function paint(progress: number, time: number)
		fill.Size = UDim2.new(progress, 0, 1, 0)
		local whole = math.floor(progress * 100 + 1e-6)
		if whole ~= shownPercent then
			shownPercent = whole
			percent.Text = `{whole}%`
		end
		-- The stripes drift left in 3 px steps.
		if not Screen.reduceMotion then
			stripes.Position = UDim2.fromOffset(-(math.floor(time * 70 / 3) * 3 % 36), 0)
		end
	end

	task.spawn(function()
		-- Slow or missing artwork must never trap a player: the drop starts after PATIENCE at the latest.
		pcall(function()
			ContentProvider:PreloadAsync(images(context.artwork))
		end)
		ready = true
	end)

	local calm = Screen.reduceMotion or GuiService.ReducedMotionEnabled
	context.world.drop(context.top)
	context.pose(if calm then nil else Arrival.pose(0))
	context.intro(0, nil)
	paint(0, 0)
	connection = WorldAnimator.connect(function(dt, time)
		if warm < 24 then
			-- Behind the cover, visit the whole route once so no scenery is drawn for the first time mid-drop.
			warm += 1
			context.world.drop(context.top * Arrival.height(warm / 24))
			paint(0, time)
			waited += dt
			return
		elseif not (ready and (not context.loaded or context.loaded())) and waited < PATIENCE then
			waited += dt
			context.world.drop(context.top)
			paint(0, time)
			return
		end
		calm = calm or Screen.reduceMotion
		-- A hitch slows the drop down for a moment instead of skipping part of it.
		local now = (elapsed or (if calm then 0 else -CLEAR)) + math.min(dt, 1 / 20)
		elapsed = now
		local length = if calm then CALM else DROP
		local progress = if calm then math.clamp(now / CALM, 0, 1) else Arrival.progress(now)
		local landed = now - length
		paint(progress, time)
		cover.GroupTransparency = if calm
			then math.clamp(landed / 0.3, 0, 1)
			else math.clamp(1 + now / CLEAR, 0, 1)
		cover.Visible = cover.GroupTransparency < 1

		if calm then
			context.world.drop(nil)
			context.pose(nil)
			context.intro(nil, nil)
		else
			local height = Arrival.fall(now)
			context.world.drop(if landed < 0 then context.top * height else nil)
			context.intro(math.max(0, now), landed)
			local speed = if landed < 0 then (Arrival.fall(now - 0.01) - height) * TOP / 0.01 / 2600 else 0
			local at = Arrival.pose(now)
			at.lean -= 9 * math.clamp(speed, 0, 1) * smooth((now - GO - 0.1) / 0.4)
			context.pose(at)
			local alpha = math.clamp(speed, 0, 1) * 0.5
			for i, streak in streaks do
				streak.Visible = alpha > 0.02
				if streak.Visible then
					streak.BackgroundTransparency = 1 - alpha
					streak.Position =
						UDim2.fromScale((i * 137.5 % 100) / 100, 1.2 - (now * 2 + i * 0.277) % 1.5)
				end
			end
		end

		if landed >= 0 then
			flash.BackgroundTransparency = if landed < HOLD then 0.15 + 0.85 * landed / HOLD else 1
			local out = math.clamp((landed - HOLD) / FADE, 0, 1)
			bar.Visible = out < 1
			bar.Position = rest + UDim2.fromOffset(0, 60 * (1 - (1 - out) ^ 3))
			if landed >= LOBBY then
				finish()
			end
		end
	end)
	return { finish = finish }
end

return Arrival
