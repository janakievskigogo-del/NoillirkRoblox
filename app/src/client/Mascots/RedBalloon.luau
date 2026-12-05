--!strict
-- Red Balloon (TRUE NOILLIRK): a large glossy crimson balloon with an original grinning face, followed by two
-- small red balloons. Ascent: slower buoyant bob; companions trail at staggered heights.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#C8102E", "#7E0A1C", "#FF6B7E", "#F4F1E8")

	local small = {
		part(-30, -18, { ".bb.", "bbbb", "bbbb", ".bb.", "..s." }),
		part(21, -9, { ".bb.", "bblb", "bbbb", ".bb.", "..s." }),
	}
	local body = part(-16, -30, {
		"...bbbbb...",
		"..bblbbbbb.",
		".bblbbbbbbb",
		"bblbbbbbbbb",
		"bbkkbbbkkbb",
		"bbkabbbkabb",
		"bbbbbbbbbbb",
		"bbaaaaaaabb",
		".bbakakabb.",
		"..bbbbbbb..",
		"....sbs....",
		".....s.....",
	})
	part(-1, 6, { "k", "k", "k" })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			body.Position = UDim2.fromOffset(-16, -30 + math.sin(t * 1.1) * 2 - flinch * 3)
			for i, balloon in small do
				local base = if i == 1 then UDim2.fromOffset(-30, -18) else UDim2.fromOffset(21, -9)
				balloon.Position = base + UDim2.fromOffset(0, math.sin(t * 1.4 + i * 2) * 3 + lift * i * 4)
			end
		end, { model = model, crouch = 2, rise = 4, pitch = -3, stopPitch = -9 })
end
