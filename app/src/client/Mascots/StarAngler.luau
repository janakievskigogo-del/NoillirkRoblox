--!strict
local Pixel = require(script.Parent.Pixel)
local Screen = require(script.Parent.Parent.Screen)

local PALETTE = {
	outline = Color3.fromHex("#0B0B12"),
	palette = {
		g = Color3.fromHex("#FDE68A"),
		w = Color3.fromHex("#FFF8D5"),
	},
}

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part =
		Pixel.rig(parent, "#6650AE", "#382667", "#AE95DC", "#67E8F9", 1.08, PALETTE, "scanlines")
	local tail = Pixel.hinge(
		part(-40, -17, {
			"a........",
			"ll.......",
			".lb......",
			"..lbbb...",
			"...bbbbbb",
			"..sbbbbb.",
			".sbb.....",
			"ls.......",
			"a........",
		}),
		-18,
		-4
	)

	local stalk = part(0, -37, {
		"...llla....",
		"..lbblbl...",
		".lb....ba..",
		".b.....ag..",
		"b......gwg.",
		"b.....agwga",
		"b......agg.",
		"s.......a..",
		"s..........",
	})
	local lure = Pixel.hinge(stalk, 1, -11)
	lure.Name = "IdleLure"
	Screen.frame(lure, {
		Name = "LureTip",
		-- Centre of the pale pixel in the gold tip.
		Position = UDim2.fromOffset(24.5, -9.5),
		Size = UDim2.fromOffset(1, 1),
	})
	part(-25, -13, {
		".....llllllll.....",
		"...llbbbbbbbbl....",
		"..lbbbbbbbbbbbl...",
		".lbbbbbbbbaakbl...",
		"lbbbbbbbbbbbbblbbb",
		"bbbbbbbbbbbbwwssss",
		"bbbsbbbbbbbbkkw...",
		".ssbbbbbbbbkkw...",
		"..ssbbbbbbbkkw...",
		"...ssbbbbbbww....",
		".....ssssbbbs....",
		".......ssss......",
	})

	local function pose(t: number, energy: number, flinch: number, lift: number)
		model.Position = UDim2.fromOffset(0, math.sin(t * 2.2) * 2.4 * energy - 3 * lift + 4 * flinch)
		model.Rotation = -5 * lift + 8 * flinch
		tail.Rotation = math.sin(t * 3.6) * (7 + 6 * lift)
		lure.Rotation = math.sin(t * 2.8) * (9 + 5 * lift)
	end
	return model, Pixel.motion(pose, { model = model, crouch = 3, rise = 4, pitch = -4, stopPitch = 16 })
end
