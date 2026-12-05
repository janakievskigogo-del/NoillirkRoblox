--!strict
local Pixel = require(script.Parent.Pixel)
local Feathers = require(script.Parent.Parent.Spectacles.Feathers)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#B17A44", "#664538", "#E2AF58", "#D69044", 1.2)

	local wings = Feathers.birdPair(model, "GoldenEagle", 6, -6, 32)
	part(-14, -3, { "..ssss....", "ssbbbbss..", ".bbbbbbss.", "....bss...", ".....g.gg." })
	part(0, -17, {
		"...ll..",
		".lllll.",
		"llblklg",
		".lbbggg",
		"..bb.g.",
		"..sb...",
	})

	return model,
		Pixel.motion(function(t, energy, flinch, lift, _brake, flight)
			local bob = math.sin(t * 1.8) * 2.4 * energy
			model.Position = UDim2.fromOffset(0, bob - 5 * lift + 4 * flinch)
			Feathers.birdMotion(wings, t, lift, flight)
			model.Rotation = math.sin(t * 1.6) * 3 - lift * 9 + flinch * 10
		end, { model = model, crouch = 6, rise = 4, pitch = -4, stopPitch = 13 })
end
