--!strict

export type Band = { name: string, first: number, pixelsPerMeter: number, bottom: string, top: string }

-- Lower bands use more pixels per meter to give nearby scenery room.
-- Each segment starts at the final pixel of its predecessor, so the mapping stays continuous.
local Bands = {}
Bands.list = {
	{ name = "Fernhollow", first = 0, pixelsPerMeter = 92, bottom = "#263C30", top = "#3D5943" },
	{ name = "Timber Hall", first = 1, pixelsPerMeter = 8, bottom = "#335039", top = "#5E8459" },
	{ name = "Leafcrown", first = 45, pixelsPerMeter = 7, bottom = "#567A53", top = "#89AEAD" },
	{ name = "Quilted Vale", first = 95, pixelsPerMeter = 2.7, bottom = "#799F9B", top = "#B9C7C1" },
	{ name = "Cloudharbor", first = 350, pixelsPerMeter = 0.68, bottom = "#B9C7D2", top = "#86B6D0" },
	{ name = "Frostspire", first = 1500, pixelsPerMeter = 0.4, bottom = "#9FC0D3", top = "#566B8C" },
	{ name = "Stormreach", first = 4000, pixelsPerMeter = 0.34, bottom = "#5B6E8C", top = "#31344D" },
	{ name = "Starwake", first = 7500, pixelsPerMeter = 0.19, bottom = "#34354D", top = "#16192E" },
	{ name = "Stratoveil", first = 8000, pixelsPerMeter = 0.22, bottom = "#23417D", top = "#514277" },
	{ name = "Lunar Reach", first = 11500, pixelsPerMeter = 0.20, bottom = "#514277", top = "#262C50" },
	{ name = "Deep Field", first = 15000, pixelsPerMeter = 0.18, bottom = "#262C50", top = "#16192E" },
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
	return offsets[i] + (math.max(0, altitude) - band.first) * band.pixelsPerMeter
end

return Bands
