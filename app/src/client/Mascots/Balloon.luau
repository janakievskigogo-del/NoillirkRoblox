--!strict
-- Balloon (TREETOP): a single friendly pear-shaped balloon with seam, knot, string and a simple face.
-- Cosmetic only: it never changes the server's balloon count. Ascent: buoyant bob and damped sway.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#5CE1E6", "#2F9AA0", "#B8F6F8", "#F4F1E8")

	local body = Pixel.hinge(
		part(-13, -24, {
			"..bbbbb..",
			".bblbbbb.",
			"bblbbbbbb",
			"bblbbbbbb",
			"bbkbbbkbb",
			"bbbbbbbbb",
			".bbkkkbb.",
			"..bbbbb..",
			"...sbs...",
			"....s....",
		}),
		1,
		6
	)
	local tether = Pixel.hinge(part(-1, 6, { "k.", ".k", "k.", ".k" }), 1, 6)

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			body.Position = UDim2.fromOffset(1, 6 + math.sin(t * 1.6) * (2 + 2 * lift) - flinch * 3)
			body.Rotation = math.sin(t * 1.1) * (5 + 4 * lift)
			tether.Rotation = -body.Rotation * 1.5
		end, { model = model, crouch = 1, rise = 4, pitch = -2, stopPitch = 8 })
end
