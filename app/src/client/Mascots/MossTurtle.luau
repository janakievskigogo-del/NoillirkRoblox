--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#8CB66A", "#49734F", "#D6E99D", "#637B35")

	part(
		-21,
		-3,
		{ "............ll..", ".ssss......lklb.", "bbbbbbbbbbblbbb.", ".sbbblbbblbbs...", "...ss..ss......." }
	)
	part(-16, -12, { "...bbbbb...", "..bllllbb..", ".blabambbb.", "blmabbbmsbs", "sssssssssss" })
	local clover = part(-5, -21, { "m.m..", "mm.mm", ".mmm.", "..m.." })
	local spore = part(14, -14, { "....l", ".l..." }, 0.37)

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2) * 1.5 * energy
			model.Position = UDim2.fromOffset(0, bob - 2 * lift + 3 * flinch)
			clover.Rotation = math.sin(t * 2.4) * 10
			spore.Position = UDim2.fromOffset(14, -14 - math.sin(t * 2) * 2 - lift * 4)
			model.Rotation = -6 * lift + 8 * flinch
		end, { model = model, crouch = 3, rise = 2, pitch = -3, stopPitch = -9 })
end
