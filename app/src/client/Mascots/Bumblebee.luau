--!strict
-- Bumblebee (Rare): gold and black striped body, small dark head, clear paired wings.
-- Ascent: the body pitches up and the wings beat faster, but never at a strobing rate.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#F2C230", "#B88A12", "#FFF1B8", "#CFEFFF")

	local back = Pixel.hinge(part(-12, -18, { ".aa.", "aaaa", "aaaa", ".aa." }, 0.35), -3, -6)
	local front = Pixel.hinge(part(0, -18, { ".aa.", "aaaa", "aaaa", ".aa." }, 0.35), 3, -6)
	local body = Pixel.hinge(
		part(-18, -6, {
			"..bbkkbbkkb..",
			".bbbkkbbkkbb.",
			"bbbbkkbbkkbbb",
			"bbbbkkbbkkbbb",
			".bbbkkbbkkbb.",
			"..bbkkbbkkb..",
		}),
		0,
		3
	)
	part(-21, 3, { "k" })
	part(18, -3, { ".kkk", "kwkk", "kkkk", ".kkk" })
	part(24, -9, { "k.k", ".k." })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			local beat = math.sin(t * (7 + 5 * lift)) * (10 + 10 * lift)
			back.Rotation = beat
			front.Rotation = -beat
			-- Climb: the spectacle's soft wing-blur replaces the pixel wings.
			back.Visible = lift < 0.3
			front.Visible = lift < 0.3
			body.Rotation = -lift * 8 + flinch * 6
		end)
end
