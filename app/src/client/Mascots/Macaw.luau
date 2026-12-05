--!strict
-- Macaw (CLOUD NINE): red body, white face patch, curved beak, layered scarlet, gold and blue plumage.
local Pixel = require(script.Parent.Pixel)
local Feathers = require(script.Parent.Parent.Spectacles.Feathers)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#D8352A", "#2F64C8", "#F2C230", "#3FA34D", 1.5)

	local wings = Feathers.birdPair(model, "Macaw", 6, -6, 27)
	local tail = Pixel.hinge(part(-6, 9, { ".bs", ".bs", "bs.", "bs.", "s..", "s.." }), 0, 9)
	part(-9, -6, { ".bbbb.", "bbbbbb", "bbbbbb", ".bbbb." })
	local head = part(0, -18, { ".bbb..", "bwwkb.", "bbwwkk", "..bbkk", "....k." })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift, _brake, flight)
			Feathers.birdMotion(wings, t, lift, flight)
			tail.Rotation = math.sin(t * 1.3) * 5 + lift * 10
			head.Position = UDim2.fromOffset(0, -18 + math.round(math.sin(t * 2.2)) + flinch * 2)
		end, { model = model, crouch = 6, rise = 6, pitch = -8, stopPitch = 17 })
end
