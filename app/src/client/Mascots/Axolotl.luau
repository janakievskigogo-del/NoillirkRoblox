--!strict
local Pixel = require(script.Parent.Pixel)
local Kit = require(script.Parent.Parent.Spectacles.Kit)
local TRAVEL = Vector2.new(0.6, -1)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#F2B8C6", "#CF809A", "#FFE0DB", "#DC7296")
	local wind = Kit.windLines(model, 5, Color3.fromHex("#B6F0F5"))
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
		Pixel.motion(function(t, energy, flinch, lift, _brake, flight, clock)
			wind(if flight then clock else 0, lift, TRAVEL)
			-- Climb: fast swim kicks of the tail and fluttering gill fronds.
			tail.Rotation = math.sin(t * (3 + lift * 3)) * (22 + lift * 14) * energy
			face.Position = UDim2.fromOffset(-14 + math.sin(t), 2 + flinch)
			for i, gill in gills do
				gill.Rotation = math.sin(t * (2 + lift * 4) + i) * (7 + lift * 12) * energy
			end
		end, { model = model, crouch = 3, rise = 4, pitch = -4, stopPitch = 15 })
end
