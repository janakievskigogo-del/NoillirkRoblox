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

-- Unknown ids fall back to the free mascot so a stale save never breaks rendering.
function Catalog.mascot(id: string?): any
	return byId[id or ""] or Config.Mascots[1]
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

function Catalog.purchasable(mascot: any): boolean
	return mascot.forSale ~= false and not mascot.vip
end

return Catalog
