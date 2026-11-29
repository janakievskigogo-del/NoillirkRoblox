--!strict

local AltitudeCurve = require(game:GetService("ReplicatedStorage").Shared.AltitudeCurve)

export type Band = { name: string, first: number, pixelsPerMeter: number, bottom: string, top: string }

-- Track pixels = the original hand-tuned band layout (lower bands use more pixels per meter to give
-- nearby scenery room; each segment starts at the final pixel of its predecessor) PLUS a fixed number
-- of pixels per point on the shared AltitudeCurve. Every answer therefore scrolls the world by at
-- least its tier's points x PIXELS_PER_POINT, at 0 m, in the village, or past 20,000 m.
local PIXELS_PER_POINT = 8
local Bands = {}
Bands.list = {
	{ name = "Fernhollow", first = 0, pixelsPerMeter = 92, bottom = "#98DFB6", top = "#D8F6DC" },
	{ name = "Timber Hall", first = 1, pixelsPerMeter = 6, bottom = "#98DFB6", top = "#C8F0D6" },
	{ name = "Leafcrown", first = 60, pixelsPerMeter = 1.84, bottom = "#B6E8CC", top = "#BFE6F2" },
	{ name = "Quilted Vale", first = 250, pixelsPerMeter = 0.92, bottom = "#BFE6F2", top = "#C9DDE8" },
	{ name = "Cloudharbor", first = 1000, pixelsPerMeter = 0.196, bottom = "#B9C7D2", top = "#86B6D0" },
	{ name = "Frostspire", first = 5000, pixelsPerMeter = 0.333, bottom = "#9FC0D3", top = "#566B8C" },
	{ name = "Stormreach", first = 8000, pixelsPerMeter = 0.108, bottom = "#5B6E8C", top = "#31344D" },
	{ name = "Starwake", first = 19000, pixelsPerMeter = 0.095, bottom = "#34354D", top = "#16192E" },
	{ name = "Stratoveil", first = 20000, pixelsPerMeter = 0.0257, bottom = "#23417D", top = "#514277" },
	{ name = "Lunar Reach", first = 50000, pixelsPerMeter = 0.0233, bottom = "#514277", top = "#262C50" },
	{ name = "Deep Field", first = 80000, pixelsPerMeter = 0.045, bottom = "#262C50", top = "#16192E" },
} :: { Band }

local offsets = { 0 }
for i = 2, #Bands.list do
	local previous = Bands.list[i - 1]
	offsets[i] = offsets[i - 1] + (Bands.list[i].first - previous.first) * previous.pixelsPerMeter
end

function Bands.index(altitude: number): number
	for i = #Bands.list, 2, -1 do
		if altitude >= Bands.list[i].first then
			return i
		end
	end
	return 1
end

function Bands.altitudeToPixels(altitude: number): number
	local i = Bands.index(altitude)
	local band = Bands.list[i]
	return offsets[i]
		+ (math.max(0, altitude) - band.first) * band.pixelsPerMeter
		+ AltitudeCurve.points(altitude) * PIXELS_PER_POINT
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
