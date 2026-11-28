--!strict
-- Paper Plane (Rare): folded two-tone glider with a visible seam and tiny drawn eyes.
-- Ascent: nose tips up, gentle banking, two cyan contrails that shorten as it settles.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#F4F1E8", "#BFC8D6", "#FFFFFF", "#5CE1E6")

	local trails = part(-45, 0, { "aaaaaaa", ".......", "aaaaaaa" }, 0.45)
	local stretch = Instance.new("UIScale")
	stretch.Parent = trails
	local plane = Pixel.hinge(
		part(-24, -12, {
			"l...............",
			"lll.............",
			"lllll...........",
			"bbbbbbbb........",
			"bbbbbbbbbbbb....",
			"sskkkkkkkkbbbbbb",
			"sssssssssss.....",
			"ssssss..........",
			"sss.............",
		}),
		0,
		3
	)
	part(3, 0, { "k.k" })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			plane.Rotation = -14 * lift + math.sin(t * 2) * 3 + math.sin(t * 3) * 4 * lift + flinch * 8
			trails.Visible = lift > 0.05
			stretch.Scale = 0.4 + 0.6 * lift
		end)
end
