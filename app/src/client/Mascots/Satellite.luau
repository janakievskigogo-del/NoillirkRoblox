--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#779FE2", "#343D86", "#D7EBFF", "#5FDEF3")

	local arrays =
		part(-24, -2, { "bbbbbb..........", "blabls....sblabb", "blabls....sblabb", "ssssss....ssssss" })
	arrays.Name = "SolarArrays"
	part(-7, -9, { "..llll.", ".lbabab", "lblblab", "sbbbbbs", ".sssss." })
	local dish = part(-10, -21, { "l..a..", "ll..a.", ".llla.", "..s...", "..s..." })
	local signal = part(1, -22, { "..l", "l.." }, 0.4)

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.4) * 1.8 * energy
			model.Position = UDim2.fromOffset(0, bob - 3 * lift + 4 * flinch)
			Pixel.fade(arrays, lift)
			dish.Rotation = math.sin(t * 2) * 10 - 8 * lift
			Pixel.fade(signal, 0.5 + 0.5 * math.cos(t * 6))
			model.Rotation = math.sin(t * 2) * 4 - lift * 8 + flinch * 12
		end, { model = model, crouch = 2, rise = 3, pitch = -6, stopPitch = 15 })
end
