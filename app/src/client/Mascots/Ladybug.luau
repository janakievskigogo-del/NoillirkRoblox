--!strict
-- Ladybug (Uncommon): red spotted wing cases, black head, cream eye highlights.
-- Ascent: the wing cases open and the clear wings flutter underneath.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#D7322E", "#8E1F1F", "#F7E9E4", "#3A2A2A")

	part(-15, 15, { "k.k.....k.k", ".k.......k." })
	local wings = part(-24, -9, { "lll.......lll", "llll.....llll", ".lll.....lll." }, 0.45)
	local left = Pixel.hinge(
		part(-21, -6, {
			"..bbbb",
			".bbkbbb",
			"bbbbbkb",
			"bkbbbbb",
			"bbbbkbb",
			".bbbbbb",
			"..bbbbb",
		}),
		0,
		-6
	)
	local right = Pixel.hinge(
		part(0, -6, {
			"bbbb..",
			"bbbkbb.",
			"bkbbbbb",
			"bbbbbkb",
			"bbkbbbb",
			"bbbbbb.",
			"bbbbb..",
		}),
		0,
		-6
	)
	part(-10, -15, { ".kkkkk.", "kwkkkwk", "kkkkkkk" })
	local antennae = part(-7, -21, { "k...k", ".k.k." })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			local open = lift * (22 + math.sin(t * 9) * 4)
			left.Rotation = -open - math.sin(t * 0.7) * 2
			right.Rotation = open + math.sin(t * 0.7) * 2
			wings.Visible = lift > 0.05
			wings.Position = UDim2.fromOffset(-24, -9 + math.sin(t * 22) * lift)
			antennae.Position = UDim2.fromOffset(-7, -21 + flinch * 2 + math.sin(t * 2))
		end)
end
