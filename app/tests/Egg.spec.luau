-- lune run tests/Egg.spec
-- The Cracked Egg on the real server code: who starts in it, what counts as a game, when it opens, and what a
-- player who has not opened it can and cannot join.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local function noop() end

local records: { [string]: any } = {}
local arrive: (any) -> ()
local present: { any } = {}
local players: { [string]: any } = {
	PlayerRemoving = { Connect = noop },
	PlayerAdded = {
		Connect = function(_, load)
			arrive = load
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
local notices: { [any]: string } = {}
local seen: { [any]: any } = {} -- the lobby info each player was last sent
local codes: { [any]: string } = {} -- the code of the room each player is in
local remotes = setmetatable({}, {
	__index = function(_, name: string)
		return {
			FireClient = function(_, player: any, value: any, extra: any)
				if name == "Notice" then
					notices[player] = value
				elseif name == "Profile" then
					player.profile = value
				elseif value == "HomeInfo" then
					seen[player] = extra
				elseif name == "State" and extra and extra.code then
					codes[player] = extra.code
				end
			end,
		}
	end,
})
local services = {
	Players = players,
	ReplicatedStorage = {},
	ServerStorage = {},
	RunService = {
		IsStudio = function()
			return false
		end,
	},
	HttpService = {
		GenerateGUID = function()
			return "write"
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
local modules: { [string]: any } = { Remotes = remotes }
modules.Prompts = { Labels = {}, resolve = noop }
modules.PromptDeck = {
	new = function()
		return { draw = noop }
	end,
	record = noop,
	sanitize = function()
		return {}
	end,
}
local tree = setmetatable({}, {
	__index = function(_, name: string)
		return name
	end,
})
services.ReplicatedStorage = {
	WaitForChild = function()
		return tree
	end,
	Shared = tree,
}
services.ServerStorage = tree
local function load(name: string, path: string): any
	local env: { [string]: any } = table.clone(roblox) :: any
	env.game = {
		JobId = "job",
		PlaceId = 1,
		BindToClose = noop,
		GetService = function(_, service: string)
			return (services :: any)[service] or {}
		end,
	}
	env.task, env.warn = taskMock, print
	env.Instance = { -- leaderstats only
		new = function()
			return {}
		end,
	}
	env.workspace = {
		GetServerTimeNow = function()
			return 100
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
Config.StudioEgg = 4 -- the Studio shortcut must never reach a live server (IsStudio is false here)
local Data = load("DataService", "src/server/DataService.luau")
local Ranked = load("RankedService", "src/server/RankedService.luau")
local Shop = load("ShopService", "src/server/ShopService.luau")
local Rounds = load("RoundService", "src/server/RoundService.luau")
Ranked.start(Rounds.busy, Rounds.startRanked)
Data.start()

local nextId = 0
type Extra = { [string]: any }
local function join(record: Extra?): any
	nextId += 1
	local player: any =
		{ Name = "P" .. nextId, DisplayName = "P" .. nextId, UserId = nextId, Parent = players }
	player.friends = {}
	function player:FindFirstChild() end
	function player:IsFriendsWithAsync(id: number): boolean
		return player.friends[id] == true
	end
	if record then
		records[Config.DataKeyPrefix .. nextId] = record
	end
	table.insert(present, player)
	taskMock.spawn(arrive, player)
	return player
end
local function finish(player: any)
	Data.finishRun(player, "Crowd", 100, 50, false)
end
-- Tries something and returns what the server told the player, if anything.
local function told(player: any, run: () -> ()): string?
	notices[player] = nil
	run()
	return notices[player]
end

-- A first visit starts in the egg, and the saved record keeps it there on the next visit.
local new = join()
assert(new.profile.egg == 0 and new.profile.equippedMascot == "CrackedEgg" and not Data.hatched(new))
assert(records[Config.DataKeyPrefix .. new.UserId].egg == 0)
local back = join({ egg = 2, feathers = 5 })
assert(back.profile.egg == 2 and back.profile.equippedMascot == "CrackedEgg2")

-- Anyone saved before the egg existed keeps their pet and everything open, however little they had played.
local old = join({ feathers = 0 })
assert(Data.hatched(old) and old.profile.equippedMascot == "Capybara")

-- Balloons: everyone has the Classics. The first six are gone: what they cost comes back once, and whoever wore one wears
-- the Classics. Anything still sold stays owned and worn, The Crew too for whoever got it while it was free.
assert(new.profile.equippedSkin == "Classics" and old.profile.equippedSkin == "Classics")
local wearer = join({
	schema = 3,
	feathers = 100,
	ownedSkins = { "Sunrise", "Mint", "Starlight", "Mint" },
	equippedSkin = "Mint",
})
assert(
	wearer.profile.equippedSkin == "Classics" and table.concat(wearer.profile.ownedSkins, " ") == "Classics"
)
local crewed = join({ schema = 3, feathers = 5, ownedSkins = { "Crew" }, equippedSkin = "Crew" })
assert(crewed.profile.equippedSkin == "Crew" and crewed.profile.feathers == 5)
assert(wearer.profile.feathers == 100 + 7500 + 50000)
local again =
	Data.migrate(Data.migrate({ schema = 3, feathers = 100, ownedSkins = { "Grape", "Ember", "Polka" } }))
assert(again.feathers == 100 + 12500 + 20000 + 30000 and #again.ownedSkins == 1)
local bomber = join({
	schema = 3,
	feathers = 5,
	ownedSkins = { "Crew", "Sunrise", "ShortFuse", "Puffers" },
	equippedSkin = "ShortFuse",
})
assert(bomber.profile.equippedSkin == "ShortFuse" and bomber.profile.feathers == 5)
assert(table.concat(bomber.profile.ownedSkins, " ") == "Classics Crew Puffers ShortFuse")

-- Three finished climbs, in order. It cannot be opened early, and a fourth climb changes nothing.
for games = 1, 3 do
	Data.hatch(new)
	assert(not Data.hatched(new), "opened early")
	finish(new)
	assert(Data.pet(Data.get(new)) == "CrackedEgg" .. games)
end
finish(new)
assert(Data.get(new).egg == 3 and not Data.hatched(new))
Data.hatch(new)
assert(Data.hatched(new) and new.profile.equippedMascot == "Capybara")
finish(new)
Data.hatch(new)
assert(Data.get(new).egg == 4)

-- Closed until it hatches: shop, Ranked, Daily and starting rooms.
local egg, friend, stranger = join(), join({ feathers = 0 }), join({ feathers = 0 })
local room = { scoring = "Crowd", length = 7, topic = "All", seconds = 25 }
Data.get(egg).feathers = 1000000
assert(told(egg, function()
	Shop.buy(egg, "Mascot", "SkyFrog")
end))
assert(Data.get(egg).feathers == 1000000 and #Data.get(egg).ownedMascots == 1)
assert(told(egg, function()
	Ranked.request(egg, "queue")
end) and not Ranked.inQueue(egg))
for _, kind in { "Daily", "Party", "Public", "Private" } do
	assert(told(egg, function()
		Rounds.join(egg, kind, room)
	end) and not Rounds.busy(egg), kind)
end

-- A friend's open room can be joined; a stranger's cannot, unless they share its code.
Rounds.join(friend, "Public", room)
Rounds.join(stranger, "Public", room)
assert(Rounds.busy(friend) and Rounds.busy(stranger))
egg.friends[friend.UserId] = true
local info = seen[egg]
local ids: { [string]: number } = {}
for _, open in info.rooms do
	ids[open.host] = open.id
	assert(#open.members == 1)
end
assert(told(egg, function()
	Rounds.joinRoom(egg, ids[stranger.DisplayName])
end) and not Rounds.busy(egg), "joined a stranger")
Rounds.joinRoom(egg, ids[friend.DisplayName])
assert(Rounds.busy(egg), "could not join a friend")
local guest = join()
Rounds.joinCode(guest, codes[stranger])
assert(Rounds.busy(guest), "could not join by code")
print("Cracked Egg: new and old players, three games, opening, locks and joining friends passed")
