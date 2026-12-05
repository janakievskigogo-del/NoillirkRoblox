--!strict
-- Squirrel (TREETOP): slim russet body, oversized curled tail with a cream tip.
-- Ascent: the tail fans out as a stabiliser and the paws tuck into a glide.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#B5582C", "#7A3519", "#F2D9B8", "#5A3A22")

	local tail = Pixel.hinge(
		part(-30, -21, {
			".llbb...",
			"lbbbbb..",
			"bbbbbbb.",
			"bbs..bbb",
			".....bbb",
			".....bbb",
			"....bbbb",
			"...bbbb.",
			"..bbbb..",
		}),
		-12,
		6
	)
	part(-12, 0, { ".bbbbb.", "bbllbbb", "bllllbb", "bllllbb", ".bbbbb." })
	local feet = part(-9, 15, { "ss..ss" })
	local head = part(-6, -15, { "s...s", "bbbbb", "bkbkb", "bbbbl", ".bbb." })
	local paws = part(6, 6, { "bb", "s." })

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			tail.Rotation = math.sin(t * 1.8) * 6 + lift * (-20 + math.sin(t * 6) * 6)
			head.Position = UDim2.fromOffset(-6 + lift * 2, -15 + math.sin(t * 2.4) + flinch * 2)
			paws.Position = UDim2.fromOffset(6 - lift * 3, 6 - lift * 3)
			feet.Rotation = math.sin(t * 4) * 6 * energy * (1 - lift)
		end, { model = model, crouch = 5, rise = 5, pitch = -5, stopPitch = 15 })
end
