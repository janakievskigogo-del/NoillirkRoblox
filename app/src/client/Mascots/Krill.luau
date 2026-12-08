--!strict
local Pixel = require(script.Parent.Pixel)

local STYLE = {
	palette = { k = Color3.fromHex("#14101E") },
	outline = Color3.fromHex("#0B0B12"),
}

return function(parent: Instance): (Frame, Pixel.Animate)
	-- Pixel shrimp facing left: pointed rostrum, eye, two separate arched antennae, three underside legs and
	-- a curved segmented abdomen ending in a two-lobed tail fan. b #FF1E56 base, l #FF6B8B dorsal
	-- highlights, s #B80D3A underside shading, k eye.
	local model, part = Pixel.rig(parent, "#FF1E56", "#B80D3A", "#FF6B8B", "#FF1E56", 0.8, STYLE, "scanlines")

	part(-33, -46, {
		"........llllll........",
		".....lll......lll.....",
		"....l...........l.....",
		"...l..................",
		"..l...................",
		".ll.....lllllll.......",
		".l.....l.......ll.....",
		".l....l...............",
		".l....l...............",
		".l...l................",
		".l...l................",
		"..l.l.....bbbbb.......",
		"...ll.bbbbbbllbbb.....",
		"...lbbbbbbbbbbllbbb...",
		"lllbbbkbbbbbbbbllbbbb.",
		".ssbbbbbbbbbbbbbsslbbb",
		"...sssbbbbbbbbbbbsssbb",
		"......s.s.s...lllbbbbb",
		"......s.s.s....sslbbbb",
		".....s..s..s...bbllbbb",
		"..............bbbbllbb",
		"..ll..........ssbbbbbb",
		".llbl.........bbbllbbs",
		".lbbbl.......bbbbbbbbs",
		".sbbbbl......bbbllbbss",
		"..sbbbbll...bbbbbbbss.",
		".lllbbbbbbbbbllbbbss..",
		".lbbbbbbbbbbbbbbbss...",
		"..sbbbbbbbbbbbsss.....",
		"...ssbbbbbbbsss.......",
		".....sssssss..........",
	})

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 3.2) * 2.4 * energy
			model.Position = UDim2.fromOffset(0, bob - 3 * lift + 4 * flinch)
			model.Rotation = math.sin(t * 5) * (3 + lift * 3) + math.sin(t * 2.2) * 4 - 8 * lift + 8 * flinch
		end, { model = model, crouch = 3, rise = 4, pitch = -4, stopPitch = -11 })
end
