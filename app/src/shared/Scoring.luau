--!strict
-- Noillirk scoring: bands, round multipliers, balloon loss and run titles. Pure Luau (Lune-testable).

export type Mode = "Crowd" | "Rare"
export type Band = { name: string, points: number }

local Scoring = {}

Scoring.Missed = { name = "Missed", points = 0 } :: Band

-- rank is the matched answer's place on the board (1 = most common); count is the board size.
function Scoring.band(mode: Mode, rank: number?, count: number): Band
	if not rank then
		return Scoring.Missed
	end
	if mode == "Crowd" then
		if rank == 1 then
			return { name = "Top Pick", points = 100 }
		elseif rank <= 3 then
			return { name = "Close Second", points = 75 }
		elseif rank <= 5 then
			return { name = "Popular", points = 50 }
		elseif rank <= 10 then
			return { name = "Known", points = 25 }
		end
		return { name = "Deep Cut", points = 10 }
	end
	if rank <= 5 then
		return { name = "Too Common", points = 10 }
	elseif rank == count then
		return { name = "Unicorn", points = 100 }
	end
	-- Ranks 6 .. count-1 split into thirds, rarer thirds earn more.
	local frac = (rank - 6) / math.max(count - 6, 1)
	if frac < 1 / 3 then
		return { name = "Familiar", points = 25 }
	elseif frac < 2 / 3 then
		return { name = "Offbeat", points = 50 }
	end
	return { name = "Rare Find", points = 75 }
end

-- Altitude gained for a matched answer. Crowd: #1 = 500 m down to 150 m at the bottom of the board.
-- Rare: the least-picked answer = 600 m down to 200 m for the most popular. A miss lifts nothing.
function Scoring.lift(mode: Mode, rank: number?, count: number): number
	if not rank then
		return 0
	end
	local t = if count > 1 then (rank - 1) / (count - 1) else 0 -- 0 = most picked, 1 = least picked
	if mode == "Crowd" then
		return math.floor(500 - 350 * t + 0.5)
	end
	return math.floor(200 + 400 * t + 0.5)
end

function Scoring.liftMultiplier(altitude: number): number
	if altitude <= 8000 then
		return 1
	elseif altitude <= 12000 then
		return 1 - (altitude - 8000) / 4000 * 0.5
	end
	return 0.5 - math.clamp((altitude - 12000) / 8000, 0, 1) * 0.2
end

function Scoring.awardedLift(
	mode: Mode,
	rank: number?,
	count: number,
	altitude: number,
	ceiling: number
): number
	local lift = Scoring.lift(mode, rank, count) * Scoring.liftMultiplier(altitude)
	return math.min(math.max(0, ceiling - altitude), math.floor(lift + 0.5))
end

function Scoring.multiplier(round: number): number
	if round <= 2 then
		return 1
	elseif round <= 5 then
		return 2
	elseif round <= 8 then
		return 3
	end
	return 4
end

-- Sky Climb: only an unlisted answer, a pass or a timeout pops a balloon.
function Scoring.popsBalloon(band: Band): boolean
	return band.points == 0
end

-- bands: the band names a player earned during the run.
function Scoring.titleFromCounts(mode: Mode, bands: { [string]: number }): string
	local top, bottom, total = 0, 0, 0
	local topName = if mode == "Crowd" then "Top Pick" else "Unicorn"
	for name, count in bands do
		total += count
		if name == topName then
			top += count
		elseif name == "Missed" or name == "Deep Cut" or name == "Too Common" then
			bottom += count
		end
	end
	local titles = if mode == "Crowd"
		then { "Hive Mind", "Crowd Surfer", "Good Instincts", "Wanderer", "Free Spirit" }
		else { "Unicorn Hunter", "Trailblazer", "Off the Path", "Middle Ground", "Follower" }
	if top >= 3 then
		return titles[1]
	elseif top >= 2 then
		return titles[2]
	elseif total > 0 and bottom / total < 0.3 then
		return titles[3]
	elseif total > 0 and bottom / total < 0.6 then
		return titles[4]
	end
	return titles[5]
end

function Scoring.title(mode: Mode, bands: { string }): string
	local counts = {}
	for _, name in bands do
		counts[name] = (counts[name] or 0) + 1
	end
	return Scoring.titleFromCounts(mode, counts)
end

return Scoring
