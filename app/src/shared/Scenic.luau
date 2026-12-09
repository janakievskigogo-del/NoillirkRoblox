--!strict
-- Scenic landing guidance. The server nudges a climb's resting altitude *upward only* so the camera
-- never parks on a biome seam, and (for a brand-new player's first 15 minutes) into a showcase band
-- when the climb stops just short of one. Misses (no lift) never move.

local Scenic = {}

-- Biome boundary lines; must match client World/Bands first metres (tests/Scenic.spec checks it).
Scenic.BOUNDARIES = { 60, 450, 1000, 5000, 8000, 11500, 15000, 19000, 20000, 50000, 80000 }

-- Showcase views { low, high } in metres.
Scenic.SHOWCASE = {
	{ 80, 150 }, -- towering forest canopy
	{ 420, 620 }, -- full Village valley
	{ 1500, 2600 }, -- sunset peaks and cloud path
	{ 5000, 7000 }, -- high sunset clouds
	{ 12500, 14000 }, -- aurora sky
}

Scenic.NEW_PLAYER_SECONDS = 15 * 60
local SEAM = 40

-- Seam half-width: 40 m, but never more than 8% of the boundary, so a forest climb that stops near
-- the 60 m line moves a few metres instead of doubling.
function Scenic.seam(boundary: number): number
	return math.min(SEAM, boundary * 0.08)
end

-- Resting altitude after a climb from `from` to `to` (to > from), never below `to`.
function Scenic.rest(from: number, to: number, newPlayer: boolean): number
	if to <= from then
		return to
	end
	if newPlayer then
		-- Pull into the next showcase band when it is close: within a quarter of this climb (min 40 m).
		local reach = math.max(SEAM, (to - from) * 0.25)
		for _, band in Scenic.SHOWCASE do
			local low, high = band[1], band[2]
			if to >= low and to <= high then
				break
			elseif to < low and low - to <= reach then
				to = low + (high - low) * 0.15
				break
			end
		end
	end
	for _, boundary in Scenic.BOUNDARIES do
		local seam = Scenic.seam(boundary)
		if math.abs(to - boundary) < seam then
			to = boundary + seam
		end
	end
	return math.floor(to + 0.5)
end

return Scenic
