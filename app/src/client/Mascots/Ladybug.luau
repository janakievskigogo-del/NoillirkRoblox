--!strict
-- Ladybug (TREETOP): red spotted wing cases, black head, cream eye highlights.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#D7322E", "#8E1F1F", "#F7E9E4", "#3A2A2A")

	part(-15, 15, { "k.k.....k.k", ".k.......k." })
	local left = part(-21, -6, {
		"..bbbb",
		".bbkbbb",
		"bbbbbkb",
		"bkbbbbb",
		"bbbbkbb",
		".bbbbbb",
		"..bbbbb",
	})
	local right = part(0, -6, {
		"bbbb..",
		"bbbkbb.",
		"bkbbbbb",
		"bbbbbkb",
		"bbkbbbb",
		"bbbbbb.",
		"bbbbb..",
	})
	part(-10, -15, { ".kkkkk.", "kwkkkwk", "kkkkkkk" })
	local antennae = part(-7, -21, { "k...k", ".k.k." })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			Pixel.fade(left, lift)
			Pixel.fade(right, lift)
			antennae.Position = UDim2.fromOffset(-7, -21 + flinch * 2 + math.sin(t * 2))
		end)
end
