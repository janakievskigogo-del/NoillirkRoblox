--!strict
-- Astral Sovereign (TRUE NOILLIRK): a crowned star spirit with a flowing constellation cloak and orbiting motes.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#7464D9", "#353271", "#A5F3FF", "#F6A7E7")

	local cloak = Pixel.hinge(
		part(-21, -3, {
			".....sbbbs.....",
			"....sbbabbs....",
			"...sbbbsbbbs...",
			"...sblbsbbbs...",
			"..sbbblsblbbs..",
			".sbsbbbsbbblbs.",
			".sblbsbsbssbbs.",
			"sbbblbbsbbalbbs",
			"sbbasss.sssabbs",
			"sbss.......ssbs",
			".s...........s.",
		}),
		0,
		-3
	)

	local spirit = part(-15, -18, {
		".....l.....",
		"....lwl....",
		"....lwl....",
		"...lwwwl...",
		"lllwkwkwlll",
		".alwwkwwla.",
		"..llwwwll..",
		"...lawal...",
		"...ll.ll...",
		"...l...l...",
	})
	local crown = part(-12, -26, {
		"....w....",
		"g...g...g",
		"gw.gag.wg",
		".gggaggg.",
		".ggggggg.",
	})

	local motes = {
		part(23, -11, { ".l.", "lwl", ".l." }, 0.1),
		part(-18, 13, { ".a.", "awa", ".a." }, 0.1),
		part(-18, -24, { ".g.", "gwg", ".g." }, 0.1),
	}

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			local bob = math.sin(t * 2) * 2 - lift * 4 + flinch * 3
			spirit.Position = UDim2.fromOffset(-15, -18 + bob)
			crown.Position = UDim2.fromOffset(-12, -26 + bob)
			cloak.Position = UDim2.fromOffset(0, -3 + bob)
			cloak.Rotation = math.sin(t * 3) * (7 + lift * 12) - lift * 8
			for i, mote in motes do
				local angle = t * 1.65 + (i - 1) * math.pi * 2 / #motes
				local x = math.cos(angle) * (28 + lift * 6)
				local y = math.sin(angle) * 18 + bob - 7
				mote.Position = UDim2.fromOffset(x - 4, y - 4)
			end
		end)
end
