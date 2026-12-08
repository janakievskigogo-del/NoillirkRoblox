--!strict
local Pixel = require(script.Parent.Pixel)

local STYLE = {
	palette = {
		g = Color3.fromHex("#62B544"),
		d = Color3.fromHex("#2F7A35"),
		e = Color3.fromHex("#9BDB62"),
		m = Color3.fromHex("#6B4630"),
		k = Color3.fromHex("#111111"),
	},
	outline = Color3.fromHex("#111111"),
}

local HEAD_HOME, HEAD_TUCK = Vector2.new(17, 3), Vector2.new(0, -3)

return function(parent: Instance): (Frame, Pixel.Animate)
	-- Brown-and-amber plated dome with a green head and four green legs. No moss. The shell is drawn last so the
	-- head and legs can slide in behind it when the turtle tucks.
	local model, part = Pixel.rig(parent, "#C98440", "#7A4A32", "#E5A862", "#62B544", nil, STYLE, "scanlines")

	local tail = part(-24, 3, { "g.", "gg" })
	local legs = {}
	for i, spec in {
		{ x = -17, rows = { "dd", "dd", "dd" } },
		{ x = -8, rows = { "dg", "dg", "dd" } },
		{ x = 3, rows = { "gg", "gg", "dd" } },
		{ x = 12, rows = { "eg", "gg", "gd" } },
	} do
		legs[i] = { pivot = Pixel.hinge(part(spec.x, 3, spec.rows), spec.x + 3, 3), x = spec.x + 3 }
	end
	local head = Pixel.hinge(
		part(15, -3, {
			".ggg",
			"ggkg",
			"gggg",
			".ddd",
		}),
		HEAD_HOME.X,
		HEAD_HOME.Y
	)
	local shell = part(-21, -13, {
		"....llllll....",
		"..mmbbbbbblll.",
		".mmbbsbbsbbbl.",
		"mmbbbbsbbsbbbb",
		"ssssssssssssss",
	})

	return model,
		Pixel.motion(function(t, energy, flinch, lift, _brake, _flight, clock)
			-- Climb: tilt up and paddle, then draw the head and legs inside the shell and sway while rising.
			local tuck = math.clamp((lift - 0.35) / 0.4, 0, 1)
			tuck = tuck * tuck * (3 - 2 * tuck)
			local paddle = lift * (1 - tuck)
			for i, leg in legs do
				local swing = math.sin(clock * 9 + i * math.pi / 2) * 28 * paddle
				leg.pivot.Rotation = swing
				leg.pivot.Position = UDim2.fromOffset(leg.x * (1 - tuck), 3 - 12 * tuck)
			end
			head.Rotation = -14 * paddle + math.sin(t * 1.6) * 3 * (1 - tuck)
			head.Position = UDim2.fromOffset(
				HEAD_HOME.X + (HEAD_TUCK.X - HEAD_HOME.X) * tuck,
				HEAD_HOME.Y + (HEAD_TUCK.Y - HEAD_HOME.Y) * tuck
			)
			tail.Position = UDim2.fromOffset(-24 + 12 * tuck, 3 - 6 * tuck)
			local bob = math.sin(t * 2) * 1.5 * energy
			model.Position = UDim2.fromOffset(0, bob - 2 * lift + 3 * flinch)
			model.Rotation = -8 * paddle + math.sin(clock * 2.2) * 11 * tuck + 8 * flinch
		end, { model = model, crouch = 3, rise = 2, pitch = -3, stopPitch = -9 })
end
