--!strict
-- lune run tests/Catalog.spec

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

-- Lune provides Roblox datatypes as imports instead of globals.
local loadConfig = luau.load(fs.readFile("src/shared/Config.luau"), {
	debugName = "Config",
	environment = { Color3 = roblox.Color3 },
})
local Config = loadConfig()

type Tier = { rarity: string, price: number, ids: { string } }
local roster: { Tier } = {
	{
		rarity = "GROUNDED",
		price = 6000,
		ids = { "Capybara", "Krill", "SkyFrog", "Snail", "Ladybug", "Squirrel" },
	},
	{
		rarity = "TREETOP",
		price = 15000,
		ids = { "Bumblebee", "Balloon", "Monarch", "MossTurtle" },
	},
	{
		rarity = "KITE",
		price = 25000,
		ids = { "HotAirBalloon", "Dragonfly", "Owl", "NimbusAlpaca", "Macaw" },
	},
	{
		rarity = "CLOUD NINE",
		price = 40000,
		ids = { "GoldenEagle", "Stork", "Airship", "JellyPuff", "Axolotl", "CloudShiba", "PrismOwl" },
	},
	{
		rarity = "JET STREAM",
		price = 60000,
		ids = { "Satellite", "Thundercloud", "FlyingSaucer", "Albatross", "SolarKoi" },
	},
	{ rarity = "SKY HIGH", price = 90000, ids = { "Phoenix", "SkyWhale", "SkyDragon", "CometGecko" } },
	{
		rarity = "OVER THE MOON",
		price = 120000,
		ids = { "BoneDragon", "StarAngler", "RedBalloon", "MoonFisher", "VoidCore" },
	},
	{
		rarity = "TRUE NOILLIRK",
		price = 250000,
		ids = { "NoillirkPrime", "AstralSovereign", "TungTungSahur" },
	},
}

-- Prestige pets: exact prices above the rest of their tier, each keeping its tier.
local PRESTIGE = { Macaw = 30000, Phoenix = 100000, MoonFisher = 130000, VoidCore = 150000 }

local knownRarities = {}
for _, rarity in Config.Rarities do
	knownRarities[rarity.id] = true
end

local byId = {}
local validFlights = {
	balloon_assisted = true,
	winged = true,
	gliding = true,
	jet = true,
	magical = true,
	hovering = true,
	other_self_flying = true,
}
local balloonAssisted = {
	Capybara = true,
	Krill = true,
	SkyFrog = true,
	Snail = true,
	Squirrel = true,
	MossTurtle = true,
	Axolotl = true,
}
for _, mascot in Config.Mascots do
	assert(not byId[mascot.id], `Duplicate mascot id {mascot.id}`)
	assert(knownRarities[mascot.rarity], `Unknown rarity {mascot.rarity} for {mascot.id}`)
	assert(validFlights[mascot.flight], `Invalid flight class for {mascot.id}: {mascot.flight}`)
	assert(
		(mascot.flight == "balloon_assisted") == (balloonAssisted[mascot.id] == true),
		`Unexpected balloon bundle for {mascot.id}`
	)
	byId[mascot.id] = mascot
end

local starter = Config.Mascots[1]
assert(starter and starter.id == "Capybara" and starter.price == 0, "Capybara must be the free first mascot")

local index = 0
for _, tier in roster do
	local rarity, price, ids = tier.rarity, tier.price, tier.ids
	for _, id in ids do
		index += 1
		local mascot = assert(byId[id], `Missing mascot {id}`)
		assert(Config.Mascots[index] == mascot, `Expected {id} at roster index {index}`)
		assert(mascot.rarity == rarity, `Expected {rarity} for {id}`)
		if id ~= "Capybara" and mascot.forSale ~= false and not mascot.vip then
			local expected = PRESTIGE[id] or price
			assert(mascot.price > 0 and mascot.price == expected, `Expected price {expected} for {id}`)
		end
	end
end
assert(#Config.Mascots == index, `Expected {index} mascots, got {#Config.Mascots}`)
assert(byId.RedBalloon.forSale == false, "Red Balloon must remain a showcase")
assert(byId.AstralSovereign.forSale == false, "Astral Sovereign must remain an unlock")
assert(byId.TungTungSahur.vip, "Tung-Tung Sahur must remain VIP")
assert(byId.NoillirkPrime.forSale ~= false and not byId.NoillirkPrime.vip, "Noillirk Prime must be buyable")
for id, price in PRESTIGE do
	local mascot = byId[id]
	assert(mascot.forSale ~= false and not mascot.vip, `{id} must be buyable for Feathers`)
	assert(mascot.price == price, `{id} costs exactly {price}`)
end
assert(byId.Macaw.rarity == "KITE", "Macaw stays a Kite pet")
-- Macaw and Void Core close their tiers on the shelf; the Phoenix opens Sky High.
for _, id in { "Macaw", "VoidCore" } do
	local at = table.find(Config.Mascots, byId[id]) :: number
	local following = Config.Mascots[at + 1]
	assert(following == nil or following.rarity ~= byId[id].rarity, `{id} is the last pet of its tier`)
end
do
	local at = table.find(Config.Mascots, byId.Phoenix) :: number
	assert(Config.Mascots[at - 1].rarity ~= "SKY HIGH", "Phoenix is the first Sky High pet")
end

print(`Catalog: {index} mascots verified`)
