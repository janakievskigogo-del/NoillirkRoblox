--!strict
-- Each mascot shares its climb tier's perk. Ranked 1v1 keeps every tier cosmetic.

local Catalog = require(script.Parent.Catalog)

export type Perk = {
	name: string,
	text: string,
	feathers: number?, -- bonus share of the run's Feathers, paid at run end
	seconds: number?, -- extra seconds for this player on every prompt
	cushion: boolean?, -- Endless: one free pass; Classic/Daily: one +CUSHION_POINTS safety net
	shield: boolean?, -- Endless: absorbs the first balloon pop
	boost: number?, -- extra altitude share on answers worth >= boostFrom points
	boostFrom: number?,
	hint: boolean?, -- first letter of the #1 answer when <= HINT_SECONDS remain
}

local Perks = {
	CUSHION_POINTS = 16,
	HINT_SECONDS = 4,
	RANKED_NOTE = "Cosmetic only in Ranked 1v1",
}

local BY_TIER: { [string]: Perk } = {
	GROUNDED = { name = "Starter Buoyancy", text = "Standard climb with your starter mascot" },
	TREETOP = { name = "Canopy Collector", text = "+5% bonus Feathers at run end", feathers = 0.05 },
	KITE = {
		name = "Tailwind",
		text = "+10% bonus Feathers and +2s on every prompt",
		feathers = 0.1,
		seconds = 2,
	},
	["CLOUD NINE"] = {
		name = "Cloud Cushion",
		text = "1 free pass per Endless climb, or one +16 pt safety net per run",
		cushion = true,
	},
	["JET STREAM"] = {
		name = "Jetstream Surge",
		text = "+10% altitude on Jet Stream or higher and +15% bonus Feathers",
		feathers = 0.15,
		boost = 0.1,
		boostFrom = 64,
	},
	["SKY HIGH"] = {
		name = "Skyward Shield",
		text = "Balloon Shield in Endless and +15% altitude on Sky High+",
		shield = true,
		boost = 0.15,
		boostFrom = 100,
	},
	["OVER THE MOON"] = {
		name = "Lunar Gravity",
		text = "Balloon Shield in Endless, +18% altitude on Sky High+ and +20% bonus Feathers",
		shield = true,
		boost = 0.18,
		boostFrom = 100,
		feathers = 0.2,
	},
	["TRUE NOILLIRK"] = {
		name = "Noillirk Blessing",
		text = "Balloon Shield in Endless, +25% altitude on Sky High+ and a Last-Second Hint (first letter)",
		shield = true,
		boost = 0.25,
		boostFrom = 100,
		hint = true,
	},
}

function Perks.forTier(id: string?): Perk
	return BY_TIER[id or ""] or BY_TIER.GROUNDED
end

function Perks.forMascot(id: string?): Perk
	return Perks.forTier(Catalog.mascot(id).rarity)
end

-- Ranked 1v1 has no room kind yet; the gate lives here so that mode only has to pass its kind.
function Perks.enabled(kind: string): boolean
	return kind ~= "Ranked"
end

return Perks
