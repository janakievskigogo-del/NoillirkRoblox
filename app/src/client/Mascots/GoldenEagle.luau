--!strict
local Pixel = require(script.Parent.Pixel)

local STYLE = {
	palette = { g = Color3.fromHex("#FFD426"), k = Color3.fromHex("#1B1208") },
	outline = Color3.fromHex("#111111"),
}

-- Wing angle keys across one wingbeat: { phase, near wing lift, far wing lift } in degrees.
-- WINDUP pulls the wings back, POWER DOWNSTROKE sweeps them down, SOAR UPWARD throws them high and
-- GLIDE DRIFT holds them wide and banked.
local BEAT = {
	{ 0, 52, 44 },
	{ 0.22, -30, -34 },
	{ 0.5, 78, 66 },
	{ 0.78, 28, 22 },
	{ 1, 52, 44 },
}
local GLIDE_NEAR, GLIDE_FAR = 28, 22

-- Doubles every row so the wings read as broad, layered feathers.
local function tall(rows: { string }): { string }
	local out: { string } = {}
	for _, row in rows do
		table.insert(out, row)
		table.insert(out, row)
	end
	return out
end

local function beat(phase: number): (number, number)
	for i = 2, #BEAT do
		local a, b = BEAT[i - 1], BEAT[i]
		if phase <= b[1] then
			local u = (phase - a[1]) / (b[1] - a[1])
			u = u * u * (3 - 2 * u)
			return a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u
		end
	end
	return BEAT[1][2], BEAT[1][3]
end

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#E6A132", "#8C4E12", "#FFF3D1", "#C87D20", nil, STYLE, "scanlines")

	-- Far wing (behind), then the near wing; both hinge at the shoulders and extend sideways when at rest.
	local farRows = {
		"ssssssssssss..",
		"aaaaaaaaaaass.",
		"aabaabaabaabss",
		"abbabbabbabbas",
		"bsabbsabbsabs.",
		"bbs.sbs.sbs...",
		"bss.ss..ss....",
	}
	for i, row in farRows do
		farRows[i] = row:gsub("b", "a")
	end
	local far = Pixel.hinge(part(6, -29, tall(farRows)), 6, -8)
	local near = Pixel.hinge(
		part(-65, -31, tall({
			"......ssssssssssssss",
			"....ssaaaaaaaaaaaaaa",
			"..ssaabaabaabaabaaaa",
			".sabbabbabbabbabbaaa",
			"sabbsabbsabbsabbsaab",
			"sbs.sbs.sbs.sbsabbbb",
			"ss..ss..ss..ss..bbbb",
			"................sbbb",
			"..................ss",
		})),
		-5,
		-4
	)
	local tail = Pixel.hinge(
		part(-24, 15, {
			"......sbbbbs.",
			"....ssbabbbs.",
			"..ssbbabbabs.",
			".sbbabbabbbs.",
			"sbbsbbasbbs..",
			"sbs.sbs.sbs..",
			"ss..ss..ss...",
		}),
		-3,
		15
	)
	part(-12, -9, {
		"..bbbbbbbb..",
		".bbbbabbbbb.",
		"bbbbaabbbbbb",
		"bbbaabbbabbb",
		"bbabbbbbaabb",
		"bbbbbbabbbbb",
		".bbbbbbbbbb.",
		".bbabbbbabb.",
		"..bbbbbbbb..",
		"...sbbbbs...",
	})
	local talons = part(-6, 21, {
		"..s..s..",
		".gg..gg.",
		"g.g..g.g",
	})
	part(-3, -30, {
		"...llllll...",
		"..llllllll..",
		".lllsllllggg",
		".llllkklgggg",
		".lllllllgggs",
		"..lllllll.gs",
		"..wlllllll..",
		"...wlllll...",
	})

	return model,
		Pixel.motion(function(t, energy, flinch, lift, _brake, flight, clock)
			-- Hover: wide wings flap and bob gently; the eagle never touches the ground.
			local flap = math.sin(clock * 3.1)
			local nearIdle = 32 + 14 * flap
			local farIdle = 28 + 14 * math.sin(clock * 3.1 + 0.5)
			local phase = if flight then flight.phase elseif clock > 0 then (clock * 1.6) % 1 else 0.5
			local nearBeat, farBeat = beat(phase)
			local drive = if flight then math.clamp(flight.power * 1.25 + flight.prep * 2, 0, 1) else 1
			nearBeat += (GLIDE_NEAR - nearBeat) * (1 - drive)
			farBeat += (GLIDE_FAR - farBeat) * (1 - drive)
			local brake = if flight then flight.brake else 0
			near.Rotation = nearIdle + (nearBeat - nearIdle) * lift + 18 * brake
			far.Rotation = -(farIdle + (farBeat - farIdle) * lift + 18 * brake)
			local beatLift = -3 + 3 * math.cos(phase * math.pi * 2)
			local bob = math.sin(t * 1.8) * 2.4 * energy
			model.Position = UDim2.fromOffset(0, bob + beatLift * lift - 4 * lift + 4 * flinch)
			tail.Rotation = math.sin(clock * 2.2) * 4 + 6 * lift
			talons.Rotation = -8 * lift * (1 - math.clamp(phase * 4, 0, 1))
			model.Rotation = math.sin(clock * 1.6) * 2 - lift * 6 + flinch * 10
		end, { model = model, crouch = 5, rise = 4, pitch = -3, stopPitch = 10 })
end
