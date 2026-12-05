--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#BD8150", "#835337", "#E5B57E", "#C86D46", nil, nil, true)
	local notes: { Frame } = {}
	for i = 1, 3 do
		notes[i] = part(17, 0, if i == 2 then { ".gg", ".g.", "gg." } else { ".g.", "ggg", ".g." })
	end
	local leg = part(-9, 19, { "sb", "sb", "sb", "sss" })
	local foot = part(4, 19, { "sb", "sb", "sb", "sss" })
	part(-12, -15, {
		".llllll.",
		"llllllll",
		"blbbbbbs",
		"blbsbbbs",
		"blbsbbbs",
		"blbbbbbs",
		"blbbbbbs",
		"blbbbsbs",
		"blbbbsbs",
		"blbbbbbs",
		".ssssss.",
	})
	local eyes = part(-11, -6, { ".ww..ww.", "wkkwwkkw", ".ww..ww." })
	part(-5, 7, { "k..k", ".kk." })
	local arm = part(-17, 7, { "bb", "bbb", ".bb" })
	local mallet = Pixel.hinge(part(8, 7, { ".bb...", "..ll..", "...ll.", "....ss", "....bs" }), 8, 7)
	mallet.Name = "Mallet"

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local beat = math.sin(t * (6 + lift * 3))
			mallet.Rotation = -35 + beat * (38 + lift * 14) * energy
			arm.Rotation = -beat * (12 + lift * 10)
			leg.Rotation = beat * (8 + lift * 8)
			foot.Rotation = -leg.Rotation
			eyes.Position = UDim2.fromOffset(-11 + math.sin(t), -6 + flinch)
			for i, note in notes do
				local age = (t * (0.65 + lift * 0.5) + i / 3) % 1
				note.Position = UDim2.fromOffset(17 + age * (11 + lift * 10), 6 - age * (29 + lift * 14))
				note.Rotation = age * 16
				note.Visible = age < 0.82
			end
		end, { model = model, crouch = 6, rise = 4, pitch = -5, stopPitch = 13 })
end
