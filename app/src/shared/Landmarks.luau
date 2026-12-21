--!strict
-- Biome and gate milestones, shared by the ruler and the server. The ruler labels only these heights (every other
-- interval is a plain tick). The first time a run climbs past one, the server credits its small Feather `bonus`
-- to that run, and the ruler flashes the milestone gold and floats the bonus up beside the pet. They never change
-- the points or altitude math, which follow AltitudeCurve (700 pts = 14,000 m).

export type Landmark = { name: string, height: number, bonus: number }

local Landmarks: { Landmark } = {
	{ name = "Village", height = 500, bonus = 25 },
	{ name = "Foothills", height = 1000, bonus = 25 },
	{ name = "Frostspire", height = 5000, bonus = 50 },
	{ name = "Stormreach", height = 10000, bonus = 50 },
	{ name = "Stratoveil", height = 25000, bonus = 75 },
	{ name = "Starfall", height = 50000, bonus = 100 },
	{ name = "Moon Gate", height = 100000, bonus = 150 },
}

return Landmarks
