--!strict
-- Owl (KITE): upright teardrop body, ear tufts, large forward eyes, layered cream chest.
-- Ascent: wings stay tucked for a silent moonlit glide.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#8A6440", "#5A3E27", "#E9D9B8", "#F2B134")

	local left = part(-21, -6, { ".s", "ss", "ss", "ss", "s." })
	local right = part(12, -6, { "s.", "ss", "ss", "ss", ".s" })
	part(-14, -21, { "s.......s", "ss.....ss" })
	part(-14, -15, {
		".bbbbbbb.",
		"bwwbbbwwb",
		"wwkwbwkww",
		"bwwbabwwb",
		"bbbllbbbb",
		"bbllllbbb",
		"bbllllbbb",
		".bblllbb.",
		"..bbbbb..",
		"..a...a..",
	})
	local lids = part(-14, -12, { "bbb...bbb" })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			Pixel.fade(left, lift)
			Pixel.fade(right, lift)
			lids.Visible = t % 4.2 < 0.16 or flinch > 0
		end)
end
