--!strict

local AltitudeCurve = require(game:GetService("ReplicatedStorage").Shared.AltitudeCurve)

export type Band = {
	name: string,
	first: number,
	pixelsPerMeter: number,
	-- Optional slope change inside the band (from `at` metres on), without a new band name.
	knee: { at: number, pixelsPerMeter: number }?,
	bottom: string,
	top: string,
}

-- The quiet background sound of each zone.
local BEDS = {
	Fernhollow = "biome_fernhollow",
	["Timber Hall"] = "biome_timber_leafcrown",
	Leafcrown = "biome_timber_leafcrown",
	["Quilted Vale"] = "biome_quilted_vale",
	Cloudharbor = "biome_cloudharbor",
	Frostspire = "biome_frostspire",
	Stormreach = "biome_stormreach",
	["Aurora Veil"] = "biome_aurora_veil",
	["Velvet Deep"] = "biome_velvet_starwake",
	Starwake = "biome_velvet_starwake",
	Stratoveil = "biome_stratoveil_deep",
	["Lunar Reach"] = "biome_stratoveil_deep",
	["Deep Field"] = "biome_stratoveil_deep",
}

-- Track pixels = the original hand-tuned band layout (lower bands use more pixels per meter to give
-- nearby scenery room; each segment starts at the final pixel of its predecessor) PLUS a fixed number
-- of pixels per point on the shared AltitudeCurve. Every answer therefore scrolls the world by at
-- least its tier's points x PIXELS_PER_POINT, at 0 m, in the village, or past 20,000 m.
local PIXELS_PER_POINT = 8
-- Leafcrown runs 60 -> 450 m: dense upper canopy up to ~250 m, then the tall treetops thin out slowly
-- so the climber must gain real metres before the full Quilted Vale opens up at ~450-470 m. The village
-- band then takes up exactly the pixels left before 1,000 m, so every zone from Cloudharbor up (and the
-- lobby below 60 m) keeps its original track position.
local LEAFCROWN_PPM, LEAFCROWN_KNEE, LEAFCROWN_UPPER_PPM = 1.65, 250, 0.63
local VILLAGE_FIRST = 450
local TRACK_60_TO_1000 = 190 * 1.84 + 750 * 0.92 -- the original Leafcrown + Quilted Vale pixels
local VILLAGE_PPM = (
	TRACK_60_TO_1000
	- (LEAFCROWN_KNEE - 60) * LEAFCROWN_PPM
	- (VILLAGE_FIRST - LEAFCROWN_KNEE) * LEAFCROWN_UPPER_PPM
) / (1000 - VILLAGE_FIRST)
local Bands = {}
Bands.list = {
	{ name = "Fernhollow", first = 0, pixelsPerMeter = 92, bottom = "#98DFB6", top = "#D8F6DC" },
	{ name = "Timber Hall", first = 1, pixelsPerMeter = 6, bottom = "#98DFB6", top = "#C8F0D6" },
	{
		name = "Leafcrown",
		first = 60,
		pixelsPerMeter = LEAFCROWN_PPM,
		knee = { at = LEAFCROWN_KNEE, pixelsPerMeter = LEAFCROWN_UPPER_PPM },
		bottom = "#B6E8CC",
		top = "#BFE6F2",
	},
	{ name = "Quilted Vale", first = VILLAGE_FIRST, pixelsPerMeter = VILLAGE_PPM, bottom = "#BFE6F2", top = "#C9DDE8" },
	{ name = "Cloudharbor", first = 1000, pixelsPerMeter = 0.196, bottom = "#B9C7D2", top = "#86B6D0" },
	{ name = "Frostspire", first = 5000, pixelsPerMeter = 0.333, bottom = "#9FC0D3", top = "#566B8C" },
	{ name = "Stormreach", first = 8000, pixelsPerMeter = 0.108, bottom = "#5B6E8C", top = "#31344D" },
	-- Same slope as Stormreach, so these split it for callouts without moving any track pixel.
	{ name = "Aurora Veil", first = 11500, pixelsPerMeter = 0.108, bottom = "#31344D", top = "#24285A" },
	{ name = "Velvet Deep", first = 15000, pixelsPerMeter = 0.108, bottom = "#24285A", top = "#16192E" },
	{ name = "Starwake", first = 19000, pixelsPerMeter = 0.095, bottom = "#34354D", top = "#16192E" },
	{ name = "Stratoveil", first = 20000, pixelsPerMeter = 0.0257, bottom = "#23417D", top = "#514277" },
	{ name = "Lunar Reach", first = 50000, pixelsPerMeter = 0.0233, bottom = "#514277", top = "#262C50" },
	{ name = "Deep Field", first = 80000, pixelsPerMeter = 0.045, bottom = "#262C50", top = "#16192E" },
} :: { Band }

-- Track pixels from a band's first metre to `altitude` (inside that band).
local function within(band: Band, altitude: number): number
	local knee = band.knee
	if knee and altitude > knee.at then
		return (knee.at - band.first) * band.pixelsPerMeter + (altitude - knee.at) * knee.pixelsPerMeter
	end
	return (altitude - band.first) * band.pixelsPerMeter
end

local offsets = { 0 }
for i = 2, #Bands.list do
	offsets[i] = offsets[i - 1] + within(Bands.list[i - 1], Bands.list[i].first)
end

function Bands.index(altitude: number): number
	for i = #Bands.list, 2, -1 do
		if altitude >= Bands.list[i].first then
			return i
		end
	end
	return 1
end

-- The background sound at an altitude.
function Bands.bed(altitude: number): string
	return BEDS[Bands.list[Bands.index(altitude)].name]
end

function Bands.altitudeToPixels(altitude: number): number
	local i = Bands.index(altitude)
	local band = Bands.list[i]
	return offsets[i] + within(band, math.max(0, altitude)) + AltitudeCurve.points(altitude) * PIXELS_PER_POINT
end

-- Anti-stall cloud clearance. The thin cloud ribbon between the valley and the sunset mountains sweeps
-- across the middle of the screen between ~960 and ~1,080 m, so a climb never comes to REST there: any
-- resting altitude in [CLEAR_FROM, CLEAR_TO) is shown from CLEAR_TO, just past the ribbon, with the
-- mountains open ahead. Presentation only: the server altitude, score and readout are unchanged.
Bands.CLEAR_FROM = 960
Bands.CLEAR_TO = 1120

-- The altitude the world camera rests at for a climb that stops at `altitude`.
function Bands.restAltitude(altitude: number): number
	if altitude >= Bands.CLEAR_FROM and altitude < Bands.CLEAR_TO then
		return Bands.CLEAR_TO
	end
	return altitude
end

function Bands.restPixels(altitude: number): number
	return Bands.altitudeToPixels(Bands.restAltitude(altitude))
end

-- Inverse of altitudeToPixels (monotone), so the camera can glide in pixel space.
function Bands.pixelsToAltitude(pixels: number): number
	if pixels <= 0 then
		return 0
	end
	local low, high = 0, 110000
	for _ = 1, 48 do
		local mid = (low + high) / 2
		if Bands.altitudeToPixels(mid) < pixels then
			low = mid
		else
			high = mid
		end
	end
	return (low + high) / 2
end

return Bands
