--!strict
local Pixel = require(script.Parent.Pixel)

-- Doubles a sprite: every glyph becomes a 2x2 block so the envelope keeps the 3 px pixel grid and 1 px outline.
local function double(rows: { string }): { string }
	local out: { string } = {}
	for _, row in rows do
		local wide = row:gsub(".", "%0%0")
		table.insert(out, wide)
		table.insert(out, wide)
	end
	return out
end

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#CC8C53", "#694550", "#FFE0A0", "#83CBD2")

	-- Envelope at 2x its original size, centred over the gondola.
	part(-49, -39, double({
		"...llllllll.....",
		"..lbbbbbbbbbl...",
		".lbbssssssbbbl..",
		"lbbbaabbaabbblb.",
		".bbssssssssbbbg.",
		"..bbbbbbbbbbbg..",
		"....ssssssss....",
	}))
	-- Gondola and ropes are rigid: no swing, sway or rotation.
	part(-12, 0, { "s.....s", ".s...s.", "llbbbl.", "bsabas.", ".sssss." })

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 1.9) * 1.8 * energy
			model.Position = UDim2.fromOffset(0, bob - 4 * lift + 3 * flinch)
			model.Rotation = -4 * lift + 8 * flinch
		end, { model = model, crouch = 3, rise = 4, pitch = -4, stopPitch = 10 })
end
