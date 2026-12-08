--!strict
local Pixel = require(script.Parent.Pixel)
local Kit = require(script.Parent.Parent.Spectacles.Kit)

local CYAN = Color3.fromHex("#64F4EE")

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#58BACA", "#4E4285", "#C4EFFF", "#8CF7CE")

	-- Idle tractor-beam rings; the climb spectacle draws its own set, so these hand over as the climb starts.
	local rings = {}
	for i = 1, 3 do
		local ring = Kit.ring(model, 0, 0, 1, 1, CYAN, 1.6, 0.25)
		rings[i] = { ring = ring, stroke = ring:FindFirstChildOfClass("UIStroke") }
	end
	local beam = part(-9, 6, { "..aa..", ".aaaa.", ".aaaa.", "aaaaaa" }, 0.58)
	part(-13, -18, { "...llll...", "..laaabl..", ".lalakabl.", ".labbabbl.", "ssbbbbbbss" })
	part(-24, -5, {
		"....ssssssss....",
		"..llbbbbbbbbll..",
		"llababababababl",
		"sbbbbbbbbbbbbbbs",
		".ssababsbabass..",
		"...sssssssss....",
	})

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.8) * 2.2 * energy
			model.Position = UDim2.fromOffset(0, bob - 4 * lift + 4 * flinch)
			Pixel.fade(beam, 0.28 + 0.24 * math.cos(t * 4))
			for i, wave in rings do
				local phase = (t * 0.6 + (i - 0.5) / #rings) % 1
				wave.ring.Position = UDim2.fromOffset(math.sin(t * 1.6) * phase * 8, 9 + 58 * phase)
				wave.ring.Size = UDim2.fromOffset(22 + phase * 57, 5 + phase * 11)
				if wave.stroke then
					wave.stroke.Transparency = 1 - 0.6 * (1 - lift) * math.sin(phase * math.pi)
				end
			end
			model.Rotation = math.sin(t * 2.6) * (4 + 5 * lift) + 10 * flinch
		end, { model = model, crouch = 3, rise = 4, pitch = -5, stopPitch = 18 })
end
