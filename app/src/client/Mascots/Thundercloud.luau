--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#7E88BD", "#4B537F", "#B6BDE9", "#FFE779")

	local bolt = part(-4, 2, {
		"...a..",
		"..aa..",
		".aa...",
		"aaaaa.",
		"...a..",
		"..a...",
		".a....",
	})
	part(-22, -15, {
		"....llll.......",
		"...lbbbll.ll...",
		"..llbblbbllbl..",
		".lbbbbbblbbbb..",
		"lbbbkwbbbkwbbl.",
		"sbbblbbkblbbbbs",
		".ssbbbbbbbbbss.",
		"...sssssssss...",
	})
	local glow = part(8, -13, { "..a.", ".aa.", "...." }, 0.45)

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.1) * 2 * energy
			model.Position = UDim2.fromOffset(0, bob - 4 * lift + 4 * flinch)
			bolt.Position = UDim2.fromOffset(-4, 2 + 2 * math.sin(t * 5))
			Pixel.fade(glow, 0.5 + 0.5 * math.cos(t * 7))
			model.Rotation = math.sin(t * 2.5) * 3 + flinch * 10
		end, { model = model, crouch = 5, rise = 4, pitch = -2, stopPitch = -8 })
end
