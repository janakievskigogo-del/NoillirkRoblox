--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#81BC65", "#428B64", "#C4E397", "#EEAF82")

	local left = part(-13, 15, { "bb", "bb", ".sb", ".sb", "..sb", ".bbb" })
	local right = part(9, 15, { "bb", "bb", "bs", "bs", "sb", "bbb" })
	part(-18, -4, {
		".bb......bb.",
		"blwb....blwb",
		"bwwb....bwwb",
		".bbbbbbbbbb.",
		"bbbbbbbbbbbb",
		"bbbsbbbbbsbb",
		".bbssssssbb.",
		"..bbbbbbbb..",
		"...ssssss...",
	})
	local gaze = part(-15, 1, { ".kk......kk" })
	local pouch = part(-10, 12, { ".llll.", "llllll", ".llll." })
	local puff = Instance.new("UIScale")
	puff.Parent = pouch
	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			pouch.Position = UDim2.fromOffset(-10, 12 + 2 * math.sin(t * 3) + flinch * 3)
			puff.Scale = 1 + 0.16 * math.sin(t * 3) + 0.18 * lift
			gaze.Position = UDim2.fromOffset(-15 + math.sin(t), 1 - lift * 1.5)
			left.Rotation = math.sin(t * (3 + lift * 2.5)) * (15 + lift * 18) * energy
			right.Rotation = -left.Rotation
		end)
end
