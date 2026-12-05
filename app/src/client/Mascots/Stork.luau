--!strict
local Pixel = require(script.Parent.Pixel)
local Feathers = require(script.Parent.Parent.Spectacles.Feathers)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#FDF0E1", "#7384A3", "#FFFFFF", "#EE8B64", 1.2)

	part(-24, 6, { "aa.......", ".aa......", "..aaaaaaa", ".....aa.." })
	local wings = Feathers.birdPair(model, "Stork", 8, -7, 34)
	part(-16, -14, {
		"........ll...",
		".......lbklaa",
		"......lbbaaa.",
		"......lb..a..",
		"....llbl..a..",
		"..llbbbl..a..",
		"llbbbbl...a..",
		".sbbbs....a..",
	})
	local bundle = part(12, 6, { "..a..", ".ala.", "ablla", ".aba." })

	return model,
		Pixel.motion(function(t, energy, flinch, lift, _brake, flight)
			local bob = math.sin(t * 2.1) * 2 * energy
			model.Position = UDim2.fromOffset(0, bob - 4 * lift + 3 * flinch)
			Feathers.birdMotion(wings, t, lift, flight)
			bundle.Rotation = math.sin(t * 3) * 12 + lift * 12
			model.Rotation = -5 * lift + flinch * 6
		end, { model = model, crouch = 7, rise = 5, pitch = -3, stopPitch = 9 })
end
