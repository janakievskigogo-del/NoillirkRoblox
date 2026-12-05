--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#61C9DF", "#3D719E", "#B6F3FF", "#FFCB75")

	local tail = part(-23, -20, {
		"...a...",
		"...g...",
		".agwga.",
		"..ggg..",
		"..a.a..",
		"...s...",
		"....s..",
		".....b.",
	})
	part(-17, -7, {
		"..l......l...",
		"..ls....lbl..",
		"...lbbllbbl..",
		".bbbbablbkwl.",
		".sbbbbbblbbll",
		"....sbbbssss.",
		"...s...s.....",
		"..l...ll.....",
	})
	local sparks = part(-25, -14, { "l...", "....", ".a.." }, 0.45)

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 3.6) * 2.8 * energy
			model.Position = UDim2.fromOffset(0, bob - 5 * lift + 3 * flinch)
			tail.Rotation = math.sin(t * 4) * (9 + 4 * lift)
			Pixel.fade(sparks, 0.5 + math.sin(t * 6) * 0.4)
			model.Rotation = -9 * lift + 10 * flinch
		end, { model = model, crouch = 5, rise = 6, pitch = -5, stopPitch = 17 })
end
