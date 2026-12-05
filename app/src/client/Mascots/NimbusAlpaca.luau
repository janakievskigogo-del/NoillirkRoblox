--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#ECDDF6", "#A69ACD", "#FFF7FF", "#EF729D")

	part(-20, 8, { "...ll...ll...", ".llbblllbbll.", "lbbbbbbbbbbbl", ".ssbbsbbssbs.", "...ss.ss....." })
	part(-13, -15, {
		".......s.l.",
		"......lbbl.",
		".....lbbkbl",
		".....lbbbbw",
		".ll..lbbbw.",
		"lbbllaaaa..",
		"lbbbbbbb...",
		".lbbbbb....",
		"..s..s.....",
	})
	local scarf = part(1, -1, { "aa...", ".aal.", "..aaa", "...aa" })

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.3) * 2.5 * energy
			model.Position = UDim2.fromOffset(0, bob - 4 * lift + 4 * flinch)
			scarf.Rotation = math.sin(t * 4) * 10 - lift * 16
			model.Rotation = 5 * flinch
		end, { model = model, crouch = 4, rise = 4, pitch = -3, stopPitch = 6 })
end
