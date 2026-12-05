--!strict
-- Snail (TREETOP): spiral amber shell, leaf on top, swaying eye stalks.
-- Ascent: the body stretches and the shell rocks a few degrees.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#9DB37A", "#5E7A45", "#F2CF8A", "#C9822E", nil, nil, "scanlines")

	local foot = part(-21, 12, { ".bbbbbbbbbbbbb.", "bbbbbbbbbbbbbbb", ".sssssssssssss." })
	local stretch = Instance.new("UIScale")
	stretch.Parent = foot
	local head = part(12, 0, { ".bbb", "bbbb", "bkbb", "bbb." })
	local stalks = Pixel.hinge(part(15, -12, { "k..k", "b..b", "b..b", "b..b" }), 19, 0)
	local shell = Pixel.hinge(
		part(-15, -12, {
			"..aaaaa..",
			".allllla.",
			"allaaalla",
			"alalllala",
			"alalalala",
			"alaalalla",
			"allllalla",
			".aaaaaaa.",
		}),
		-2,
		12
	)
	part(-9, -18, { "..m", ".mm", "mm." })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			stalks.Rotation = math.sin(t * 1.5) * 8 - flinch * 10
			shell.Rotation = math.sin(t * 3) * 4 * lift
			stretch.Scale = 1 + 0.07 * lift * (0.5 + 0.5 * math.sin(t * 4))
			head.Position = UDim2.fromOffset(12 + lift * 3, flinch * 2)
		end, { model = model, crouch = 2, rise = 2, pitch = 3, stopPitch = -6 })
end
