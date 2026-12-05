--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#FF90B4", "#B84E81", "#FFD5DF", "#F76F9E")

	local tail = part(-21, 0, {
		".aa...",
		"ass...",
		".sbb..",
		"..sbbb",
		"...sll",
		"....ss",
	})
	part(0, -15, { "......l.", ".l...l..", "..l.l..." }, 0.34)
	part(-15, -9, {
		"....llll.",
		"..lbbbbll",
		".lbblkwbl",
		"sbbbbbbba",
		"..ssabbs.",
		"....ss...",
	})
	part(-9, 6, { "s.s.s.", ".s.s.s" }, 0.32)

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 3.2) * 2.4 * energy
			model.Position = UDim2.fromOffset(0, bob - 3 * lift + 4 * flinch)
			tail.Rotation = math.sin(t * 5) * (8 + lift * 8)
			model.Rotation = math.sin(t * 2.2) * 5 - 11 * lift + 9 * flinch
		end, { model = model, crouch = 3, rise = 4, pitch = -4, stopPitch = -11 })
end
