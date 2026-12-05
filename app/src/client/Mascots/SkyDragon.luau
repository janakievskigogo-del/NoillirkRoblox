--!strict
local Pixel = require(script.Parent.Pixel)

local WAVE = 1.3 * math.pi * 2

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#56B786", "#366F68", "#B1EDAF", "#F3CB70", nil, nil, "scanlines")
	local tail = Pixel.hinge(
		part(-32, -7, {
			"....bb..",
			"..bblbb.",
			".bllbbbs",
			"bbbsbs..",
			"ss......",
		}),
		-11,
		1
	)
	local tip = Pixel.hinge(
		part(-41, -17, {
			"a.....",
			".ab...",
			"..blb.",
			"...lbb",
			"....bb",
		}),
		-30,
		2
	)
	tip.Parent = tail
	tip.Position = UDim2.fromOffset(-19, 1)

	local rear = Pixel.hinge(part(-17, 5, { "bbs.", ".bs.", ".ba.", "..aa" }), -12, 7)
	local body = Pixel.hinge(
		part(-21, -9, {
			"....l.......l...",
			"..lbl.....llbl..",
			".blbl....lbbbl..",
			"bbbbbbbllbbbba..",
			".bsbbbbbabbbs...",
			"..ssbbbabbbs....",
			"....ssass.......",
		}),
		0,
		0
	)
	local fore = Pixel.hinge(part(3, 4, { "bl..", ".bl.", "..ba", "...a" }), 7, 7)
	local head = Pixel.hinge(
		part(9, -27, {
			"a..a..a..",
			".ababb...",
			"..blblal.",
			".ablkblll",
			"..bbbbbaa",
			"...ssaa..",
			"....a....",
		}),
		14,
		-9
	)
	local whisker = Pixel.hinge(part(28, -12, { ".....a", "..aaa.", "aa...." }), 27, -5)
	whisker.Parent = head
	whisker.Position = UDim2.fromOffset(13, 4)
	tail.Parent, rear.Parent, fore.Parent, head.Parent = body, body, body, body

	return model,
		Pixel.motion(function(_, _energy, flinch, lift, _brake, _flight, clock)
			local phase = clock * WAVE
			local amplitude = 0.4 + lift * 0.6
			local function bend(distance: number): number
				return math.sin(phase - distance) * amplitude
			end
			model.Position = UDim2.fromOffset(0, bend(0) * 3 - 2 * lift + 4 * flinch)
			model.Rotation = 8 * flinch - 4 * lift
			body.Rotation = 7 * bend(0)
			head.Rotation = 8 * bend(-0.6) - 3 * lift
			whisker.Rotation = 6 * bend(-1)
			fore.Rotation = 10 * bend(-0.35)
			rear.Rotation = 10 * bend(0.55)
			tail.Rotation = 16 * bend(0.85)
			tip.Rotation = 25 * bend(1.65)
		end, { model = model, crouch = 3, rise = 4, pitch = -3, stopPitch = 9 })
end
