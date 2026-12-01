--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#8871CC", "#4E478E", "#DBAEFF", "#82F2E9")

	local wing =
		part(-16, 1, { "l.........l.", "bla.....alb.", ".bla...alb..", "..bla.alb...", "...ba.ab...." })
	part(-12, -15, {
		"l......a.",
		"bl....al.",
		"bllbbalb.",
		"blaaalbl.",
		"blkwkwab.",
		"bblggab..",
		".baaabs..",
		"..labl...",
		"...gg....",
	})
	local shard = part(-22, -4, { "a..", "la.", "alb", ".b." })
	part(-3, 11, { "l..a", ".a.." }, 0.42)

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.7) * 2 * energy
			model.Position = UDim2.fromOffset(0, bob - 4 * lift + 4 * flinch)
			Pixel.fade(wing, lift)
			shard.Position = UDim2.fromOffset(-22, -4 + 2 * math.sin(t * 3) - lift * 4)
			shard.Rotation = math.sin(t * 2) * 15
			model.Rotation = 7 * flinch
		end)
end
