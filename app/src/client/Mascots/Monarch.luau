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
	return model,
		Pixel.motion(function(_t, _energy, _flinch, lift)
			Pixel.fade(left, lift)
			Pixel.fade(right, lift)
		end)
end
