--!strict
local Pixel = require(script.Parent.Pixel)
local Feathers = require(script.Parent.Parent.Spectacles.Feathers)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#EFE7CF", "#A19B91", "#4DE8FF", "#286DC7", nil, nil, "scanlines")

	local wings = {
		Feathers.bone(model, -7, -12, { span = 51, side = -1, glow = 0.35 }),
		Feathers.bone(model, 7, -12, { span = 51, side = 1, glow = 0.35 }),
	}
	local tail = Pixel.hinge(
		part(-36, -1, {
			"......b.b...",
			"...bbbbbbbb.",
			".bbbbssss...",
			"bs..........",
		}),
		-13,
		4
	)
	local tip = Pixel.hinge(
		part(-48, 6, {
			".b......",
			"bbb.....",
			".bbbsbb.",
			".ss.....",
		}),
		-33,
		9
	)
	tip.Parent = tail
	tip.Position = UDim2.fromOffset(-20, 5)

	part(-18, -10, {
		"...b..b..b......",
		"..bbbbbbbbbbb...",
		"..bbbbbbbbsss...",
		"...b..b..b..b...",
		"...b..b..b..b...",
		"...s..s..s..s...",
	})
	local claw = Pixel.hinge(
		part(-4, 3, {
			".bb....",
			".bb....",
			"..bb...",
			"..bb...",
			"...bss.",
		}),
		-1,
		4
	)
	part(9, -22, { "..bb.", ".bb..", "bbb.." })
	local skull = Pixel.hinge(
		part(13, -38, {
			".b...b.....",
			".b...b.....",
			"..bbbbb....",
			"..bbbbb....",
			".bbwbbbb...",
			".bkkabbbb..",
			".bkkabbbb..",
			"..bbbbsssb.",
			"...b.b.b...",
		}),
		15,
		-19
	)
	local jaw = Pixel.hinge(
		part(15, -17, {
			".s.......",
			".bs.b.s..",
			"..bbbbbbb",
			"...ssss..",
		}),
		18,
		-15
	)
	jaw.Name = "Jaw"
	jaw.Parent = skull
	jaw.Position = UDim2.fromOffset(3, 4)

	local function pose(t: number, flinch: number, lift: number, flight: Pixel.FlightPose?)
		local phase = t * (1.7 + lift * 1.1)
		local wave = math.sin(phase)
		tail.Rotation = wave * (11 + lift * 12)
		tip.Rotation = math.sin(phase - 0.8) * (9 + lift * 11)
		skull.Rotation = math.sin(phase + 0.55) * 5 + flinch * 7 - lift * 7
		jaw.Rotation = 8 + math.sin(phase * 1.65) * 4 + lift * 14 + flinch * 10
		claw.Rotation = -wave * 9 - lift * 19
		local cycle = if flight then flight.phase * math.pi * 2 else 0
		local power = if flight then flight.power else 0
		local stroke = -math.cos(cycle) * power
		local lag = -math.cos(cycle - math.pi * 0.24) * power
		for _, wing in wings do
			Feathers.pose(wing, lift * 2 + 26 * stroke, lift * 5 + 17 * lag, lift * (1 + lag) * 0.5)
		end
	end
	return model,
		Pixel.motion(function(t, _energy, flinch, lift, _brake, flight)
			pose(t, flinch, lift, flight)
		end, { model = model, crouch = 6, rise = 5, pitch = -7, stopPitch = 16 })
end
