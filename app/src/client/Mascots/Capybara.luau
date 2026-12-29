--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#B88560", "#77543F", "#DBA77A", "#F08647")

	local leftEar = part(-17, -5, { ".ss", "sbl", ".bb" })
	local rightEar = part(6, -7, { ".ss", "sbl", ".bb" })
	local leg = part(-13, 22, { "bbb", "bbs", ".ss" })
	local foot = part(8, 22, { "bbb", "bbs", ".ss" })
	leg.Name, foot.Name = "Leg", "Leg" -- these tuck in under the body for the wind-up of the opening drop
	part(-23, 0, {
		"...bbbbbbbbbb..",
		".bbbllllllbbbb.",
		"bbbbbbbbbbbbbbb",
		"bbbbbbbbbbbbbbb",
		"bbbbbbbbbbbbbbb",
		"sbbbbbbbbbbbbbb",
		".sbbbbbbbbbsss.",
		"..ssssssssss...",
	})
	local eyes = part(0, 5, { "sss.sss", ".kk..kk" })
	local nose = part(11, 11, { ".llll", "lllkk", "lllkk", ".lsss" })
	part(-5, -12, { "..mm.", ".aaa.", "aggaa", "aaaaa", ".aaa." }).Name = "Tangerine"

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			leftEar.Rotation = math.sin(t * (3 + lift * 2)) * (12 + lift * 6)
			rightEar.Rotation = -math.sin(t * (3 + lift * 2) + 0.6) * (10 + lift * 6)
			nose.Position = UDim2.fromOffset(11 + math.sin(t * 9), 11 + flinch * 2 - lift * 1)
			eyes.Position = UDim2.fromOffset(math.round(math.sin(t) * 1.5), 5)
			leg.Rotation = math.sin(t * (4 + lift * 3)) * 13 * energy
			foot.Rotation = -leg.Rotation
		end, { model = model, crouch = 4, rise = 3, pitch = -3, stopPitch = 7 })
end
