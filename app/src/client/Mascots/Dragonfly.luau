--!strict
-- Dragonfly (CLOUD NINE): long segmented teal body, four veined wings, big glinting eyes.
local Pixel = require(script.Parent.Pixel)
local Feathers = require(script.Parent.Parent.Spectacles.Feathers)
local Kit = require(script.Parent.Parent.Spectacles.Kit)
local TRAVEL = Vector2.new(1, -0.55)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#2FB7A4", "#1B6E6A", "#9FF0E6", "#C8F4FF")
	local wind = Kit.windLines(model, 5, Color3.fromHex("#BDFAF0"))

	-- IDLE wears the same four wings the climb spectacle flaps (same size, shape, spread and stroke). The
	-- spectacle draws its own set as a climb begins, so these fade out with `lift`.
	local wings = {}
	local cyan, violet = Color3.fromHex("#9EEDE8"), Color3.fromHex("#C9C9FF")
	local vein = Color3.fromHex("#5998AA")
	for _, side in { -1, 1 } do
		for k = 2, 1, -1 do
			local fore = k == 1
			local wing = Feathers.insect(model, 4 + side * 7, -1 + (k - 1) * 4, {
				side = side,
				length = if fore then 62 else 48,
				width = if fore then 12 else 10,
				color = if fore then cyan else violet,
				vein = vein,
				pattern = "iridescent",
			})
			table.insert(wings, { wing = wing, fore = fore })
		end
	end
	local tail = Pixel.hinge(part(-30, 3, { "sbsbsbsbsb" }), 0, 4)
	part(0, 0, { ".bbb.", "bbbbb", ".bbb." })
	local eyes = part(15, -3, { ".ll.", "lkkl", "llll", ".ll." })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift, _brake, flight, clock)
			wind(if flight then clock else 0, lift, TRAVEL)
			-- Same stroke maths as the spectacle: -cos(phase) * power, hind wings trailing by 0.11 of a beat.
			local cycle = t * 30
			for _, panel in wings do
				local beat = -math.cos(cycle - (if panel.fore then 0 else 0.69)) * 0.7
				local spread = if panel.fore then -33 else 15
				Feathers.pose(panel.wing, spread + 16 * beat, beat * 6, 0)
				Pixel.fade(panel.wing.shoulder, lift)
			end
			tail.Rotation = math.sin(t * 1.4) * 4 - flinch * 8
			eyes.Position = UDim2.fromOffset(15, -3 + math.sin(t * 2))
		end, { model = model, crouch = 4, rise = 5, pitch = -7, stopPitch = 14 })
end
