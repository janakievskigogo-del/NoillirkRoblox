--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#56B786", "#366F68", "#B1EDAF", "#F3CB70")

	local tail = part(-23, -15, { "a.......", ".ab.....", "..blb...", "...bbb..", "....bb.." })
	part(-19, -6, {
		"...l........l..",
		"..bb.......lbl.",
		".bbs..a....bbl.",
		".bs..bbb...bba.",
		".bs.bbsbbbbls..",
		".bbbb...lbbbs..",
		"..ss......ss...",
	})
	part(5, -20, {
		"a..a..a..",
		".ababb...",
		"..blblal.",
		".ablkblll",
		"..bbbbbaa",
		"...ssaa..",
		"....a....",
	})
	local whisker = part(19, -6, { ".....a", "..aaa.", "aa...." })

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.5) * 2.5 * energy
			model.Position = UDim2.fromOffset(0, bob - 5 * lift + 4 * flinch)
			tail.Rotation = math.sin(t * 3.5) * 9
			whisker.Rotation = math.sin(t * 4) * 8
			model.Rotation = math.sin(t * 2.3) * 4 - 9 * lift + 12 * flinch
		end)
end
