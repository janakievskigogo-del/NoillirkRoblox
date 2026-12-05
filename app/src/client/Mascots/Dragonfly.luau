--!strict
-- Dragonfly (CLOUD NINE): long segmented teal body, four veined wings, big glinting eyes.
local Pixel = require(script.Parent.Pixel)
local Feathers = require(script.Parent.Parent.Spectacles.Feathers)
local Kit = require(script.Parent.Parent.Spectacles.Kit)
local TRAVEL = Vector2.new(1, -0.55)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#2FB7A4", "#1B6E6A", "#9FF0E6", "#C8F4FF")
	local wind = Kit.windLines(model, 5, Color3.fromHex("#BDFAF0"))

	local wings = {}
	local cyan, violet = Color3.fromHex("#A6EAE7"), Color3.fromHex("#C9C9FF")
	local vein = Color3.fromHex("#5998AA")
	for _, side in { -1, 1 } do
		for _, fore in { false, true } do
			local wing = Feathers.insect(model, 4 + side * 3, if fore then -5 else -1, {
				side = side,
				length = if fore then 25 else 20,
				width = if fore then 10 else 8,
				color = if fore then cyan else violet,
				vein = vein,
				pattern = "iridescent",
			})
			Feathers.pose(wing, if fore then -27 else -11, 0, 0)
			table.insert(wings, wing.shoulder)
		end
	end
	local tail = Pixel.hinge(part(-30, 3, { "sbsbsbsbsb" }), 0, 4)
	part(0, 0, { ".bbb.", "bbbbb", ".bbb." })
	local eyes = part(15, -3, { ".ll.", "lkkl", "llll", ".ll." })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift, _brake, flight, clock)
			wind(if flight then clock else 0, lift, TRAVEL)
			for _, wing in wings do
				Pixel.fade(wing, lift)
			end
			tail.Rotation = math.sin(t * 1.4) * 4 - flinch * 8
			eyes.Position = UDim2.fromOffset(15, -3 + math.sin(t * 2))
		end, { model = model, crouch = 4, rise = 5, pitch = -7, stopPitch = 14 })
end
