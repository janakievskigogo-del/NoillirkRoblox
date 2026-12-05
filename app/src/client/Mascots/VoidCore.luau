--!strict
-- Void Core (OVER THE MOON): dark singularity orb with a blazing orange-gold accretion ring and orbiting motes.
-- Ascent: core pulses with gravitational energy, accretion ring tilts and spins faster, motes widen.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#0D0B18", "#2B1E4A", "#FFB347", "#FF6B2B")

	local outerRing = Pixel.hinge(
		part(-21, -6, {
			"....llllllllll....",
			"..llaaaaaaaaaall..",
			"llaa..........aall",
			"lla............all",
			"llaa..........aall",
			"..llaaaaaaaaaall..",
			"....llllllllll....",
		}, 0.15),
		0,
		4
	)
	local ringScale = Instance.new("UIScale")
	ringScale.Parent = outerRing

	part(-12, -12, {
		"..ssssss..",
		".sbbbbbbbs",
		"sbbbbbbbbs",
		"sbbkbbkbbs",
		"sbbbbbbbbs",
		"sbbbbbbbbs",
		".sbbbbbbbs",
		"..ssssss..",
	})
	local eyes = part(-7, -3, { "l...l" })

	local motes = {
		part(-24, -18, { "ll", "ll" }),
		part(18, -18, { "aa", "aa" }),
		part(-21, 15, { "ss", "ss" }),
		part(18, 15, { "ll", "ll" }),
	}

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			local spin = t * (1.2 + lift * 2.4)
			outerRing.Rotation = math.sin(spin) * (8 + lift * 14)
			ringScale.Scale = 1 + lift * (0.28 + 0.08 * math.sin(t * 5))
			eyes.Position = UDim2.fromOffset(-7, -3 + math.sin(t * 2) * 1 + flinch * 2)
			for i, mote in motes do
				local angle = spin + i * (math.pi / 2)
				local rx = 20 + lift * 12
				local ry = 14 + lift * 8
				mote.Position = UDim2.fromOffset(math.cos(angle) * rx - 3, math.sin(angle) * ry - 3)
			end
		end, { model = model, crouch = 4, rise = 3, pitch = -4, stopPitch = -11 })
end
