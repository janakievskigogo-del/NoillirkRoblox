--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#D9A476", "#A87255", "#F8DFB6", "#EE938C")

	local tail = part(8, 10, { "..llll.", ".llbbbl", "llb..bl", "llbbbbl", ".lllbl.", "..lll.." })
	part(-13, 11, { ".bbbbbbb", "bbbbbbbb", "bllbbllb", ".ll..ll." })
	local ear = part(-15, -12, { "b...", "bb..", "bsb.", "blbb" })
	local otherEar = part(3, -12, { "...b", "..bb", ".bsb", "bblb" })
	part(-16, -2, { ".bbbbbbbb.", "bblbbbblbb", "bbbbbbbbbb", "bllbbbbllb", ".lllkklll.", "..llllll.." })
	local eyes = part(-10, 3, { "kk....kk" })
	local tongue = part(-1, 12, { "aa", "aa", ".a" })

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			tail.Rotation = math.sin(t * (5 + lift * 3)) * (18 + lift * 10) * energy
			tongue.Position = UDim2.fromOffset(-1, 12 + math.sin(t * 8) * (1.4 + lift))
			ear.Rotation = math.sin(t * 2) * (5 + lift * 8) + flinch * 12
			otherEar.Rotation = -ear.Rotation
			eyes.Position = UDim2.fromOffset(-10 + math.sin(t), 3 - lift * 1)
		end, { model = model, crouch = 4, rise = 5, pitch = -4, stopPitch = 11 })
end
