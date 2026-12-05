--!strict
local Pixel = require(script.Parent.Pixel)
local Kit = require(script.Parent.Parent.Spectacles.Kit)
local TRAVEL = Vector2.new(0, -1)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#EAA8CB", "#B875A5", "#F6C9E1", "#E390B6")
	local wind = Kit.windLines(model, 5, Color3.fromHex("#F6DFFF"))
	local tails: { Frame } = {}
	local bubbles: { Frame } = {}
	for i = 1, 5 do
		tails[i] = part(-17 + (i - 1) * 8, 8, { "bb", "sb", ".b", ".bb", "..a" }, 0.15)
	end
	for i = 1, 3 do
		bubbles[i] = part(20, 0, { ".l.", "l.l", ".l." }, 0.35)
	end
	part(-21, -9, {
		"....llllll....",
		"..llbbbbbbll..",
		".lbbbbbbbbbbl.",
		"lbbbbbbbbbbbbl",
		"bbbbbbbbbbbbbb",
		"bbbbbbbbbbbbbb",
		".ssbbssssbbss.",
	}, 0.18)
	local eyes = part(-10, 3, { "kk....kk", ".a.kk.a." })

	return model,
		Pixel.motion(function(t, energy, flinch, lift, _brake, flight, clock)
			wind(if flight then clock else 0, lift, TRAVEL)
			eyes.Position = UDim2.fromOffset(-10 + math.sin(t), 3 + flinch)
			-- Climb: tentacles pulse together in jet strokes and trail longer below the bell.
			local pulse = math.max(0, math.sin(t * 4)) * lift
			for i, tentacle in tails do
				tentacle.Rotation = math.sin(t * 3 + i) * (14 + lift * 10) * energy
				tentacle.Position = UDim2.fromOffset(-17 + (i - 1) * 8, 8 + math.round(pulse * 4))
			end
			for i, bubble in bubbles do
				local rise = (t * 0.38 + i / 3) % 1
				bubble.Position = UDim2.fromOffset(20 + math.sin(t + i) * 5, 15 - rise * 32)
				bubble.Visible = rise < 0.9
			end
		end, { model = model, crouch = 5, rise = 4, pitch = -2, stopPitch = -6 })
end
