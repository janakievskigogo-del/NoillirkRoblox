--!strict
-- lune run tests/ShopPrices.spec
-- Buying pets through the server's ShopService charges each pet's catalog price exactly: the four prestige
-- pets cost their raised prices, one Feather short is refused, and a bought pet is owned and worn.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local notices: { string } = {}
local profiles = 0
local data: { [string]: any } = {}
local modules: { [string]: any } = {
	["src/server/DataService"] = {
		get = function()
			return data
		end,
		hatched = function()
			return true
		end,
		sendProfile = function()
			profiles += 1
		end,
	},
	["src/shared/Remotes"] = {
		Notice = {
			FireClient = function(_, _player: any, text: string)
				table.insert(notices, text)
			end,
		},
	},
}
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
		local env: { [string]: any } = { Color3 = roblox.Color3, script = module, require = load }
		env.game = {
			GetService = function()
				return {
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
local ShopService = load(node("src/server/ShopService"))
local player = {}

local function fresh(feathers: number)
	data = {
		feathers = feathers,
		ownedMascots = { "Capybara" },
		ownedSkins = { "Sunrise" },
		ownedEmotes = {},
		emoteBar = {},
		equippedMascot = "Capybara",
	}
	table.clear(notices)
end

local PRICES = {
	Macaw = 30000,
	Phoenix = 100000,
	MoonFisher = 130000,
	VoidCore = 150000,
	-- Their tier-mates keep the tier prices.
	HotAirBalloon = 25000,
	SkyWhale = 90000,
	BoneDragon = 120000,
}
for id, price in PRICES do
	fresh(price - 1)
	ShopService.buy(player, "Mascot", id)
	assert(data.feathers == price - 1, `{id}: one Feather short keeps the balance`)
	assert(not table.find(data.ownedMascots, id), `{id}: one Feather short is refused`)
	assert(notices[1] == "Not enough Feathers yet", `{id}: the player hears why`)

	fresh(price + 7)
	ShopService.buy(player, "Mascot", id)
	assert(data.feathers == 7, `{id} costs exactly {price} Feathers (left {data.feathers})`)
	assert(table.find(data.ownedMascots, id) and data.equippedMascot == id, `{id} is owned and worn`)
	assert(#notices == 0, `{id}: no notice on a good purchase`)

	-- Owned: buying again charges nothing, and equipping swaps freely.
	ShopService.buy(player, "Mascot", id)
	assert(data.feathers == 7, `{id}: an owned pet is never charged twice`)
	ShopService.equip(player, "Mascot", "Capybara")
	assert(data.equippedMascot == "Capybara", `{id}: equipping another pet works`)
	ShopService.equip(player, "Mascot", id)
	assert(data.equippedMascot == id, `{id}: equipping it again works`)
end

-- The catalog the Shop shows is the catalog the server charges.
for _, mascot in Config.Mascots do
	if PRICES[mascot.id] then
		assert(mascot.price == PRICES[mascot.id], `{mascot.id} shows {PRICES[mascot.id]} in the Shop`)
	end
end
assert(profiles > 0, "purchases send the updated profile")

print("ShopPrices: Macaw 30,000, Phoenix 100,000, Moon Fisher 130,000 and Void Core 150,000 charged exactly")
