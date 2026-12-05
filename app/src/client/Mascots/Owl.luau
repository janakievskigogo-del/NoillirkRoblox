--!strict
-- Owl (KITE): upright teardrop body, ear tufts, large forward eyes, layered cream chest.
-- Ascent: wings stay tucked for a silent moonlit glide.
local Pixel = require(script.Parent.Pixel)
local Feathers = require(script.Parent.Parent.Spectacles.Feathers)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#8A6440", "#5A3E27", "#E9D9B8", "#F2B134", nil, {
		outline = Color3.fromHex("#0B0B12"),
		palette = { g = Color3.fromHex("#FFD46C") },
	})

	local wings = Feathers.birdPair(model, "Owl", 9, -4, 25)
	part(-14, -21, { "s.......s", "ss.....ss" })
	part(-14, -15, {
		".bbbbbbb.",
		"bbbbbbbbb",
		"bbbbbbbbb",
		"bbbbabbbb",
		"bbbllbbbb",
		"bbllllbbb",
		"bbllllbbb",
		".bblllbb.",
		"..bbbbb..",
		"..a...a..",
	})
	-- The middle cell of each disc is the pupil. Mount the disc and lid in the same body space.
	local leftPupilX, rightPupilX, pupilY = -8, 4, -9
	for _, pupilX in { leftPupilX, rightPupilX } do
		part(pupilX - 3, pupilY - 3, { ".w.", "gkg", ".w." })
	end
	local lids = part(leftPupilX, pupilY, { "b...b" }, 0)
	lids.Name = "Eyelids"

	return model,
		Pixel.motion(function(t, _energy, flinch, lift, _brake, flight)
			Feathers.birdMotion(wings, t, lift, flight)
			lids.Visible = (t + 0.8) % 4.2 < 0.16 or flinch > 0
		end, { model = model, crouch = 4, rise = 3, pitch = -3, stopPitch = 8 })
end
