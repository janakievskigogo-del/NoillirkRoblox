--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#61C9DF", "#3D719E", "#B6F3FF", "#FFCB75")

	local tail = part(-21, -23, {
		"...a...",
		"...g...",
		".agwga.",
		"..ggg..",
		"..a.a..",
		"...s...",
		"....s..",
		".....b.",
	})
	local torso = part(-15, -10, {
		"..l......l...",
		"..ls....lbl..",
		"...lbbllbbl..",
		".bbbbablbkwl.",
		".sbbbbbblbbll",
		"....sbbbssss.",
		"...s...s.....",
		"..l...ll.....",
	})
	local sparks = part(-23, -17, { "l...", "....", ".a.." }, 0.45)
	-- The model is 1 px wide, so scale preserves the fractional shift that integer offsets lose.
	for _, layer in { tail, torso, sparks } do
		layer.Position += UDim2.fromScale(-1.5, 0)
	end

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.8) * 2.1 * energy
			model.Position = UDim2.fromOffset(0, bob - 3 * lift + 4 * flinch)
			tail.Rotation = math.sin(t * 4) * (9 + 4 * lift)
			Pixel.fade(sparks, 0.5 + math.sin(t * 6) * 0.4)
			model.Rotation = -9 * lift + 10 * flinch
		end, { model = model, crouch = 4, rise = 4, pitch = -5, stopPitch = 17 })
end
