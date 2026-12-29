--!strict
-- Mascot catalog lookups shared by server and client.

local Config = require(script.Parent.Config)

local Catalog = {}

local byId: { [string]: any } = {}
for _, mascot in Config.Mascots do
	byId[mascot.id] = mascot
end
local rarityRank: { [string]: number } = {}
for i, rarity in Config.Rarities do
	rarityRank[rarity.id] = i
end

-- The starter pet before it hatches. It is never owned, sold or saved: DataService shows it in place of the equipped
-- pet. Its id carries how far it has cracked: "CrackedEgg", then "CrackedEgg1" to "CrackedEgg3".
local EGG = {
	id = "CrackedEgg",
	flight = "balloon_assisted",
	name = "Cracked Egg",
	rarity = "GROUNDED",
	price = 0,
	forSale = false,
	color = Color3.fromHex("#F6E6C8"),
	stageScale = 1.1,
	trail = { Color3.fromHex("#FFFAF0"), Color3.fromHex("#E2C59C") },
	blurb = "Something in there is wide awake.",
	motif = "leaves",
	vip = false,
}

function Catalog.isEgg(id: string?): boolean
	return id ~= nil and string.sub(id, 1, #EGG.id) == EGG.id
end

function Catalog.eggId(games: number): string
	return if games > 0 then EGG.id .. games else EGG.id
end

-- Unknown ids fall back to the free mascot so a stale save never breaks rendering.
function Catalog.mascot(id: string?): any
	return byId[id or ""] or (if Catalog.isEgg(id) then EGG else Config.Mascots[1])
end

-- 1 = GROUNDED. Spectacle (trail size, rings) scales with rank.
function Catalog.rank(rarity: string?): number
	return rarityRank[rarity or ""] or 1
end

function Catalog.mark(rarity: string?): string
	local rarityDef = Config.Rarities[Catalog.rank(rarity)]
	return `{rarityDef.mark} {rarityDef.id}`
end

function Catalog.color(rarity: string?): Color3
	return Color3.fromHex(Config.Rarities[Catalog.rank(rarity)].color)
end

function Catalog.prismatic(rarity: string?): boolean
	return rarity == "TRUE NOILLIRK"
end

-- The starter pet stays with its player, and a game pass pet belongs to the pass.
function Catalog.tradable(id: string): boolean
	local mascot = byId[id]
	return mascot ~= nil and mascot ~= Config.Mascots[1] and not mascot.vip
end

function Catalog.purchasable(mascot: any): boolean
	return mascot.forSale ~= false and not mascot.vip
end

return Catalog
