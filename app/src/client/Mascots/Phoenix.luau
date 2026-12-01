--!strict
-- Phoenix (SKY HIGH): original long-winged firebird, swept coral crest, layered orange/gold feathers.
-- Ascent: one dramatic outward-then-upward sweep with flickering flame tail. Mascot.luau adds a
-- broad ember arc behind it; nothing here covers the HUD.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#F06A2A", "#B8321E", "#FFD15A", "#FF4D8D")

	local left = Pixel.hinge(
		part(-36, -15, {
			"......ggll",
			"...ggllbbb",
			"ggllbbbbbs",
			"..llbbbss.",
			"....bss...",
		}),
		-6,
		-6
	)
	local right = Pixel.hinge(
		part(6, -15, {
			"llgg......",
			"bbbllgg...",
			"sbbbbbllgg",
			".ssbbbll..",
			"...ssb....",
		}),
		6,
		-6
	)
	local flames = part(-6, 6, { ".lal.", "llaal", ".lal.", "..a.." }, 0.15)
	part(-9, -6, { ".bbbb.", "bbllbb", "bbllbb", ".bbbb." })
	local crest = part(-3, -21, { "a.a..", ".aaa.", "..bb.", ".bkbg", "..bbg" })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			local sweep = lift * (math.sin(t * 2.5) * 28 - 12)
			left.Rotation = math.sin(t * 1.2) * 4 + sweep
			right.Rotation = -left.Rotation
			flames.Position = UDim2.fromOffset(-6, 6 + math.sin(t * 8) * (1 + lift))
			for _, pixel in flames:GetChildren() do
				(pixel :: Frame).BackgroundTransparency = 0.1 + 0.3 * (0.5 + 0.5 * math.sin(t * 11))
			end
			crest.Position = UDim2.fromOffset(-3, -21 + flinch * 2)
		end)
end
