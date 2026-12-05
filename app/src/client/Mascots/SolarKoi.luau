--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#EEA842", "#C7554B", "#FFF1AE", "#F9754F")

	local tail = part(-23, -15, {
		"a.......",
		"aa......",
		"ala.....",
		".aaa....",
		"..abbss.",
		"..aabbs.",
		".aab....",
		".as.....",
	})
	part(-15, -10, {
		".....aa.......",
		"...aasaa......",
		".ablblbbll....",
		"sllbbllblkwl..",
		".sabbabalblll.",
		"..sslbblblls..",
		"....sabsss....",
		".....aab......",
	})

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.8) * 2.1 * energy
			model.Position = UDim2.fromOffset(0, bob - 3 * lift + 4 * flinch)
			tail.Rotation = math.sin(t * 4.2) * (7 + 9 * lift)
			model.Rotation = math.sin(t * 2.6) * 4 - 7 * lift + 9 * flinch
		end, { model = model, crouch = 4, rise = 4, pitch = -6, stopPitch = 14 })
end
