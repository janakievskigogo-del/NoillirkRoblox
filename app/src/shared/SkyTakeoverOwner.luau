--!strict
local Owner = {}

local TIERS: { [string]: number } = {
	["GROUNDED"] = 1,
	["TREETOP"] = 2,
	["KITE"] = 3,
	["CLOUD NINE"] = 4,
	["JET STREAM"] = 5,
	["SKY HIGH"] = 6,
	["OVER THE MOON"] = 7,
	["TRUE NOILLIRK"] = 8,
}

export type Climber = { userId: number, rarity: string, points: number, submittedAt: number? }

function Owner.select(climbers: { Climber }): number?
	local best: Climber? = nil
	for _, climber in climbers do
		if climber.points > 0 then
			local tier = TIERS[climber.rarity] or TIERS.GROUNDED
			local time = climber.submittedAt or math.huge
			local bestTier = if best then TIERS[best.rarity] or TIERS.GROUNDED else 0
			local bestTime = if best then best.submittedAt or math.huge else math.huge
			if
				not best
				or climber.points > best.points
				or (
					climber.points == best.points
					and (
						tier > bestTier
						or (
							tier == bestTier
							and (time < bestTime or (time == bestTime and climber.userId < best.userId))
						)
					)
				)
			then
				best = climber
			end
		end
	end
	return if best then best.userId else nil
end

return Owner
