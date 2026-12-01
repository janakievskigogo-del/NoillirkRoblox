--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#D7A065", "#764B68", "#FFE1A1", "#C279D6")

	local cape = part(-22, -7, {
		"....laaaa.....",
		"...laaaaas....",
		"..laaaassss...",
		".laaaassaass..",
		".aaasss..aas..",
		"aas.......ss..",
	})
	part(-16, -9, {
		"......llbsll..",
		".....lbblbbbl.",
		"..lbbblbkwbkl.",
		".lbbbbbbwwlww.",
		"lbbabbbllwlll.",
		"sbbblsbbbbbbb.",
		".ssssbblssss..",
		"...ssaas.s....",
		"....s.a.......",
	})
	local crown = part(-6, -25, { "g..l..a", ".gwlgw.", ".ggagg.", "..ggg.." })
	local gem = part(14, -24, { ".m.", "ala", ".a." })

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.1) * 2.3 * energy
			model.Position = UDim2.fromOffset(0, bob - 3 * lift + 4 * flinch)
			cape.Rotation = math.sin(t * 2.8) * 7 - lift * 6
			crown.Position = UDim2.fromOffset(-6, -25 - math.sin(t * 2.6) * 2 - lift * 4)
			gem.Rotation = math.sin(t * 2.6) * 15
			model.Rotation = -4 * lift + flinch * 8
		end)
end
