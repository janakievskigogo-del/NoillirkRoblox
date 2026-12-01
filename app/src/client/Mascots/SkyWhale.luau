--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#547BC8", "#304780", "#92B9EE", "#85E5F0")

	local tail = part(-24, -17, {
		"l......l",
		"bl....lb",
		".bl..lb.",
		"..bbbb..",
		"...bb...",
		"...bs...",
	})
	part(-6, 3, { ".bbbb", "abbbs", ".bss." })
	part(-16, -11, {
		"......lllla....",
		"....lbbbbbbll..",
		"...lbblabbbbbb.",
		"..lbbbbbbbbkbbl",
		".lbbalbbbbbbbbbl",
		"bbbbbbbbbbaalbs",
		".ssblbblllllls.",
		"...ssssssssss..",
	})
	local mist = part(11, -21, { ".a..a", "..aa.", "..a.." }, 0.46)

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 1.5) * 2.8 * energy
			model.Position = UDim2.fromOffset(0, bob - 3 * lift + 4 * flinch)
			tail.Rotation = math.sin(t * 2.5) * (7 + 4 * lift)
			mist.Position = UDim2.fromOffset(11, -21 - 2 * math.sin(t * 2) - 3 * lift)
			model.Rotation = 7 * flinch - 5 * lift
		end)
end
