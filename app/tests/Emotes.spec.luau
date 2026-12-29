--!strict
-- Every emote plays from start to end on every pet, on the one that does it and the one that is hit, without a number
-- going missing; every one has its picture and its sound, and every pet has its own fit.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local modules: { [string]: any } = { ["src/client/Sounds"] = {} }
local function node(path: string): any
	return setmetatable({ path = path }, {
		__index = function(_, key: string)
			return node(if key == "Parent" then assert(path:match("(.+)/[^/]+$")) else path .. "/" .. key)
		end,
	})
end
local function load(module: any): any
	local path: string = module.path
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
		modules[path] = luau.load(fs.readFile(path .. ".luau"), { debugName = path, environment = env })()
	end
	return modules[path]
end

local Config = load(node("src/shared/Config"))
local Art = load(node("src/client/EmoteArt"))
local Acts = load(node("src/client/EmoteActs"))
local Fit = load(node("src/client/EmoteFit"))
local List = load(node("src/client/SoundList"))
local fits = fs.readFile("src/client/EmoteFit.luau")

local function sound(number: any): boolean
	return type(number) == "number" and number == number and math.abs(number) < 5000
end

assert(#Config.Emotes == 13)
local pets = { "CrackedEgg" }
for _, def in Config.Mascots do
	table.insert(pets, def.id)
	assert(fits:find(`\n\t{def.id} = `, 1, true), def.id .. " has no fit of its own")
end
local played = 0
for _, emote in Config.Emotes do
	local id = emote.id
	local act = assert(Acts[id], id .. " has no act")
	assert(Art.icon(id), id .. " has no picture")
	local cue = assert(List["emote_" .. id:gsub("(%l)(%u)", "%1_%2"):lower()], id .. " has no sound")
	for _, at in cue.at or { 0 } do
		assert(at < act.seconds, id .. " sounds after its end")
	end
	assert(math.abs(emote.duration - act.seconds) < 0.01, id .. " lasts as long as Config says")
	assert(emote.cooldown > emote.duration, id .. " cannot run into the next one")
	assert((act.react ~= nil) == (act.hits == true), id .. " shows its hit")
	for _, pet in pets do
		local fit = Fit.of(pet, 0)
		local zoom = fit.zoom or 1
		local unit = 1.3 / zoom
		local eyes = fit.eyes
		local one = roblox.Vector2.new(eyes[1], eyes[2]) * unit
		local two = if eyes[3] then roblox.Vector2.new(eyes[3], eyes[4]) * unit else nil
		local a = {
			eyes = if two then { one, two } else { one },
			mid = if two then (one + two) / 2 else one,
			gap = if two then math.max(3, math.round((two - one).Magnitude / 2)) else 0,
			tilt = 0,
			nose = roblox.Vector2.new(fit.nose[1], fit.nose[2]) * unit,
			top = (if fit.top then roblox.Vector2.new(fit.top[1], fit.top[2]) else one) * unit,
			lean = 0,
			facing = 1,
			noseX = fit.nose[1] * unit,
			wide = fit.wide * unit,
			half = fit.half * unit,
			up = fit.up * unit,
			low = fit.low * unit,
			zoom = zoom,
			tub = {
				x = fit.tub.x * unit,
				rim = fit.tub.rim * unit,
				half = fit.tub.half * unit,
				cut = fit.tub.cut == true,
			},
			pose = { x = 0, y = 0, turn = 0, scale = 1, lift = 0 },
		}
		local where = `{id} on {pet}`
		local drawn = 0
		local pen = setmetatable({
			put = function(_: string, picture: any, x: number, y: number)
				assert(picture and picture.w > 0 and sound(x) and sound(y), where)
				drawn += 1
			end,
		}, {
			__index = function()
				return function(x: any, y: any)
					assert(sound(x) and sound(y), where)
					drawn += 1
				end
			end,
		})
		for _, side in { 1, -1 } do
			local scene = {
				side = side,
				score = 10,
				apart = 200,
				rise = 12,
				reach = 40,
				ground = 60,
				target = function()
					return roblox.Vector2.new(side * 200, -20)
				end,
			}
			for step = 0, math.floor(act.seconds * 20) do
				local t = step / 20
				for _, pose in { act.pose, act.reactPose or act.pose } do
					local p = { x = 0, y = 0, turn = 0, scale = 1, lift = 0 }
					pose(t, p, a, scene)
					assert(sound(p.x) and sound(p.y) and sound(p.turn) and p.scale > 0, where)
				end
				if act.back then
					act.back(pen, t, a, scene)
				end
				act.front(pen, t, a, scene)
				if act.react then
					act.react(pen, t, a, scene)
				end
			end
		end
		assert(drawn > 20, where .. " draws nothing")
		played += 1
	end
end
for _, id in { "GoingUp", "Stuck99", "TooCool", "Wow", "Bravo", "Hehehe" } do
	assert(not Acts[id] and not Art.icon(id), id .. " is not in the game")
end
print(`{#Config.Emotes} emotes on {#pets} pets: {played} pairs played through, with pictures and sounds`)
