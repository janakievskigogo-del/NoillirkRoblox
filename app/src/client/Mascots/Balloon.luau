--!strict
-- Sad Balloon (TREETOP): a big sky-blue balloon with watery eyes, a falling tear and a frown. Its
-- black rope hangs from the knot and sways with the balloon. Cosmetic only: it never changes the balloon count.
local Pixel = require(script.Parent.Pixel)
local Screen = require(script.Parent.Parent.Screen)

local SEGMENTS = 14

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#63D2FF", "#38AEE6", "#BDEBFF", "#9BE2FF")

	-- The rope is drawn first so the knot overlaps its top.
	local rope: { Frame } = {}
	for i = 1, SEGMENTS do
		rope[i] = Screen.frame(model, {
			Name = "RopeSegment",
			Size = UDim2.fromOffset(4, 4),
			BackgroundColor3 = Color3.fromHex("#111111"),
			BackgroundTransparency = 0,
		})
	end

	local body = Pixel.hinge(
		part(-19, -45, {
			"....bbbbb....",
			"..bbbbbbbbb..",
			".bblbbbbbbbbs",
			".blbbbbbbbbbs",
			"bbbbbbbbbbbbb",
			"bbbbbbbbbbbbb",
			"bbbwkbbbbwkbb",
			"bbbkkbbbbkkbb",
			"bbbbbbbbbbabb",
			"bbbbbkkkbbabb",
			"bbbbkbbbkbbbb",
			".bbbbbbbbbbs.",
			"..sbbbbbbbs..",
			"....sbbbbs...",
			"......sss....",
			".....sbbbs...",
			"......sss....",
		}),
		0,
		6
	)

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			local bob = math.sin(t * 1.6) * (2 + 2 * lift) - flinch * 3
			local sway = math.sin(t * 1.1) * (5 + 4 * lift)
			body.Position = UDim2.fromOffset(0, 6 + bob)
			body.Rotation = sway
			local energy = 1 + 0.9 * lift
			for i, segment in rope do
				local k = i - 1
				-- A relaxed S-curve plus a travelling wave, so the rope bends and whips instead of hanging stiff.
				local x = 0.5
					+ 5 * math.sin(k * 0.5) * (k / SEGMENTS)
					+ math.sin(t * 2.6 - k * 0.55) * (0.6 + k * 0.45) * energy
				x += sway * 0.2 * (k / SEGMENTS) * -1
				segment.Position = UDim2.fromOffset(math.round(x - 2), math.round(5 + bob + k * 3))
			end
		end, { model = model, crouch = 1, rise = 4, pitch = -2, stopPitch = 8 })
end
