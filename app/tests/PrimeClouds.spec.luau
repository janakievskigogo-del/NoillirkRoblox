--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector2 = roblox.Vector2

local function node(path: string): any
	return setmetatable({ path = path }, {
		__index = function(_, key: string)
			if key == "FindFirstChild" then
				return function(_, name: string)
					local child = path .. "/" .. name
					return if fs.isFile(child .. ".luau") then node(child) else nil
				end
			elseif key == "IsA" then
				return function(_, class: string)
					return class == "ModuleScript"
				end
			end
			return node(if key == "Parent" then assert(path:match("(.+)/[^/]+$")) else path .. "/" .. key)
		end,
	})
end

local clock = 10
local cues: { string } = {}
local modules: { [string]: any } = {
	["src/client/Sounds"] = {
		play = function(name: string)
			table.insert(cues, name)
		end,
	},
}
local function load(module: any): any
	local path = module.path
	if not modules[path] then
		local env: { [string]: any } = table.clone(roblox)
		env.script, env.require = module, load
		env.game = {
			GetService = function()
				return {
					Shared = node("src/shared"),
					WaitForChild = function()
						return node("src/shared")
					end,
				}
			end,
		}
		if path == "src/client/Mascot" then
			env.os = table.clone(os)
			env.os.clock = function()
				return clock
			end
		end
		local file = if fs.isDir(path) then path .. "/init.luau" else path .. ".luau"
		modules[path] = luau.load(fs.readFile(file), { debugName = path, environment = env })()
	end
	return modules[path]
end

local Flight = load(node("src/client/Mascots/PrimeFlight"))
local Clouds = load(node("src/client/Mascots/PrimeClouds"))
local PrimeClimb = load(node("src/shared/PrimeClimb"))
local Scoring = load(node("src/shared/Scoring"))
local build = load(node("src/client/Mascots/NoillirkPrime"))
local dt = 1 / 60
-- "lune run tests/PrimeClouds.spec.luau -- 3 40" checks one screen with more seeds.
local args = require("@lune/process").args
local RIG = 1 -- the screen the painted body is checked on; its pixels are the same on every other
local ONLY, SEEDS = tonumber(args[#args - 1]), tonumber(args[#args]) or 3

-- Studio refuses a gradient with more than twenty keys, which lune does not. A strip that shows something must also keep
-- its place and size from one paint to the next, since the engine can draw its new colours a frame late.
local function watchBody(model: Frame): () -> ()
	local art = model:FindFirstChild("BodyArt") :: Frame
	local last: { [Frame]: { shown: boolean, position: any, size: any } } = {}
	return function()
		for _, strip in art:GetChildren() do
			local gradient = strip:FindFirstChildOfClass("UIGradient") :: UIGradient
			local colors, opacity = gradient.Color.Keypoints, gradient.Transparency.Keypoints
			assert(#colors <= 20 and #opacity <= 20, "A body strip fits the gradient's twenty keys")
			local shown = #opacity > 2 or opacity[1].Value == 0
			local before = last[strip :: Frame]
			if before then
				assert(before.size == (strip :: Frame).Size, "A body strip never resizes")
				assert(
					not before.shown or before.position == (strip :: Frame).Position,
					"A resting body strip clears before it moves"
				)
			end
			last[strip :: Frame] =
				{ shown = shown, position = (strip :: Frame).Position, size = (strip :: Frame).Size }
		end
	end
end

-- Better answers never fly fewer trips, and the bottom and top of the score table get the shortest and longest.
do
	local last = 0
	for points = 0, 200 do
		local trips = PrimeClimb.trips(points)
		assert(trips >= last, "Trips rise with the score")
		last = trips
	end
	assert(PrimeClimb.trips(16) == 0 and PrimeClimb.trips(64) == 1 and PrimeClimb.trips(100) == 2)
	assert(PrimeClimb.trips(200) == PrimeClimb.RUSH, "True Noillirk climbs at a rush")
	assert(PrimeClimb.SECONDS[PrimeClimb.RUSH] < 0.7 * PrimeClimb.SECONDS[2], "The rush is much faster")
	assert(Scoring ~= nil)
end

local body = roblox.Instance.new("Frame")
local model, animate = build(body)
local rig = Flight.rigs[model]
local joints = rig.joints
local last = #joints
assert(rig, "Noillirk Prime offers its joints to the flight")

local VIEWS = {
	{ "computer", 1432, 764, 1.4, -230, 318, 330 },
	{ "big screen", 2560, 1300, 1.7, -400, 560, 560 },
	{ "phone sideways", 667, 375, 0.86, -107, 150, 170 },
	{ "wide phone sideways", 844, 390, 0.86, -130, 156, 176 },
	{ "small phone upright", 375, 667, 0.8, -37, 262, 280 },
	{ "tall phone upright", 390, 844, 0.86, -39, 330, 354 },
	{ "tablet upright", 768, 1024, 1.2, -80, 400, 430 },
	{ "computer with the players panel", 1432, 764, 1.4, -230, 318, 330, 249 },
	{ "big screen with the players panel", 1920, 1080, 1.6, -320, 450, 466, 500 },
}
-- Every puff of a cloud as a circle on the screen.
local function circles(plan: any, cloud: any, at: any): { { any } }
	local list = {}
	local cell = plan.cell * cloud.size
	for _, set in { Clouds.SHAPES[cloud.shape].back, Clouds.SHAPES[cloud.shape].front } do
		for _, puff in set do
			local x = if cloud.flip then -puff[1] else puff[1]
			table.insert(list, { at + Vector2.new(x, puff[2]) * cell, puff[3] * cell })
		end
	end
	return list
end

local check = watchBody(model)
local worst = {}
for index, row in VIEWS do
	if ONLY and ONLY ~= index then
		continue
	end
	local label, width, height, scale = row[1], row[2], row[3], row[4]
	local view = {
		width = width,
		height = height,
		scale = scale,
		start = Vector2.new(row[5], row[6]),
		home = Vector2.new(0, row[7]),
		limit = row[8],
	}
	local fastest, edge, closest = 0, 0, math.huge
	for climb = 0, PrimeClimb.RUSH do
		local trips = math.min(climb, 2) -- the rush is two trips, flown faster than drawn
		for seed = 1, SEEDS do
			local plan = Flight.plan(rig, view, climb, seed)
			if climb == PrimeClimb.RUSH then
				local pace = plan.seconds / PrimeClimb.SECONDS[climb]
				assert(pace > 1.3 and pace < 1.6, `{label}: the rush flies {pace} times as fast`)
				for i = 1, trips do
					local into, from = plan.clouds[i * 2 - 1], plan.clouds[i * 2]
					local inside = into.at.Y + plan.slide(into.hit)
					local outside = from.at.Y + plan.slide(from.hit)
					assert(
						outside > inside + 0.15 * height,
						`{label}: the rush comes out low and goes in high`
					)
				end
			else
				assert(
					math.abs(plan.seconds - PrimeClimb.SECONDS[trips]) < 0.02,
					`{label}: {trips} trips last {plan.seconds}s`
				)
			end
			assert(#plan.clouds == trips * 2, "Every trip uses two clouds")
			for i = 1, trips do
				local into, from
				for _, cloud in plan.clouds do
					if cloud.side > 0 and (not into or cloud.born > into.born) and i == 1 then
						into = into or cloud
					end
				end
				from = plan.clouds[i * 2]
				into = plan.clouds[i * 2 - 1]
				assert(
					math.abs(into.at.X - from.at.X) > 60 * plan.cell
						and (i == 1 or into.at.X > from.at.X == (plan.clouds[1].at.X > plan.clouds[2].at.X)),
					"A trip goes in on one side and comes out on the other"
				)
			end
			local previous: any, before = nil, false
			for frame = 0, math.ceil(plan.seconds * 60) do
				local t = math.min(frame * dt, plan.seconds)
				local at, pose = Flight.at(plan, t)
				if pose.head then
					if previous and before then
						fastest = math.max(fastest, (at - previous).Magnitude / width)
					end
					edge = math.max(edge, math.abs(at.X) / width)
					assert(at.Y > 0 and at.Y < height, `{label}: the head stays on the screen`)
				end
				previous, before = at, pose.head
				if frame == 0 then
					local start = view.start + (joints[1] + Flight.WIND_BACK) * scale
					assert((at - start).Magnitude < 2, "Take-off starts from the wind-up")
				elseif t == plan.seconds then
					assert((at - view.home - joints[1] * scale).Magnitude < 1.5, "It lands on its perch")
					for i = 1, last do
						assert(
							pose.joints[i] and (pose.joints[i] - joints[i]).Magnitude < 6,
							`{label}: joint {i} lands in the coil`
						)
					end
				end
				-- Clouds that share the sky never touch.
				local shown = {}
				for _, cloud in plan.clouds do
					local state = Flight.cloud(plan, cloud, t)
					if state and state.gone < 0.6 and state.grow > 0.3 then
						local puffs = circles(plan, cloud, state.at)
						table.insert(shown, puffs)
						for _, puff in puffs do
							if view.limit then
								assert(puff[1].X + puff[2] < view.limit + 2, "Clouds stay clear of the panel")
								assert(puff[1].X - puff[2] > -width / 2 - 2, "Clouds stay on the screen")
							end
						end
					end
				end
				for a = 1, #shown do
					for b = a + 1, #shown do
						for _, one in shown[a] do
							for _, two in shown[b] do
								closest = math.min(
									closest,
									((one[1] - two[1]).Magnitude - one[2] - two[2]) / plan.cell
								)
							end
						end
					end
				end
				if seed == 1 and index == RIG then
					rig.pose = pose
					animate(dt, "climb")
					check()
				end
			end
			if seed == 1 and index == RIG then
				rig.pose = nil
				for _ = 1, 40 do
					animate(dt, "idle")
					check()
				end
				for _, part in model:GetDescendants() do
					if part.Name == "Head" or part.Name == "HeadArt" then
						assert(part.Visible, "The head is back after a climb")
					end
				end
				rig.pose = { wind = 0.5 }
				animate(dt, "idle")
				check()
			end
		end
	end
	table.insert(worst, { label, fastest, edge, closest })
	print(
		string.format(
			"%s: fastest %.3f widths a frame, head reaches %.2f, clouds %.1f cells apart",
			label,
			fastest,
			edge,
			closest
		)
	)
end
for _, row in worst do
	assert(row[2] < 0.045, `{row[1]}: the head never jumps`)
	assert(row[3] < 0.45, `{row[1]}: the head stays inside the screen`)
	assert(row[4] > 1, `{row[1]}: clouds stay apart`)
end

-- The same seed gives everyone the same sky; another seed gives another.
do
	local view = {
		width = 1432,
		height = 764,
		scale = 1.4,
		start = Vector2.new(-230, 318),
		home = Vector2.new(0, 330),
	}
	local a = Flight.plan(rig, view, 2, Flight.seed("prompt-1"))
	local b = Flight.plan(rig, view, 2, Flight.seed("prompt-1"))
	local c = Flight.plan(rig, view, 2, Flight.seed("prompt-2"))
	local same = true
	for i, cloud in a.clouds do
		assert(cloud.at == b.clouds[i].at and cloud.shape == b.clouds[i].shape)
		same = same and cloud.at == c.clouds[i].at
	end
	assert(not same, "Another prompt moves the clouds")
end

-- Studio's gradients hold twenty keys in rising order.
for shape = 1, Flight.SHAPES do
	for _, moment in
		{ { 0.2, 0, 0 }, { 0.6, 0, 0 }, { 1, 0, 0 }, { 1, 0, 0.075 }, { 1, 0, -0.075 }, { 1, 0.4, 0 } }
	do
		local strips = 0
		for part, ink in
			Clouds.paint(
				{ shape = shape, flip = shape % 2 == 0, size = 1.16 },
				moment[1],
				moment[2],
				moment[3]
			)
		do
			strips += 1
			local clear = ink.opacity.Keypoints
			if part % 3 ~= 1 then
				assert(clear[#clear].Value == 1, "Nothing sticks out to the right of a cloud")
			end
			if part % 3 ~= 2 then
				assert(clear[1].Value == 1, "Nothing sticks out to the left of a cloud")
			end
			for _, keys in { ink.color.Keypoints, ink.opacity.Keypoints } do
				assert(#keys <= 20, "A cloud strip fits the gradient's twenty keys")
				assert(keys[1].Time == 0 and keys[#keys].Time == 1)
				for i = 2, #keys do
					assert(keys[i].Time > keys[i - 1].Time, "Keys rise")
				end
			end
		end
		assert(strips > 0, "The cloud draws something")
	end
end
print("Prime cloud climb passed")
