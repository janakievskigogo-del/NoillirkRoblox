--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#BF895F", "#754B42", "#F9C797", "#945F75")

	local tail = part(-24, -13, {
		".ss...",
		"slls..",
		"sblbs.",
		".sbbbs",
		"..sbbb",
		"...sss",
	})
	local membrane =
		part(-18, -6, { "l.........l.", "bba.....abb.", ".baa...aab..", "..baaaaab...", "...sssss...." })
	part(-9, -19, {
		"ll...ll",
		"lbs.sbl",
		".blblb.",
		"lkwlwkl",
		"blwwwwb",
		".bwlwb.",
		"..bbb..",
		"..s.s..",
	})

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.8) * 2.8 * energy
			model.Position = UDim2.fromOffset(0, bob - 5 * lift + 3 * flinch)
			Pixel.fade(membrane, lift)
			tail.Rotation = math.sin(t * 2.4) * 8 - 14 * lift
			model.Rotation = math.sin(t * 2) * 3 + 7 * flinch
		end)
end
