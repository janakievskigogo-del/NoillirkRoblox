--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local shared = {
	Config = luau.load(fs.readFile("src/shared/Config.luau"), {
		environment = { Color3 = roblox.Color3 },
	})(),
	Ranked = require("../src/shared/Ranked"),
	Rewards = require("../src/shared/Rewards"),
	Tops = require("../src/shared/Tops"),
	Remotes = {},
}
local services = {
	ReplicatedStorage = {
		WaitForChild = function()
			return shared
		end,
	},
	RunService = {
		IsStudio = function()
			return false
		end,
	},
	DataStoreService = {},
	HttpService = {},
	Players = {},
}
local DataService = luau.load(fs.readFile("src/server/DataService.luau"), {
	debugName = "DataService",
	environment = {
		game = {
			JobId = "migration-spec",
			GetService = function(_, name)
				return assert(services[name])
			end,
		},
		require = function(module)
			return module
		end,
		-- DataService keeps each player's recent prompt ids through PromptDeck (a sibling module).
		script = { Parent = { PromptDeck = require("../src/server/PromptDeck") } },
	},
})()

local retired = "PaperPlane"
local starter = shared.Config.Mascots[1].id
local current = shared.Config.Mascots[2].id
local raw = {
	schema = 2,
	feathers = 1540,
	ownedMascots = { retired, retired, current, "UnknownMascot" },
	equippedMascot = retired,
	daily = { day = 20791, round = 3, perkMascot = retired, done = false },
}
local migrated = DataService.migrate(raw)
assert(migrated.feathers == 26540, "The last catalog price is refunded once, even with duplicate ownership")
assert(
	#migrated.ownedMascots == 2
		and migrated.ownedMascots[1] == starter
		and migrated.ownedMascots[2] == current
)
assert(migrated.equippedMascot == starter, "A removed selection falls back to the free mascot")
assert(
	migrated.daily.perkTier == "KITE" and migrated.daily.perkMascot == nil,
	"An unfinished Daily keeps the retired mascot's KITE perk tier"
)
assert(raw.feathers == 1540 and #raw.ownedMascots == 4, "Migration leaves the input record intact")

local reloaded = DataService.migrate(migrated)
assert(reloaded.feathers == migrated.feathers and #reloaded.ownedMascots == 2)
assert(reloaded.equippedMascot == starter)
assert(reloaded.daily.perkTier == "KITE" and reloaded.daily.round == 3)

local legacy = DataService.migrate({
	coins = 19,
	ownedMascots = { retired, current },
	equippedMascot = current,
})
assert(legacy.feathers == 19 * shared.Config.FeathersPerCoin + 25000 and legacy.legacyCoins == 19)
assert(legacy.equippedMascot == current, "A valid owned selection survives the refund")

local unowned = DataService.migrate({ schema = 2, feathers = 41, equippedMascot = retired })
assert(unowned.feathers == 41 and unowned.equippedMascot == starter)

print(
	"Retired mascot refund, catalog filtering, equipped fallback, Daily perk tier and repeat-load idempotence passed"
)

-- Flying Squirrel was retired: an equipped copy falls back to the starter, Squirrel still loads.
local squirrelSave = DataService.migrate({
	schema = 2,
	feathers = 100,
	ownedMascots = { "FlyingSquirrel", "Squirrel" },
	equippedMascot = "FlyingSquirrel",
})
assert(squirrelSave.equippedMascot == starter, "Retired Flying Squirrel falls back to the starter mascot")
assert(table.find(squirrelSave.ownedMascots, "Squirrel"), "The regular Squirrel stays owned")
assert(not table.find(squirrelSave.ownedMascots, "FlyingSquirrel"), "Flying Squirrel leaves the inventory")
assert(squirrelSave.feathers == 15100, "Flying Squirrel is refunded once")
local squirrelEquipped = DataService.migrate({
	schema = 2,
	ownedMascots = { "Squirrel" },
	equippedMascot = "Squirrel",
})
assert(squirrelEquipped.equippedMascot == "Squirrel", "An equipped regular Squirrel survives")
print("Retired Flying Squirrel fallback and regular Squirrel save passed")

-- Prompt themes are gone: what they cost comes back, once.
local themed = DataService.migrate({
	schema = 3,
	feathers = 100,
	ownedThemes = { "Parchment", "Meadow", "Candy", "Meadow" },
	equippedTheme = "Meadow",
})
assert(themed.feathers == 40100, "Bought themes are refunded")
assert((themed :: any).ownedThemes == nil and (themed :: any).equippedTheme == nil, "The record drops them")
assert(DataService.migrate(themed).feathers == 40100, "The refund is paid once")
print("Retired themes refund passed")

-- The first twelve emotes are gone: what they cost comes back, once, and the bar fills up with what is owned.
local free = {}
for _, emote in shared.Config.Emotes do
	if emote.price == 0 then
		table.insert(free, emote.id)
	end
end
assert(#free == shared.Config.EmoteBarSize, "The free emotes fill a first bar")
local acted = DataService.migrate({
	schema = 3,
	feathers = 100,
	ownedEmotes = { "GG", "Hehehe", "Wow", "Bravo", "LetsGo", "Bravo", "Tomato" },
	emoteBar = { "Wow", "Tomato", "Hehehe", "GG" },
})
assert(acted.feathers == 35100, `Bought emotes are refunded once each: {acted.feathers}`)
for _, id in acted.ownedEmotes do
	assert(id ~= "Wow" and id ~= "Hehehe" and id ~= "Bravo" and id ~= "LetsGo", id .. " is gone")
end
assert(table.find(acted.ownedEmotes, "Tomato"), "The new ones stay")
assert(acted.emoteBar[1] == "Tomato" and acted.emoteBar[2] == "GG" and #acted.emoteBar == 4)
local again = DataService.migrate(acted)
assert(again.feathers == 35100, "The refund is paid once")
assert(table.concat(again.emoteBar, ",") == table.concat(acted.emoteBar, ","), "The bar stays as it was")
local bare = DataService.migrate({ schema = 3, ownedEmotes = { "GG" }, emoteBar = {} })
assert(#bare.emoteBar == 0, "A bar emptied on purpose stays empty")
local fresh = DataService.migrate({ schema = 3 })
assert(table.concat(fresh.emoteBar, ",") == table.concat(free, ","), "New players start with the free four")
print("Retired emotes refund and bar passed")
