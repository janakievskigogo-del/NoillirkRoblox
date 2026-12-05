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
		ids = { "FlyingSquirrel", "Bumblebee", "Balloon", "Monarch", "MossTurtle" },
	},
	{
		rarity = "KITE",
		price = 25000,
		ids = { "Macaw", "HotAirBalloon", "Dragonfly", "Owl", "NimbusAlpaca" },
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
		ids = { "VoidCore", "MoonFisher", "BoneDragon", "StarAngler", "RedBalloon" },
	},
	{
		rarity = "TRUE NOILLIRK",
		price = 250000,
		ids = { "NoillirkPrime", "AstralSovereign", "TungTungSahur" },
	},
}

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
local balloonAssisted =
	{ Capybara = true, Krill = true, SkyFrog = true, Snail = true, Squirrel = true, MossTurtle = true }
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
			assert(mascot.price > 0 and mascot.price == price, `Expected tier price {price} for {id}`)
		end
	end
end
assert(#Config.Mascots == index, `Expected {index} mascots, got {#Config.Mascots}`)
assert(byId.FlyingSquirrel.flight == "gliding", "Flying Squirrel must glide")
assert(byId.RedBalloon.forSale == false, "Red Balloon must remain a showcase")
assert(byId.AstralSovereign.forSale == false, "Astral Sovereign must remain an unlock")
assert(byId.TungTungSahur.vip, "Tung-Tung Sahur must remain VIP")
assert(byId.NoillirkPrime.forSale ~= false and not byId.NoillirkPrime.vip, "Noillirk Prime must be buyable")

print(`Catalog: {index} mascots verified`)
