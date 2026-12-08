--!strict
local Pixel = require(script.Parent.Pixel)

local STYLE = {
	palette = {
		k = Color3.fromHex("#111111"),
		m = Color3.fromHex("#9E1048"),
		v = Color3.fromHex("#FF8FB0"),
	},
	outline = Color3.fromHex("#111111"),
}

local function reverse(rows: { string }): { string }
	local out: { string } = {}
	for i, row in rows do
		out[i] = row:reverse()
	end
	return out
end

return function(parent: Instance): (Frame, Pixel.Animate)
	-- Balloon-free pastel-pink axolotl; the game's built-in balloon rig supplies the balloons on the live stage.
	-- b head, l light, s shade, a/m gills and tail fin, v blush, k eyes and smile.
	local model, part = Pixel.rig(parent, "#FFB3C6", "#D98AA4", "#FFD9E3", "#D81B60", nil, STYLE, "scanlines")

	-- Gill fronds: three per side, hinged where they meet the head.
	local leftRows = {
		{ "aa....", ".aaaa.", "..aaam" },
		{ "aaaaaa", ".mmmma" },
		{ "..aaam", ".aaaa.", "aa...." },
	}
	local gills: { { pivot: Frame, side: number } } = {}
	for i, rows in leftRows do
		local y = -12 + (i - 1) * 9
		gills[#gills + 1] = { pivot = Pixel.hinge(part(-39, y, rows), -21, y + 4), side = -1 }
		gills[#gills + 1] = { pivot = Pixel.hinge(part(21, y, reverse(rows)), 21, y + 4), side = 1 }
	end

	local tail = Pixel.hinge(
		part(-33, 27, {
			"aa.......aaa",
			"aaaa.aaaaamm",
			".aaaaaaaamm.",
			"..aaaaaamm..",
			"...sssss....",
		}),
		-9,
		30
	)
	local legL = Pixel.hinge(part(-9, 33, { "bb", "bs" }), -8, 33)
	local legR = Pixel.hinge(part(5, 33, { "bb", "sb" }), 6, 33)
	part(-12, 18, {
		".bbbbbb.",
		".bbbbbb.",
		".bblbbb.",
		".bbbbbb.",
		"..bbbb..",
		"..ssss..",
	})
	part(-15, 22, { "bb", "bs" })
	part(13, 22, { "bb", "sb" })
	part(-21, -9, {
		".llllllllllll.",
		"lbbbbbbbbbbbbl",
		"bbbbbbbbbbbbbb",
		"bbbkkbbbbkkbbb",
		"bbbkkbbbbkkbbb",
		"bbvbbkbbkbbvbb",
		"sbbbbbkkbbbbbs",
		".ssbbbbbbbbss.",
		"..ssssssssss..",
	})

	return model,
		Pixel.motion(function(t, energy, flinch, lift, _brake, flight, clock)
			local power = if flight then flight.power else lift
			local glide = (1 - math.clamp(power * 1.4, 0, 1)) * lift
			-- Soar: kicking legs, trailing gills and a wagging tail; glide: a relaxed left-right float.
			local kick = math.sin(clock * 10) * 22 * power * lift
			legL.Rotation, legR.Rotation = kick, -kick
			tail.Rotation = math.sin(clock * 2) * 7 + math.sin(clock * 6) * 15 * power * lift
			local trail = 16 * power * lift
			for i, gill in gills do
				gill.pivot.Rotation = gill.side * (trail + math.sin(clock * 3 + i) * (4 + 4 * lift))
			end
			model.Position = UDim2.fromOffset(0, math.sin(t * 1.9) * 2 * energy + 4 * flinch)
			model.Rotation = math.sin(clock * 1.5) * (2 + 6 * glide) + flinch * 8
		end, { model = model, crouch = 4, rise = 3, pitch = -2, stopPitch = 6 })
end
