--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#7366BE", "#443F83", "#ADA1E6", "#84FAE9")

	local tail = part(-24, -9, {
		"a.....",
		".lb...",
		"..lbb.",
		"..sbb.",
		".sb...",
		"s.....",
	})
	local lure = part(1, -22, { ".aaal..", "a...la.", "a..lal.", "s...a..", "s......" })
	part(-14, -9, {
		".....lllb....",
		"...lbbblbl...",
		"..lbblbbkwa..",
		".bbblbbbblbb.",
		".bbsbbbswkw.",
		"..sbssbbbkk..",
		"...ssbllwwl..",
		".....sssss...",
	})

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.2) * 2.4 * energy
			model.Position = UDim2.fromOffset(0, bob - 3 * lift + 4 * flinch)
			tail.Rotation = math.sin(t * 3.6) * (6 + 7 * lift)
			lure.Rotation = math.sin(t * 2.8) * 8
			model.Rotation = -5 * lift + 8 * flinch
		end)
end
