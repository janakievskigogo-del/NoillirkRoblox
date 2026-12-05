--!strict
-- Bumblebee (KITE): gold and black striped body, small dark head, clear paired wings.
local Pixel = require(script.Parent.Pixel)
local Feathers = require(script.Parent.Parent.Spectacles.Feathers)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#F2C230", "#B88A12", "#FFF1B8", "#CFEFFF")

	local tucked = {}
	for _, side in { -1, 1 } do
		local wing = Feathers.insect(model, side * 3, -5, {
			side = side,
			length = 16,
			width = 13,
			color = Color3.fromHex("#DEF5FF"),
			vein = Color3.fromHex("#83B7C2"),
		})
		Feathers.pose(wing, -49, 0, 0)
		table.insert(tucked, wing.shoulder)
	end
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
			for _, wing in tucked do
				Pixel.fade(wing, lift)
			end
			body.Rotation = -lift * 8 + flinch * 6
		end, { model = model, crouch = 4, rise = 5, pitch = -6, stopPitch = 13 })
end
