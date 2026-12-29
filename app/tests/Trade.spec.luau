-- lune run tests/Trade.spec
-- Trading on the real server code: who can trade, what can be given, READY and CONFIRM, and what is left in the saved
-- profiles when a save fails, a player leaves or the whole server stops at any moment of a trade.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local function noop() end

-- One clock and one scheduler for every server, so a test decides what happens between two saves.
local now = 1000
local queue: { { at: number, thread: thread, world: any, order: number } } = {}
local order = 0
local current: any = nil
local function resume(world: any, thread: thread, ...)
	if world.dead then
		return
	end
	local before = current
	current = world
	local ok, problem = coroutine.resume(thread, ...)
	current = before
	if not ok then
		error(debug.traceback(thread, tostring(problem)), 0)
	end
end
local function sleep(seconds: number)
	order += 1
	table.insert(queue, { at = now + seconds, thread = coroutine.running(), world = current, order = order })
	coroutine.yield()
end
local function run(seconds: number, stop: (() -> boolean)?)
	local limit = now + seconds
	while true do
		if stop and stop() then
			return
		end
		local best: number?
		for i, item in queue do
			local top = best and queue[best]
			if
				item.at <= limit
				and (not top or item.at < top.at or (item.at == top.at and item.order < top.order))
			then
				best = i
			end
		end
		if not best then
			now = limit
			return
		end
		local item = table.remove(queue, best) :: any
		now = math.max(now, item.at)
		resume(item.world, item.thread)
	end
end

-- The saved world. fault(store, key) may answer "before" (nothing written) or "after" (written, but the reply is lost).
local saved: { [string]: { [string]: any } } = {}
local fault: ((string, string) -> string?)? = nil
local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value do
		result[key] = copy(item)
	end
	return result
end
local function openStore(_, name: string)
	saved[name] = saved[name] or {}
	local data = saved[name]
	return {
		UpdateAsync = function(_, key: string, change: (any) -> any)
			sleep(0.1)
			local trouble = fault and fault(name, key)
			if trouble == "before" then
				error("store down")
			end
			local after = copy(change(copy(data[key])))
			if after ~= nil then
				data[key] = after
			end
			sleep(0.1)
			if trouble == "after" then
				error("reply lost")
			end
			return copy(after)
		end,
		RemoveAsync = function(_, key: string)
			sleep(0.1)
			if fault and fault(name, key) then
				error("store down")
			end
			data[key] = nil
		end,
	}
end

local tree = setmetatable({}, {
	__index = function(_, name: string)
		return name
	end,
})
local files: { [string]: string } = {}
local ids = 0
local function server(): any
	local world: any = { present = {}, dead = false, studio = false }
	local arrive
	local players: any = {
		PlayerRemoving = {
			Connect = function(_, leave)
				world.leave = leave
			end,
		},
		PlayerAdded = {
			Connect = function(_, load)
				arrive = arrive or load
			end,
		},
	}
	function players:GetPlayers()
		return table.clone(world.present)
	end
	function players:GetPlayerByUserId(id: number)
		for _, player in world.present do
			if player.UserId == id then
				return player
			end
		end
		return nil
	end
	local taskMock = { cancel = noop, delay = noop, wait = sleep }
	function taskMock.spawn(fn, ...)
		local thread = coroutine.create(fn)
		resume(current or world, thread, ...)
		return thread
	end
	function taskMock.defer(fn, ...)
		local args = { ... }
		return taskMock.spawn(function()
			sleep(0)
			fn(table.unpack(args))
		end)
	end
	local modules: { [string]: any } = {
		Remotes = setmetatable({}, {
			__index = function(_, name: string)
				return {
					FireClient = function(_, player: any, action: any, value: any)
						if name == "Trade" then
							player.seen[action] = copy(value)
							table.insert(player.log, action)
						elseif name == "Profile" then
							player.profile = copy(action)
						elseif name == "Notice" then
							player.notice = action
						end
					end,
				}
			end,
		}),
		PromptDeck = {
			sanitize = function()
				return {}
			end,
		},
	}
	ids += 1
	local job = "job" .. ids
	local services: { [string]: any } = {
		Players = players,
		RunService = {
			IsStudio = function()
				return false
			end,
		},
		HttpService = {
			GenerateGUID = function()
				ids += 1
				return "id" .. ids
			end,
			JSONEncode = function(_, value: any)
				local function text(item: any): string
					if type(item) ~= "table" then
						return tostring(item)
					end
					local parts = {}
					for key, inner in item do
						table.insert(parts, tostring(key) .. "=" .. text(inner))
					end
					table.sort(parts)
					return "{" .. table.concat(parts, ",") .. "}"
				end
				return text(value)
			end,
		},
		PolicyService = {
			GetPolicyInfoForPlayerAsync = function(_, player: any)
				sleep(0.1)
				if player.policy == nil then
					error("policy down")
				end
				return { IsPaidItemTradingAllowed = player.policy }
			end,
		},
		DataStoreService = { GetDataStore = openStore },
		ReplicatedStorage = {
			WaitForChild = function()
				return tree
			end,
		},
	}
	local load
	function load(name: string, path: string): any
		local env: { [string]: any } = table.clone(roblox) :: any
		env.game = {
			JobId = job,
			BindToClose = noop,
			GetService = function(_, service: string)
				return services[service] or {}
			end,
		}
		env.task, env.warn = taskMock, noop
		env.os = {
			clock = function()
				return now
			end,
			time = function()
				return math.floor(now)
			end,
			date = os.date,
		}
		env.Instance = {
			new = function()
				return {}
			end,
		}
		env.workspace = {
			GetServerTimeNow = function()
				return now
			end,
		}
		env.script = { Parent = tree }
		env.require = function(id: string)
			return modules[id] or load(id, "src/shared/" .. id .. ".luau")
		end
		files[path] = files[path] or fs.readFile(path)
		modules[name] = luau.load(files[path], { debugName = name, environment = env })()
		return modules[name]
	end
	world.Config = load("Config", "src/shared/Config.luau")
	world.Data = load("DataService", "src/server/DataService.luau")
	world.Shop = load("ShopService", "src/server/ShopService.luau")
	world.Trade = load("TradeService", "src/server/TradeService.luau")
	world.busy = {}
	world.act = function(player: any, action: any, value: any)
		taskMock.spawn(world.Trade.request, player, action, value)
	end
	world.join = function(id: number, policy: boolean?)
		local player: any = {
			Name = "p" .. id,
			DisplayName = "P" .. id,
			UserId = id,
			Parent = players,
			seen = {},
			log = {},
			policy = policy,
		}
		if policy == nil then
			player.policy = true
		end
		function player:FindFirstChild() end
		function player:Kick()
			player.kicked = true
		end
		table.insert(world.present, player)
		taskMock.spawn(arrive, player)
		return player
	end
	world.quit = function(player: any)
		table.remove(world.present, table.find(world.present, player) :: number)
		player.Parent = nil
		taskMock.spawn(world.leave, player)
	end
	world.Data.onRemoving = world.Trade.playerRemoving
	taskMock.spawn(world.Data.start)
	taskMock.spawn(world.Trade.start, function(player)
		return world.busy[player] == true
	end)
	return world
end

local NAME, KEY, TRADES
local function record(id: number, pets: { string }, extra: any?)
	local raw: any = { feathers = 100000, ownedMascots = pets, schema = 3, egg = 4 }
	for key, value in extra or {} do
		raw[key] = value
	end
	saved[NAME] = saved[NAME] or {}
	saved[NAME][KEY .. id] = raw
end
local function pets(raw: any): string
	local list = table.clone(raw.ownedMascots)
	table.sort(list)
	return table.concat(list, " ")
end
local function stored(id: number): string
	return pets(saved[NAME][KEY .. id])
end
do
	local config = server().Config
	NAME, KEY, TRADES = config.DataStoreName, config.DataKeyPrefix, config.TradeStoreName
end

-- Two players at a table, each giving something.
local function seat(giveA: { string }, giveB: { string }): (any, any, any)
	local world = server()
	local a, b = world.join(1), world.join(2)
	run(2)
	world.act(a, "open")
	world.act(b, "open")
	run(1)
	world.act(a, "ask", 2)
	run(1)
	assert(b.seen.asks == 1 and b.seen.market.rows[1].state == "asks", "the request did not arrive")
	world.act(b, "accept", 1)
	for _, id in giveA do
		world.act(a, "add", id)
	end
	for _, id in giveB do
		world.act(b, "add", id)
	end
	return world, a, b
end
local function agree(world: any, a: any, b: any)
	world.act(a, "ready", a.seen.table.version)
	world.act(b, "ready", b.seen.table.version)
	assert(a.seen.table.stage == "check", "both ready, but no last look")
	world.act(a, "confirm", a.seen.table.version)
	assert(not a.seen.table.you.confirmed, "confirmed before the wait was over")
	run(world.Config.TradeConfirmSeconds + 0.1)
	world.act(a, "confirm", a.seen.table.version)
	world.act(b, "confirm", b.seen.table.version)
end

-- 1. A plain trade: both profiles, the pet being worn, the messages and the clean-up.
saved = {}
record(1, { "Capybara", "Krill", "Owl" }, { equippedMascot = "Owl" })
record(2, { "Capybara", "Phoenix" })
local world, a, b = seat({ "Owl", "Krill" }, { "Phoenix" })
agree(world, a, b)
run(3)
assert(stored(1) == "Capybara Phoenix" and stored(2) == "Capybara Krill Owl", stored(1) .. " / " .. stored(2))
assert(saved[NAME][KEY .. 1].equippedMascot == "Capybara", "still wearing a pet that was given away")
assert(a.profile.equippedMascot == "Capybara" and pets(a.profile) == "Capybara Phoenix")
assert(a.seen.done.got[1] == "Phoenix" and #b.seen.done.got == 2 and b.seen.done.name == "P1")
assert(next(saved[TRADES]) == nil, "the trade record was left behind")
assert(saved[NAME][KEY .. 1].pendingTrade == nil and saved[NAME][KEY .. 1].feathers == 100000)

-- 2. What cannot be given: the starter, a pass pet, a pet the player does not have, one the other has, the same twice,
-- a fifth pet, nonsense.
saved = {}
record(1, { "Capybara", "Krill", "SkyFrog", "Snail", "Ladybug", "Squirrel", "Owl", "TungTungSahur" })
record(2, { "Capybara", "Owl" })
world, a, b = seat({}, {})
for _, bad in { "Capybara", "TungTungSahur", "Phoenix", "Owl", "Nothing", 5, {}, 0 / 0 } :: { any } do
	world.act(a, "add", bad)
	assert(#a.seen.table.you.give == 0, "gave " .. tostring(bad))
end
world.act(a, "add", nil)
assert(table.concat(a.seen.table.taken, " ") == "Capybara Owl")
world.act(a, "ready", a.seen.table.version)
assert(not a.seen.table.you.ready, "ready with an empty table")
for _, id in { "Krill", "Krill", "SkyFrog", "Snail", "Ladybug", "Squirrel" } do
	world.act(a, "add", id)
end
assert(table.concat(a.seen.table.you.give, " ") == "Krill SkyFrog Snail Ladybug")
assert(table.concat(b.seen.table.them.give, " ") == "Krill SkyFrog Snail Ladybug")

-- 3. The switch trick: the other player takes a pet back after READY. Every change undoes READY, an old version of the
-- table cannot be agreed to, and nothing can move during the last look.
world.act(b, "ready", b.seen.table.version)
assert(a.seen.table.them.ready)
local old = b.seen.table.version
world.act(a, "remove", "Krill")
assert(not b.seen.table.you.ready, "still ready after a change")
world.act(b, "ready", old)
assert(not b.seen.table.you.ready, "agreed to a table that is gone")
world.act(a, "ready", a.seen.table.version)
world.act(a, "unready")
assert(not b.seen.table.them.ready)
world.act(a, "ready", a.seen.table.version)
world.act(b, "ready", b.seen.table.version)
world.act(a, "remove", "Snail")
world.act(a, "add", "Squirrel")
assert(#b.seen.table.them.give == 3 and b.seen.table.stage == "check", "changed during the last look")
run(5)
world.act(b, "confirm", b.seen.table.version)
assert(b.seen.table.you.confirmed)
world.act(a, "change")
assert(b.seen.table.stage == "open" and not b.seen.table.you.confirmed and not b.seen.table.you.ready)
world.act(b, "confirm", b.seen.table.version)
run(5)
assert(b.seen.done == nil and stored(1):find("SkyFrog"))

-- 4. Closing: leaving, starting a climb, and a table nobody touches.
world.act(a, "leave")
assert(b.seen.closed == "P1 LEFT THE TRADE." and a.seen.closed == nil and a.seen.table == nil)
world.act(a, "ask", 2)
world.act(b, "ask", 1)
assert(a.seen.table and b.seen.table, "asking each other did not open a table")
world.busy[a] = true
run(1)
assert(a.seen.table == nil and b.seen.closed == "THE TRADE WAS CLOSED. NOTHING CHANGED.")
run(1)
assert(b.seen.market.rows[1].state == "playing")
world.act(b, "ask", 1)
run(1)
assert(b.seen.market.rows[1].state == "playing", "asked someone who is climbing")
world.busy[a] = nil
world.act(a, "ask", 2)
world.act(b, "accept", 1)
run(world.Config.TradeIdleSeconds + 2)
assert(a.seen.table == nil and a.seen.closed == "THE TRADE RAN OUT OF TIME.")

-- 5. Asking: a no lasts a while, requests off, a request runs out, and only the player who was asked can accept.
world.act(a, "ask", 2)
world.act(a, "accept", 2)
assert(a.seen.table == nil, "accepted their own request")
world.act(b, "decline", 1)
world.act(a, "ask", 2)
run(1)
assert(b.seen.asks == 0 and a.seen.market.rows[1].state == "later", "asked again right after a no")
run(world.Config.TradeAgainSeconds)
world.act(a, "ask", 2)
run(1)
assert(b.seen.asks == 1)
run(world.Config.TradeAskSeconds)
assert(b.seen.asks == 0 and a.seen.market.rows[1].state == "free", "the request never ran out")
world.Data.setSetting(b, "tradeRequests", false)
world.act(a, "ask", 2)
run(1)
assert(b.seen.asks == 0 and a.seen.market.rows[1].state == "off")
world.act(a, "ask", 1)
world.act(a, "accept", 99)
world.act(a, "commit", 2)
world.act(a, "ask", "2")
assert(a.seen.table == nil)

-- 6. Accounts Roblox does not allow, accounts it has not answered for, and players still in the egg.
saved = {}
record(1, { "Capybara", "Krill" })
record(2, { "Capybara", "Owl" })
record(3, { "Capybara" }, { egg = 2 })
world = server()
a = world.join(1)
b = world.join(2, false)
local egg = world.join(3)
run(2)
world.act(a, "open")
world.act(b, "open")
world.act(egg, "open")
run(1)
assert(
	b.seen.market.blocked == "account" and egg.seen.market.blocked == "egg" and a.seen.market.blocked == nil
)
world.act(b, "ask", 1)
world.act(egg, "ask", 1)
world.act(a, "ask", 2)
world.act(a, "ask", 3)
run(1)
assert(a.seen.asks == nil and a.seen.market.rows[1].state == "off" and a.seen.market.rows[2].state == "off")

-- 7. Old saves: the switch starts on, and a choice made since the market opened is kept.
local migrate = world.Data.migrate
assert(migrate({ schema = 2, settings = { tradeRequests = false } }).settings.tradeRequests)
assert(migrate({}).settings.tradeRequests)
assert(not migrate({ schema = 3, settings = { tradeRequests = false } }).settings.tradeRequests)
assert(migrate({ schema = 3, pendingTrade = { id = 5, side = "a" } }).pendingTrade == nil)
assert(migrate({ schema = 3, pendingTrade = { id = "x", side = "a" } }).pendingTrade.id == "x")

-- 8. The server stops, a save fails, a reply is lost, or a player leaves, at every single save of a trade. Afterwards both
-- players join new servers. Either the whole trade happened or none of it did: no pet is ever copied or lost.
local BEFORE, AFTER = "Capybara Krill Owl | Capybara Phoenix", "Capybara Phoenix | Capybara Krill Owl"
local outcomes: { [string]: number } = {}
local function disaster(kind: string, at: number, lasting: number): boolean
	saved, queue, fault = {}, {}, nil
	record(1, { "Capybara", "Krill", "Owl" })
	record(2, { "Capybara", "Phoenix" })
	local first, p1, p2 = seat({ "Owl", "Krill" }, { "Phoenix" })
	local calls, hit = 0, false
	fault = function(): string?
		calls += 1
		if calls < at or calls >= at + lasting then
			return nil
		end
		if kind == "stop" or kind == "stopAfter" then
			hit = true
			return if kind == "stop" then "before" else "after"
		elseif kind == "before" or kind == "after" then
			hit = true
			return kind
		elseif not hit then
			hit = true
			first.quit(if kind == "leaveA" then p1 else p2)
		end
		return nil
	end
	agree(first, p1, p2)
	if kind == "stop" or kind == "stopAfter" then
		run(4, function()
			return hit
		end)
		-- The write that was under way lands (or not), and nothing runs on that server again.
		run(0.05)
		first.dead = true
	else
		run(4)
	end
	fault = nil
	if not first.dead then
		run(60) -- time for the server to finish what it could not save
		for _, player in table.clone(first.present) do
			first.quit(player)
		end
		run(30)
	end
	now += 31 * 60 -- a stopped server's hold on the profiles runs out
	local second, third = server(), server()
	local x = second.join(1)
	run(if at % 2 == 0 then 0 else 10)
	local y = third.join(2)
	run(30)
	second.quit(x)
	third.quit(y)
	run(30)
	local result = stored(1) .. " | " .. stored(2)
	assert(result == BEFORE or result == AFTER, `{kind} at save {at} (x{lasting}): {result}`)
	for id = 1, 2 do
		assert(saved[NAME][KEY .. id].pendingTrade == nil, `{kind} at save {at}: never finished`)
	end
	local told = p1.seen.done ~= nil
	assert(not told or result == AFTER, `{kind} at save {at}: said done, but it was not`)
	outcomes[result] = (outcomes[result] or 0) + 1
	return hit
end
local tried = 0
for _, kind in { "stop", "stopAfter", "before", "after", "leaveA", "leaveB" } do
	for _, lasting in { 1, 3, 12 } do
		for at = 1, 12 do
			if disaster(kind, at, lasting) then
				tried += 1
			end
		end
	end
end
assert(tried > 60 and outcomes[BEFORE] and outcomes[AFTER], "the failures were not reached")

-- Two failures at once: one player's profile cannot be saved at all, and then the server stops.
for id = 1, 2 do
	saved, queue, fault = {}, {}, nil
	record(1, { "Capybara", "Krill", "Owl" })
	record(2, { "Capybara", "Phoenix" })
	world, a, b = seat({ "Owl", "Krill" }, { "Phoenix" })
	fault = function(name: string, key: string): string?
		return if name == NAME and key == KEY .. id then "before" else nil
	end
	agree(world, a, b)
	run(12)
	world.dead, fault = true, nil
	now += 31 * 60
	local later = server()
	later.join(1)
	later.join(2)
	run(30)
	assert(
		stored(1) .. " | " .. stored(2) == BEFORE,
		"traded without both saves: " .. stored(1) .. " | " .. stored(2)
	)
	assert(a.seen.closed == "THE TRADE DIDN'T GO THROUGH. NOTHING CHANGED.")
end

-- 9. Nothing can be bought while a trade is still being saved (it could be the pet that is on its way).
saved, queue, fault = {}, {}, nil
record(1, { "Capybara", "Krill" })
record(2, { "Capybara", "Phoenix" })
world, a, b = seat({}, { "Phoenix" })
agree(world, a, b)
world.Shop.buy(a, "Mascot", "Phoenix")
assert(a.notice and world.Data.get(a).feathers == 100000, "paid for a pet that was already coming")
run(3)
assert(stored(1) == "Capybara Krill Phoenix" and stored(2) == "Capybara")

print(
	`Trading passed: rules, switch tricks, requests, accounts, and {tried} failures in the middle of a trade ({outcomes[BEFORE]} undone, {outcomes[AFTER]} finished)`
)
