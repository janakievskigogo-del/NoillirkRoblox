--!strict
-- Macaw (CLOUD NINE): red body, white face patch, curved beak, layered scarlet, gold and blue plumage.
local Pixel = require(script.Parent.Pixel)
local Feathers = require(script.Parent.Parent.Spectacles.Feathers)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#D8352A", "#2F64C8", "#F2C230", "#3FA34D", 1.5)

	local wings = Feathers.birdPair(model, "Macaw", 6, -6, 27)
	-- The tail's root sits inside the body and turns there, so it stays joined at every angle.
	local tail = Pixel.hinge(part(-6, 3, { ".bs", ".bs", ".bs", ".bs", "bs.", "bs.", "s..", "s.." }), -1, 5)
	part(-9, -9, { "..bbbb", ".bbbbb", "bbbbbb", "bbbbbb", ".bbbb.", ".bbb.." })
	part(-4, 5, { "b", "b" }, 0)
	local head = part(-3, -18, { ".bbb..", "bwwkb.", "bbwwkk", "..bbkk", "....k." })
	-- Outline-free cells (alpha 0) rub out the ink between two joined parts. This one bobs with the head.
	part(0, 9, { "bbbb", "bbbb" }, 0).Parent = head

	return model,
		Pixel.motion(function(t, _energy, flinch, lift, _brake, flight)
			Feathers.birdMotion(wings, t, lift, flight)
			tail.Rotation = math.sin(t * 1.3) * 5 + lift * 10
			head.Position = UDim2.fromOffset(-3, -18 + math.round(math.sin(t * 2.2)) + flinch * 2)
		end, { model = model, crouch = 6, rise = 6, pitch = -8, stopPitch = 17 })
end
