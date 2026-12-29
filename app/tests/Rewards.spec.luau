--!strict
-- lune run tests/Rewards.spec
-- The Rewards window on the real server code: time played, the daily seven, the group gift, the friend boost, and that
-- nothing can be taken early, twice, or by an odd request.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local function noop() end

local DAY = 86400
local clock, now = 0, 20000 * DAY + 100
local records: { [string]: any } = {}
local paid: { [any]: any } = {}
local notices: { [any]: string } = {}
local member: { [number]: boolean } = {}
local present: { any } = {}
local arrivals: { (any) -> () } = {}
local studio = false
local players: { [string]: any } = {
	PlayerRemoving = { Connect = noop },
	PlayerAdded = {
		Connect = function(_, run)
			table.insert(arrivals, run)
		end,
	},
}
function players:GetPlayers()
	return present
end
local taskMock = { cancel = noop, delay = noop }
function taskMock.spawn(run, ...)
	local thread = if type(run) == "thread" then run else coroutine.create(run)
	assert(coroutine.resume(thread, ...))
	return thread
end
taskMock.defer = taskMock.spawn
function taskMock.wait()
	return coroutine.yield()
end
local remotes = setmetatable({}, {
	__index = function(_, name: string)
		return {
			FireClient = function(_, player: any, value: any, extra: any)
				if name == "Notice" then
					notices[player] = value
				elseif name == "Profile" then
					player.profile = value
				elseif name == "Rewards" then
					paid[player] = extra
				end
			end,
		}
	end,
})
local modules: { [string]: any } = { Remotes = remotes }
modules.PromptDeck = require("../src/server/PromptDeck")
local tree = setmetatable({}, {
	__index = function(_, name: string)
		return name
	end,
})
local services: { [string]: any } = {
	Players = players,
	ServerStorage = tree,
	ReplicatedStorage = {
		WaitForChild = function()
			return tree
		end,
	},
	RunService = {
		IsStudio = function()
			return studio
		end,
	},
	HttpService = {
		GenerateGUID = function()
			return "write" .. math.random()
		end,
	},
	GroupService = {
		GetRolesInGroupAsync = function(_, id: number)
			return { IsMember = member[id] == true, Roles = {} }
		end,
	},
	DataStoreService = {
		GetDataStore = function()
			return {
				UpdateAsync = function(_, key: string, change: (any) -> any)
					local after = change(records[key])
					if after ~= nil then
						records[key] = after
					end
					return after
				end,
			}
		end,
	},
}
local function load(name: string, path: string): any
	local env: { [string]: any } = table.clone(roblox) :: any
	env.game = {
		JobId = "job",
		PlaceId = 1,
		BindToClose = noop,
		GetService = function(_, service: string)
			return services[service] or {}
		end,
	}
	env.os = {
		clock = function()
			return clock
		end,
		time = function()
			return now
		end,
		date = os.date,
	}
	env.Random = {
		new = function()
			return {
				NextNumber = function()
					return math.random()
				end,
				NextInteger = function(_, a: number, b: number)
					return math.random(a, b)
				end,
			}
		end,
	}
	env.task, env.warn = taskMock, print
	env.Instance = {
		new = function()
			return {}
		end,
	}
	env.script = { Parent = tree }
	env.require = function(id: string)
		return modules[id] or load(id, "src/shared/" .. id .. ".luau")
	end
	modules[name] = luau.load(fs.readFile(path), { debugName = name, environment = env })()
	return modules[name]
end
local Config = load("Config", "src/shared/Config.luau")
local Rewards = load("Rewards", "src/shared/Rewards.luau")
local Data = load("DataService", "src/server/DataService.luau")
local Service = load("RewardService", "src/server/RewardService.luau")
Data.start()
Service.start()

local nextId = 0
local function join(record: any?, friends: { any }?): any
	nextId += 1
	local player: any = { Name = "P" .. nextId, DisplayName = "P", UserId = nextId, Parent = players }
	function player:FindFirstChild() end
	function player:IsFriendsWithAsync(id: number): boolean
		for _, friend in friends or {} do
			if friend.UserId == id then
				return true
			end
		end
		return false
	end
	if record then
		records[Config.DataKeyPrefix .. nextId] = record
	end
	table.insert(present, player)
	for _, arrive in arrivals do
		taskMock.spawn(arrive, player)
	end
	return player
end
local function wait(seconds: number)
	clock += seconds
	now += seconds
end
local function ask(player: any, action: any, value: any): any
	paid[player], notices[player] = nil, nil
	Service.request(player, action, value)
	return paid[player]
end

-- A first visit, still in the egg, can take rewards.
local new = join()
assert(new.profile.egg == 0 and #new.profile.rewards.taken == 0)
assert(new.profile.settings.music == 70 and new.profile.settings.sfx == 100)
assert(ask(new, "play", 1) == nil, "a minute has not passed")
wait(60)
local got = ask(new, "play", 1)
assert(#got == 1 and got[1].key == "p1" and got[1].feathers == 250 and Data.get(new).feathers == 250)
assert(ask(new, "play", 1) == nil and Data.get(new).feathers == 250, "taken twice")
assert(ask(new, "play", 2) == nil, "taken early")
for _, odd in { 0, -1, 13, 1.5, 0 / 0, math.huge, "1", {}, true } :: { any } do
	assert(ask(new, "play", odd) == nil)
end
for _, odd in { "pay", 5, {}, "", "gift" } :: { any } do
	assert(ask(new, odd, 1) == nil)
end
assert(ask(new, nil, nil) == nil and Data.get(new).feathers == 250)

-- CLAIM ALL pays each prize once: 5 minutes is two more, a hint among them.
wait(240)
got = ask(new, "plays")
assert(#got == 2 and got[1].feathers == 500 and got[2].hints == 1)
assert(Data.get(new).tokens.HintPeek == 1 and Data.get(new).feathers == 750)
assert(ask(new, "plays") == nil)

-- An hour is everything on the board.
wait(3300)
got = ask(new, "plays")
assert(#got == 9 and Data.get(new).feathers == 14000)
assert(Data.get(new).tokens.HintPeek == 3 and Data.get(new).tokens.SkipPrompt == 3)

-- Time and prizes are saved: leaving and coming back the same day neither resets nor repeats them.
Data.save(new)
local record = table.clone(records[Config.DataKeyPrefix .. new.UserId])
record.lock = nil
local back = join(record)
assert(back.profile.rewards.seconds == 3600 and #back.profile.rewards.taken == 12)
assert(ask(back, "plays") == nil)

-- Midnight starts the day again, and only the time after it counts.
now = 20001 * DAY - 30
Data.rewards(back)
wait(90)
assert(ask(back, "play", 2) == nil)
got = ask(back, "plays")
assert(#got == 1 and got[1].key == "p1" and Data.rewards(back).seconds == 60)

-- Daily: one a day, in order; a missed day keeps its place; day seven hatches a pet that stays.
local daily = join()
local before = 0
for day = 1, 7 do
	local index, ready = Rewards.gift(Data.rewards(daily), now)
	assert(index == day and ready)
	got = ask(daily, "day")
	assert(#got == 1 and got[1].key == "day", "day " .. day)
	assert(ask(daily, "day") == nil, "two in one day")
	local _, again, done = Rewards.gift(Data.rewards(daily), now)
	assert(not again and done == day)
	before += Rewards.DAYS[day].feathers or 0
	now += DAY * (if day == 3 then 5 else 1)
end
local data = Data.get(daily)
assert(data.feathers == before and data.tokens.HintPeek == 3 and data.tokens.SkipPrompt == 3)
assert(
	#data.ownedMascots == 2
		and data.keptMascots[1] == data.ownedMascots[2]
		and got[1].pet == data.keptMascots[1]
)
assert(#Data.migrate(data).keptMascots == 1, "the saved record forgets which pets stay")
local index, ready, done = Rewards.gift(data.rewards, now)
assert(index == 1 and ready and done == 0, "the eighth day starts again")

-- With every pet it could hold already here, the egg pays Feathers instead.
data.ownedMascots = {}
for _, mascot in Config.Mascots do
	table.insert(data.ownedMascots, mascot.id)
end
data.rewards.gifts = 6
got = ask(daily, "day")
assert(got[1].pet == nil and got[1].feathers == 14000)
-- A clock that runs backwards gives nothing.
now -= 3 * DAY
assert(ask(daily, "day") == nil)
now += 3 * DAY

-- What the egg can hold: only pets a player could buy, never the rarest, and the common ones mostly.
local counts: { [string]: number } = {}
for _ = 1, 400 do
	data.ownedMascots, data.keptMascots = { Config.Mascots[1].id }, {}
	data.rewards.gifts, data.rewards.giftDay = 6, 0
	local pet = ask(daily, "day")[1].pet
	for _, mascot in Config.Mascots do
		if mascot.id == pet then
			assert(mascot.price > 0 and mascot.price <= 40000 and not mascot.vip, pet)
			counts[mascot.rarity] = (counts[mascot.rarity] or 0) + 1
		end
	end
end
assert(
	counts.GROUNDED > counts.TREETOP
		and counts.TREETOP > counts.KITE
		and counts.KITE > (counts["CLOUD NINE"] or 0)
)

-- The group gift: closed without a group, then only for members, once.
member[daily.UserId] = true
assert(ask(daily, "group") == nil)
Config.GroupId = 5
got = ask(daily, "group")
assert(got[1].double == 600 and got[1].hints == 3 and ask(daily, "group") == nil)

-- Its 2x: ten minutes of being in the game, for climbs and not for prizes, kept over a visit and past midnight.
assert(Data.addFeathers(daily, 10) == 20 and Data.featherRate(daily) == 2 and Data.gift(daily, 10) == 10)
wait(240)
Data.save(daily)
local kept = table.clone(records[Config.DataKeyPrefix .. daily.UserId])
kept.lock = nil
wait(5 * DAY)
local again = join(kept)
assert(math.abs(again.profile.rewards.double - 360) < 2 and Data.addFeathers(again, 10) == 20)
wait(359)
assert(Data.addFeathers(again, 10) == 20)
wait(3)
assert(Data.addFeathers(again, 10) == 10 and Data.rewards(again).double == 0 and Data.rewards(again).group)
assert(Rewards.read({ double = -5 }).double == 0 and Rewards.read({ double = 1e9 }).double == 3600)
assert(ask(new, "group") == nil and notices[new] ~= nil)

-- Friends in the server: 10% each on climbs, at most 30%, never on prizes.
local a = join()
assert(a.profile.friends == 0 and Data.addFeathers(a, 10) == 10)
local others = {}
for i = 1, 4 do
	others[i] = join(nil, { a })
	assert(a.profile.friends == i and others[i].profile.friends == 1)
	assert(Data.addFeathers(a, 10) == 10 + math.min(i, 3), i)
end
assert(math.abs(Data.featherRate(a) - 1.3) < 1e-9 and Data.gift(a, 100) == 100)
Service.playerRemoving(others[1])
Service.playerRemoving(others[2])
assert(a.profile.friends == 2 and Data.addFeathers(a, 100) == 120)

-- Sound: on and off became 100 and 0; odd volumes change nothing.
assert(Data.migrate({ settings = { sfx = false } }).settings.sfx == 0)
assert(Data.migrate({ settings = { sfx = true } }).settings.sfx == 100)
Data.setSetting(a, "music", 35)
Data.setSetting(a, "sfx", 500)
assert(a.profile.settings.music == 35 and a.profile.settings.sfx == 100)
for _, odd in { true, "50", 0 / 0, {} } :: { any } do
	Data.setSetting(a, "music", odd)
	assert(a.profile.settings.music == 35)
end
Data.setSetting(a, "reduceMotion", 5)
assert(a.profile.settings.reduceMotion == false)

-- A damaged record never breaks a profile.
for _, bad in
	{ 5, "x", { taken = 3 }, { taken = { 1, 1, 99, "a" }, seconds = -4, gifts = 0 / 0, giftDay = "x" } } :: { any }
do
	local read = Rewards.read(bad)
	assert(read.seconds == 0 and read.gifts == 0 and read.giftDay == 0 and #read.taken <= 1)
end
-- The boards count playing time with the same clock, and Robux once per receipt, together with what it bought.
local buyer = join()
wait(120)
assert(Data.tops(buyer).time == 120 and Data.tops(buyer).season.time == 120)
Data.trueNoillirk(buyer)
assert(Data.receipt(buyer, "r1", "HintPeek", 25) and Data.receipt(buyer, "r1", "HintPeek", 25))
assert(Data.receipt(buyer, "r2", "SkipPrompt", 40))
assert(
	Data.get(buyer).tokens.HintPeek == 1
		and Data.tops(buyer).robux == 65
		and Data.tops(buyer).season.robux == 65
)
Data.passSpent(buyer, "DoubleCoins", 199)
Data.passSpent(buyer, "DoubleCoins", 199)
assert(Data.tops(buyer).robux == 264)
Data.save(buyer)
local stored = records[Config.DataKeyPrefix .. buyer.UserId].tops
assert(stored.robux == 264 and stored.trues == 1 and stored.passes.DoubleCoins and stored.season.robux == 264)
-- Over the end of a month only the total stays.
wait(40 * DAY)
assert(Data.tops(buyer).season.robux == 0 and Data.tops(buyer).robux == 264)
print("Rewards: playtime, daily, egg, group, friends, volumes and saving passed")
