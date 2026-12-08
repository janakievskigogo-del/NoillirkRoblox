--!strict
-- Bumblebee (KITE): gold and black striped body, small dark head, clear paired wings.
local Pixel = require(script.Parent.Pixel)
local Feathers = require(script.Parent.Parent.Spectacles.Feathers)

local MEMBRANE, VEIN = Color3.fromHex("#DEF5FF"), Color3.fromHex("#83B7C2")

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#F2C230", "#B88A12", "#FFF1B8", "#CFEFFF")

	-- The same open fore/hind wings the climb spectacle flaps, shown in IDLE too and handed over as the climb starts.
	local wings = {}
	for _, side in { -1, 1 } do
		local fore = Feathers.insect(model, side * 4, -8, {
			side = side,
			length = 36,
			width = 15,
			cell = 3,
			color = MEMBRANE,
			vein = VEIN,
		})
		local hind = Feathers.insect(model, side * 4, -3, {
			side = side,
			length = 26,
			width = 11,
			color = MEMBRANE,
			vein = VEIN,
		})
		table.insert(wings, { fore = fore, hind = hind })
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
		Pixel.motion(function(t, _energy, flinch, lift)
			local stroke = -math.cos(t * 22) * 0.75
			local delayed = -math.cos(t * 22 - 0.9) * 0.75
			for _, pair in wings do
				Feathers.pose(pair.fore, -43 + stroke * 21, stroke * 8, 0)
				Feathers.pose(pair.hind, 9 + delayed * 17, delayed * 5, 0)
				Pixel.fade(pair.fore.shoulder, lift)
				Pixel.fade(pair.hind.shoulder, lift)
			end
			body.Rotation = -lift * 8 + flinch * 6
		end, { model = model, crouch = 4, rise = 5, pitch = -6, stopPitch = 13 })
end
