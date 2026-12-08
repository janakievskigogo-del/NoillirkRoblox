--!strict
local Pixel = require(script.Parent.Pixel)
local Screen = require(script.Parent.Parent.Screen)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#81BC65", "#428B64", "#C4E397", "#EEAF82", nil, nil, "scanlines")
	model.Name = "PondFrogModel"
	-- Balloon strings end here, on the frog's back, so they follow every bob and tilt of the sprite.
	Screen.frame(model, { Name = "BalloonAnchor", Position = UDim2.fromOffset(0, 3), Size = UDim2.fromOffset(1, 1) })

	part(-18, -8, {
		".lb......bl.",
		"blwb....blwb",
		"bwwb....bwwb",
		".bblbbblbbb.",
		"bblbbbbbbblb",
		"bbsbkkbbsbbb",
		"bbblkkkklsbb",
		".lbsllllsbl.",
		".bsbsllsbsb.",
		".sss....sss.",
	}).Name =
		"SeatedBody"
	local gaze = part(-15, -4, { ".k......k." })
	return model,
		Pixel.motion(function(t, _energy, flinch)
			gaze.Position = UDim2.fromOffset(-15 + math.sin(t) - flinch, -4)
		end, { model = model, crouch = 4, rise = 2, pitch = -2, stopPitch = 5 })
end
