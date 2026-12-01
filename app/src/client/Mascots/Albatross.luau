--!strict
-- Jetstream Albatross (JET STREAM): long narrow swept wings, hooked pale beak, slate back, white chest.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#5C7393", "#33465F", "#F4F6F8", "#E8D7A2")

	local leftWing = part(-39, -9, {
		"...........s",
		".......sssss",
		"...sssbbbbbb",
		"ssbbbbbbbbbb",
		"..lll.......",
	})
	local rightWing = part(9, -9, {
		"s...........",
		"sssss.......",
		"bbbbbbsss...",
		"bbbbbbbbbbss",
		".......lll..",
	})
	part(-12, -6, { "..lllll...", ".lllllkaa.", "llllllll.a", ".ssllll...", "..ss.s...." })
	part(-15, 6, { "ss.", ".s." })

	return model,
		Pixel.motion(function(_t, _energy, _flinch, lift)
			Pixel.fade(leftWing, lift)
			Pixel.fade(rightWing, lift)
		end)
end
