--!strict
-- Owl (KITE): upright teardrop body, ear tufts, large forward eyes, layered cream chest.
-- Ascent: wings stay tucked for a silent moonlit glide.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#8A6440", "#5A3E27", "#E9D9B8", "#F2B134")

	local left = Pixel.hinge(part(-21, -6, { ".s", "ss", "ss", "ss", "s." }), -15, -6)
	local right = Pixel.hinge(part(12, -6, { "s.", "ss", "ss", "ss", ".s" }), 12, -6)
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
			-- Climb: wings stay tucked (silent glide); the spectacle carries feathers, eyes and wind.
			local beat = math.abs(math.sin(t * 2.2))
			local flap = 4 * math.sin(t) + lift * beat * 5
			left.Rotation = flap
			right.Rotation = -flap
			lids.Visible = t % 4.2 < 0.16 or flinch > 0
		end)
end
