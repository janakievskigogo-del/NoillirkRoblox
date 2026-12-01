--!strict
-- Jetstream Albatross (JET STREAM): long narrow swept wings, hooked pale beak, slate back, white chest.
-- Ascent: folds, then a broad two-stage power glide; wings widen. Mascot.luau adds wind rings.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#5C7393", "#33465F", "#F4F6F8", "#E8D7A2")

	local leftWing = part(-39, -9, {
		"...........s",
		".......sssss",
		"...sssbbbbbb",
		"ssbbbbbbbbbb",
		"..lll.......",
	})
	local rightWing = part(9, -9, {
		"s...........",
		"sssss.......",
		"bbbbbbsss...",
		"bbbbbbbbbbss",
		".......lll..",
	})
	local leftScale = Instance.new("UIScale")
	leftScale.Parent = leftWing
	local rightScale = Instance.new("UIScale")
	rightScale.Parent = rightWing
	local left = Pixel.hinge(leftWing, -3, -6)
	local right = Pixel.hinge(rightWing, 9, -6)
	part(-12, -6, { "..lllll...", ".lllllkaa.", "llllllll.a", ".ssllll...", "..ss.s...." })
	part(-15, 6, { "ss.", ".s." })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			-- Two-stage stroke: a deep downbeat, then a long held glide.
			local cycle = (t * 0.9) % 1
			local stroke = if cycle < 0.35 then math.sin(cycle / 0.35 * math.pi) else 0
			local angle = math.sin(t) * 3 + lift * (8 + stroke * 30) - flinch * 15
			left.Rotation = angle
			right.Rotation = -angle
			leftScale.Scale = 1 + 0.15 * lift
			rightScale.Scale = leftScale.Scale
		end)
end
