--!strict
-- Noillirk's one progressive altitude curve: cumulative effective points -> cumulative metres.
-- The server scores with it, and the client world, ruler and readout all draw from it, so a climb
-- always lands where the server says. Metres per point grow with height: a few metres per answer in
-- the forest, hundreds across the village and foothills, thousands for a Sky High near the
-- stratosphere. A perfect 7-round Classic run (700 pts) reaches 14,000 m; Endless keeps climbing at
-- ENDLESS_SLOPE metres per point with no cap below Config.MaxAltitude.

local AltitudeCurve = {}

-- Calibration anchors { points, metres }.
local ANCHORS = {
	{ 0, 0 },
	{ 64, 18 },
	{ 150, 250 },
	{ 250, 1100 },
	{ 400, 5200 },
	{ 500, 8600 },
	{ 700, 14000 },
}
local ENDLESS_SLOPE = 42
local LAST = ANCHORS[#ANCHORS]

-- Fritsch-Carlson monotone cubic tangents, so the curve never dips or overshoots between anchors.
local tangents: { number } = {}
do
	local n = #ANCHORS
	local secants = {}
	for i = 1, n - 1 do
		secants[i] = (ANCHORS[i + 1][2] - ANCHORS[i][2]) / (ANCHORS[i + 1][1] - ANCHORS[i][1])
	end
	tangents[1] = 0
	tangents[n] = ENDLESS_SLOPE -- joins the Endless line without a kink
	for i = 2, n - 1 do
		local a, b = secants[i - 1], secants[i]
		tangents[i] = if a * b <= 0 then 0 else 2 / (1 / a + 1 / b) -- harmonic mean keeps it monotone
	end
	for i = 1, n - 1 do
		local d = secants[i]
		local alpha, beta = tangents[i] / d, tangents[i + 1] / d
		local s = alpha * alpha + beta * beta
		if s > 9 then
			local t = 3 / math.sqrt(s)
			tangents[i], tangents[i + 1] = t * alpha * d, t * beta * d
		end
	end
end

-- Metres reached after `points` cumulative effective points.
function AltitudeCurve.altitude(points: number): number
	if points <= 0 then
		return 0
	elseif points >= LAST[1] then
		return LAST[2] + (points - LAST[1]) * ENDLESS_SLOPE
	end
	local i = 1
	while ANCHORS[i + 1][1] < points do
		i += 1
	end
	local x0, y0 = ANCHORS[i][1], ANCHORS[i][2]
	local h = ANCHORS[i + 1][1] - x0
	local t = (points - x0) / h
	local t2, t3 = t * t, t * t * t
	return (2 * t3 - 3 * t2 + 1) * y0
		+ (t3 - 2 * t2 + t) * h * tangents[i]
		+ (-2 * t3 + 3 * t2) * ANCHORS[i + 1][2]
		+ (t3 - t2) * h * tangents[i + 1]
end

-- Inverse: the cumulative effective points that reach `altitude` metres.
function AltitudeCurve.points(altitude: number): number
	if altitude <= 0 then
		return 0
	elseif altitude >= LAST[2] then
		return LAST[1] + (altitude - LAST[2]) / ENDLESS_SLOPE
	end
	local low, high = 0, LAST[1]
	for _ = 1, 40 do
		local mid = (low + high) / 2
		if AltitudeCurve.altitude(mid) < altitude then
			low = mid
		else
			high = mid
		end
	end
	return (low + high) / 2
end

-- Whole metres gained by adding `effectivePoints` at the current altitude (at least 1 for any answer).
function AltitudeCurve.gain(altitude: number, effectivePoints: number): number
	if effectivePoints <= 0 then
		return 0
	end
	local from = AltitudeCurve.points(altitude)
	return math.max(1, math.floor(AltitudeCurve.altitude(from + effectivePoints) - altitude + 0.5))
end

return AltitudeCurve
