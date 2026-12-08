--!strict
local Pixel = require(script.Parent.Pixel)
local Ui = require(script.Parent.Parent.Ui)

local STYLE = {
	palette = {
		m = Color3.fromHex("#E87FB5"),
		t = Color3.fromHex("#9CC9E8"),
		v = Color3.fromHex("#F08AA8"),
		q = Color3.fromHex("#B9F3F5"),
	},
	outline = Color3.fromHex("#111111"),
}

local SHORT = { "mt", "mt", "mt", "mt", "mt", "mt", ".m" }
local LONG = { "mt", "mt", "mt", "mt", "mt", "mt", "mt", "mt", "mt", "tm", ".m" }

return function(parent: Instance): (Frame, Pixel.Animate)
	-- Opaque pastel jellyfish: a scalloped lavender-pink dome with a glossy highlight and blush, ribbon
	-- tentacles below. Nothing is translucent, so there is no ghost trail.
	local model, part = Pixel.rig(parent, "#F5B7EA", "#B66AB0", "#FFDDF6", "#E08AD6", nil, STYLE, "scanlines")

	local bubbles: { Frame } = {}
	for i = 1, 3 do
		bubbles[i] = part(0, 50, if i == 2 then { "q" } else { ".q.", "q.q", ".q." })
		bubbles[i].Visible = false
	end

	-- Five ribbon tentacles hinged under the dome.
	local tentacles = {}
	for i = 1, 5 do
		local x = -21 + (i - 1) * 9
		local rows = if i % 2 == 1 then LONG else SHORT
		tentacles[i] = { pivot = Pixel.hinge(part(x, 15, rows), x + 1.5, 15), x = x + 1.5 }
	end

	local dome = part(-24, -12, {
		"....bbbbbbbb....",
		"..bblllbbbbbbb..",
		".bblwbbbbbbbbbb.",
		"bbbbbbbbbbbbbbbb",
		"bbkkbbbbbbbbkkbb",
		"bbkkbbbbbbbbkkbb",
		"bvvbbbbkkbbbbvvb",
		"aaaaaaaaaaaaaaaa",
		".ss..ss..ss..ss.",
	})
	local domeScale = Ui.make("UIScale", { Parent = dome })

	return model,
		Pixel.motion(function(t, energy, flinch, lift, _brake, flight, clock)
			-- Idle: a soft rhythmic pulse. Climb: a firm contraction, then the tentacles stream out below.
			local power = if flight then math.clamp(flight.power * 1.2, 0, 1) else lift
			local pulse = math.max(0, math.sin(clock * 4)) * lift * power
			local scale = 1 + 0.03 * math.sin(clock * 2.2) * (1 - lift) - 0.07 * pulse
			domeScale.Scale = scale
			dome.Position = UDim2.fromOffset(-24 + 24 * (1 - scale), -12 + 13 * (1 - scale))
			for i, tentacle in tentacles do
				tentacle.pivot.Rotation = math.sin(clock * 2.4 + i * 0.9) * (9 + 5 * lift * (1 - power))
					+ (i - 3) * 2 * lift * power
				tentacle.pivot.Position = UDim2.fromOffset(tentacle.x, 1 + 14 * scale)
			end
			for i, bubble in bubbles do
				local rise = (clock * 0.5 + i / 3) % 1
				bubble.Visible = lift > 0.3 and rise < 0.85
				bubble.Position = UDim2.fromOffset(-18 + i * 14 + math.sin(clock * 2 + i) * 4, 56 - rise * 20)
			end
			model.Position = UDim2.fromOffset(0, math.sin(t * 1.7) * 2.2 * energy + 4 * flinch)
		end, { model = model, crouch = 5, rise = 4, pitch = -2, stopPitch = -6 })
end
