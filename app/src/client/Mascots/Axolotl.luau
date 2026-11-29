--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#F2B8C6", "#CF809A", "#FFE0DB", "#DC7296")
	local gills: { Frame } = {}
	for side = -1, 1, 2 do
		for i = 1, 3 do
			local frond = part(
				if side < 0 then -28 else 14,
				-12 + (i - 1) * 8,
				if side < 0
					then { "a.a..", "aa.a.", ".aaaa", "..ssa" }
					else { "..a.a", ".a.aa", "aaaa.", "ass.." }
			)
			table.insert(gills, frond)
		end
	end
	local tail = part(-21, 14, { "....aa", "..aabb", "aabbbb", ".sss.." })
	part(-16, 11, { ".bbbbbbbb", "bbbbbbbbb", ".bblbbblb", "..bb..bb." })
	part(
		-18,
		-3,
		{ "..llllllll..", ".lbbbbbbbbl.", "lbbbbbbbbbbl", "bbbbbbbbbbbb", ".bbbbbbbbbb.", "..ssssssss.." }
	)
	local face = part(-14, 2, { "kk......kk", "aa.k..k.aa", "....kk...." })

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			-- Climb: fast swim kicks of the tail and fluttering gill fronds.
			tail.Rotation = math.sin(t * (3 + lift * 3)) * (22 + lift * 14) * energy
			face.Position = UDim2.fromOffset(-14 + math.sin(t), 2 + flinch)
			for i, gill in gills do
				gill.Rotation = math.sin(t * (2 + lift * 4) + i) * (7 + lift * 12) * energy
			end
		end)
end
