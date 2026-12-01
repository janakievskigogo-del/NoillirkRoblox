--!strict
-- Hot-Air Balloon (CLOUD NINE): striped envelope with seams, ropes, a woven basket and a burner.
-- Ascent: the envelope swells, the burner glows and the basket swings in a damped arc.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#E8604C", "#B23A2E", "#F6C453", "#8B5A2B")

	local envelope = part(-16, -27, {
		"...blblb...",
		".bblblblbb.",
		"bbblblblbbb",
		"bbblblblbbb",
		"bbblblblbbb",
		".bblblblbb.",
		"..sblblbs..",
		"...sssss...",
	})
	local swell = Instance.new("UIScale")
	swell.Parent = envelope
	local burner = part(-1, -3, { "g" })
	local basket =
		Pixel.hinge(part(-10, -3, { "k.....k", ".k...k.", "..aaa..", "..asa..", "..aaa.." }), 0, -3)

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			swell.Scale = 1 + 0.05 * lift * (0.5 + 0.5 * math.sin(t * 3))
			burner.Visible = lift > 0.2 and math.sin(t * 6) > -0.3
			basket.Rotation = math.sin(t * 1.8) * 4 * math.exp(-flinch) + lift * math.sin(t * 3.6) * 3
		end)
end
