--!strict
-- Phoenix (SKY HIGH): original long-winged firebird, swept coral crest, layered orange/gold feathers.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#F06A2A", "#B8321E", "#FFD15A", "#FF4D8D")

	local left = part(-36, -15, {
		"......ggll",
		"...ggllbbb",
		"ggllbbbbbs",
		"..llbbbss.",
		"....bss...",
	})
	local right = part(6, -15, {
		"llgg......",
		"bbbllgg...",
		"sbbbbbllgg",
		".ssbbbll..",
		"...ssb....",
	})
	local flames = part(-6, 6, { ".lal.", "llaal", ".lal.", "..a.." }, 0.15)
	local flamePixels = flames:GetChildren()
	part(-9, -6, { ".bbbb.", "bbllbb", "bbllbb", ".bbbb." })
	local crest = part(-3, -21, { "a.a..", ".aaa.", "..bb.", ".bkbg", "..bbg" })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			Pixel.fade(left, lift)
			Pixel.fade(right, lift)
			flames.Position = UDim2.fromOffset(-6, 6 + math.sin(t * 8) * (1 + lift))
			local transparency = 0.1 + 0.3 * (0.5 + 0.5 * math.sin(t * 11))
			for _, pixel in flamePixels do
				(pixel :: Frame).BackgroundTransparency = transparency
			end
			crest.Position = UDim2.fromOffset(-3, -21 + flinch * 2)
		end)
end
