--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#EA843E", "#AB4931", "#F7B85B", "#D78661")

	local left = part(-22, -11, {
		"kk......",
		"kwkk....",
		"kbbbkk..",
		".kblbbk.",
		".kwbkbbk",
		"..kkkbbk",
		"...kbbbk",
		"..kwbbkk",
		"..kblk..",
		"...kk...",
	})
	local right = part(0, -11, {
		"......kk",
		"....kkwk",
		"..kkbbbk",
		".kbblbk.",
		"kbbkbwk.",
		"kbbkkk..",
		"kbbbk...",
		"kkbbwk..",
		"..klbk..",
		"...kk...",
	})
	part(-5, -11, { "k...k", ".k.k.", "..k..", ".ksk.", ".kbk.", "..k..", "..k..", "..k.." })
	local leftZoom = Instance.new("UIScale")
	leftZoom.Parent = left
	local rightZoom = Instance.new("UIScale")
	rightZoom.Parent = right
	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local spread = 0.72 + 0.28 * math.sin(t * (2.6 + lift * 2.2)) + 0.16 * lift
			leftZoom.Scale = spread
			rightZoom.Scale = spread
			left.Position = UDim2.fromOffset(-22 * spread, -11 + flinch * 3)
			left.Rotation = math.sin(t * (2.6 + lift * 2.2)) * (8 + lift * 12) * energy
			right.Rotation = -left.Rotation
		end)
end
