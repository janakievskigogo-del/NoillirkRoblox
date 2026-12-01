--!strict
-- Moon Fisher (OVER THE MOON): original small robed sky-fisher with a crescent-hook rod, star cloak and a
-- floating orb. Ascent: gentle reel-in/release, the crescent glows, the orb drifts higher.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#2E2A6B", "#1B1840", "#F4E7A1", "#9FB7FF")

	local rod = Pixel.hinge(
		part(9, -27, {
			"........ll",
			".......l.l",
			"......k..l",
			".....k....",
			"....k.....",
			"...k......",
			"..k.......",
			".k........",
			"k.........",
		}),
		9,
		0
	)
	local line = part(36, -21, { "a", "a", "a", ".", "a", "a" }, 0.5)
	part(-12, -12, {
		"...bbb...",
		"..bbbbb..",
		".bkwkwkb.",
		".bbkkkbb.",
		"bbbbbbbbb",
		"bblbbblbb",
		"bbbbbbbbb",
		".bbblbbb.",
		".sssssss.",
	})
	local orb = part(-27, -9, { ".a.", "aaa", ".a." })
	local glow = Instance.new("UIScale")
	glow.Parent = orb

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			rod.Rotation = math.sin(t * 1.2) * 5 + lift * math.sin(t * 3) * 9 - flinch * 6
			line.Visible = lift < 0.6
			orb.Position = UDim2.fromOffset(-27, -9 + math.sin(t * 1.7) * 3 - lift * 6)
			glow.Scale = 1 + 0.25 * lift * (0.5 + 0.5 * math.sin(t * 4))
		end)
end
