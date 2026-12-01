--!strict
-- Bumblebee (KITE): gold and black striped body, small dark head, clear paired wings.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#F2C230", "#B88A12", "#FFF1B8", "#CFEFFF")

	local back = part(-12, -18, { ".aa.", "aaaa", "aaaa", ".aa." }, 0.35)
	local front = part(0, -18, { ".aa.", "aaaa", "aaaa", ".aa." }, 0.35)
	local body = Pixel.hinge(
		part(-18, -6, {
			"..bbkkbbkkb..",
			".bbbkkbbkkbb.",
			"bbbbkkbbkkbbb",
			"bbbbkkbbkkbbb",
			".bbbkkbbkkbb.",
			"..bbkkbbkkb..",
		}),
		0,
		3
	)
	part(-21, 3, { "k" })
	part(18, -3, { ".kkk", "kwkk", "kkkk", ".kkk" })
	part(24, -9, { "k.k", ".k." })

	return model,
		Pixel.motion(function(_t, _energy, flinch, lift)
			Pixel.fade(back, lift)
			Pixel.fade(front, lift)
			body.Rotation = -lift * 8 + flinch * 6
		end)
end
