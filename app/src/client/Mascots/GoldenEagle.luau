--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#B17A44", "#664538", "#E2AF58", "#D69044")

	local wing = part(-23, -10, {
		"....ll....",
		"..lbbbb...",
		".lbbabbbs.",
		"lbbbassss.",
		".bbs.ss...",
		"..s.......",
	})
	part(-14, -3, { "..ssss....", "ssbbbbss..", ".bbbbbbss.", "....bss...", ".....g.gg." })
	part(0, -17, {
		"...ll..",
		".lllll.",
		"llblklg",
		".lbbggg",
		"..bb.g.",
		"..sb...",
	})

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 1.8) * 2.4 * energy
			model.Position = UDim2.fromOffset(0, bob - 5 * lift + 4 * flinch)
			Pixel.fade(wing, lift)
			model.Rotation = math.sin(t * 1.6) * 3 - lift * 9 + flinch * 10
		end)
end
