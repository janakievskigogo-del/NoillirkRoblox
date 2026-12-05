--!strict
local Pixel = require(script.Parent.Pixel)
local Feathers = require(script.Parent.Parent.Spectacles.Feathers)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#8871CC", "#4E478E", "#DBAEFF", "#82F2E9", 1.15, nil, "scanlines")

	local wings = Feathers.birdPair(model, "PrismOwl", 7, 0, 27)
	part(-12, -15, {
		"l......a.",
		"bl....al.",
		"bllbbalb.",
		"blaaalbl.",
		"blkwkwab.",
		"bblggab..",
		".baaabs..",
		"..labl...",
		"...gg....",
	})
	local shard = part(-22, -4, { "a..", "la.", "alb", ".b." })
	part(-3, 11, { "l..a", ".a.." }, 0.42)

	return model,
		Pixel.motion(function(t, energy, flinch, lift, _brake, flight)
			local bob = math.sin(t * 2.7) * 2 * energy
			model.Position = UDim2.fromOffset(0, bob - 4 * lift + 4 * flinch)
			Feathers.birdMotion(wings, t, lift, flight)
			shard.Position = UDim2.fromOffset(-22, -4 + 2 * math.sin(t * 3) - lift * 4)
			shard.Rotation = math.sin(t * 2) * 15
			model.Rotation = 7 * flinch
		end, { model = model, crouch = 5, rise = 5, pitch = -6, stopPitch = 12 })
end
