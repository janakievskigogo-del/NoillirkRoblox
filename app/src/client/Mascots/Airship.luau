--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#CC8C53", "#694550", "#FFE0A0", "#83CBD2")

	part(-24, -18, {
		"...llllllll.....",
		"..lbbbbbbbbbl...",
		".lbbssssssbbbl..",
		"lbbbaabbaabbblb.",
		".bbssssssssbbbg.",
		"..bbbbbbbbbbbg..",
		"....ssssssss....",
	})
	local gondola = part(-12, 0, { "s.....s", ".s...s.", "llbbbl.", "bsabas.", ".sssss." })
	local fan = part(19, -9, { "g..", ".s.", "..g" })

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 1.9) * 1.8 * energy
			model.Position = UDim2.fromOffset(0, bob - 4 * lift + 3 * flinch)
			gondola.Rotation = math.sin(t * 2.6) * (5 + 6 * lift)
			fan.Rotation = t * 90
			model.Rotation = -4 * lift + 8 * flinch
		end, { model = model, crouch = 3, rise = 4, pitch = -4, stopPitch = 10 })
end
