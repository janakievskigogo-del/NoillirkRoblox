--!strict
-- Bone Dragon (OVER THE MOON): original skeletal dragon, assembled skull, ribcage, curved spine, bony wing and
-- spectral blue eyes/flames. Ascent: dramatic body wave, wide skeletal wing sweeps, rising blue flames.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#EDE6D3", "#A79F8A", "#4DE8FF", "#9CF6FF")

	local wing = Pixel.hinge(
		part(-21, -30, {
			"b.......",
			"bb......",
			"b.bb....",
			"b..bb...",
			"b...bb..",
			"bbbbbbbb",
		}),
		-3,
		-12
	)
	local wingScale = Instance.new("UIScale")
	wingScale.Parent = wing
	local tail = Pixel.hinge(part(-33, -3, { "bbs", "..sb" }), -24, -3)
	local spine = part(-24, -6, { "..b.b.b.b...", "bbbbbbbbbbbb", "..b.b.b.b...", "..s.s.s.s..." })
	local skull = part(12, -15, { ".bbbb..", "bbbbbbb", "bblbbbb", "bbbbsss", ".b.b..." })
	local flames = part(-18, 6, { "l..a..l", "a..l..a" }, 0.2)

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			local wave = math.sin(t * (1.3 + lift * 1.4))
			spine.Position = UDim2.fromOffset(-24, -6 + math.round(wave * (2 + lift * 2)))
			skull.Position =
				UDim2.fromOffset(12, -15 + math.round(math.sin(t * (1.3 + lift * 1.4) + 1) * 2) + flinch * 2)
			tail.Rotation = wave * (10 + lift * 12)
			local sweep = math.sin(t * (2 + lift * 2.2))
			wing.Rotation = math.sin(t * 0.8) * 4 + lift * (sweep * 34 - 8)
			wingScale.Scale = 1 + lift * 0.25
			-- Climb: the spectacle's giant spectral dragon carries the wings; the pixel wing steps aside.
			wing.Visible = lift < 0.3
			flames.Position = UDim2.fromOffset(-18, 6 - (t * 14 % 14) * lift)
			flames.Visible = lift > 0.05
		end)
end
