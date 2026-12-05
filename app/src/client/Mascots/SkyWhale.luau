--!strict
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#345EA9", "#20386F", "#89B5E1", "#98F6F6", nil, nil, true)

	-- Both tips, the crescent notch and the tapered peduncle belong to this single fluke.
	local fluke = Pixel.hinge(
		part(-51, -13, {
			"l...........",
			"lbl.........",
			".lbl........",
			".lblbb......",
			"..lbbbbbbbbb",
			"...bbbbbbbbb",
			"..bbbs......",
			".bbs........",
			"ls..........",
		}),
		-22,
		1
	)
	local fin = Pixel.hinge(
		part(-14, 6, {
			"....llbb.",
			"...lbbbs.",
			"..lbbbss.",
			".lbbs....",
			"lss......",
		}),
		5,
		9
	)
	part(-27, -15, {
		".......llklaall...",
		".....llbbbbbbbbll.",
		"...lbbblbblbbbbbbll",
		"..lbbblabbbbbbbkbbl",
		"lllbbbbbbbbbbblkbbl",
		"bbbbbbbbabbbbbbbbbbb",
		"sbbbbbbbbblblllllls.",
		"..sbbbblllssllssll.",
		"....sslssllsslls...",
		"......ssllsslls....",
		".........ssss......",
	})

	local function pose(t: number, energy: number, flinch: number, lift: number)
		local swim = t * 2.2
		model.Position = UDim2.fromOffset(0, math.sin(swim) * 2.5 * energy - 3 * lift + 4 * flinch)
		model.Rotation = math.sin(swim) * 3 + 7 * flinch - 5 * lift
		fluke.Rotation = math.sin(swim - 0.8) * (11 + 4 * lift)
		fin.Rotation = math.sin(swim - 0.4) * 6
	end
	return model, Pixel.motion(pose, { model = model, crouch = 3, rise = 3, pitch = -3, stopPitch = 9 })
end
