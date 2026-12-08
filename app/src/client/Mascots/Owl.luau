--!strict
-- Owl (KITE): barn owl traced from the reference sprite. Cream heart-shaped face, big dark eyes, small gold beak,
-- cream chest, and broad tawny wings in three feather tiers that stay hinged at the shoulders.
local Pixel = require(script.Parent.Pixel)

local PALETTE: { [string]: Color3 } = {
	o = Color3.fromHex("#1C0B0D"),
	b = Color3.fromHex("#D98F50"),
	s = Color3.fromHex("#A64F2B"),
	d = Color3.fromHex("#7A3220"),
	l = Color3.fromHex("#F8DDB9"),
	g = Color3.fromHex("#E8A62A"),
	k = Color3.fromHex("#1B0C10"),
	w = Color3.fromHex("#FFFFFF"),
}

-- Left half of each row plus the centre column; the right half mirrors it.
local BODY_HALF = {
	".........",
	"....sssss",
	"..sssssss",
	"..bbbbbbb",
	".bbllsbbb",
	".bblllsbb",
	".slllllsl",
	".slooolll",
	".slooolll",
	".slloolll",
	"obslllllg",
	"dbblllllg",
	"bobblllll",
	"bbdbbdlll",
	"sssdbbbbl",
	"..bllllll",
	"..bblllll",
	"..bblllll",
	"..bbbllll",
	"...bbllll",
	"...bbblll",
	"....bbbll",
	"....bbbbl",
	".....bbbb",
	".....ddo.",
	"....ddd..",
	".........",
}
local WING = {
	"..................",
	"............bbbo..",
	"........bbbbbbbb..",
	"......bbbbbbbbbo..",
	".....bbbbbbbbbo...",
	"....bbbbbbsssss...",
	"....bbbbsssssss...",
	"....bsssssssssd...",
	"bbbssssssddoo.....",
	"sssssssdddddo.....",
	"sssssdddddddd.....",
	"dddddddddddd......",
	"ddddddddo.........",
	"ooodddddd.........",
}
local WING_WIDTH = 18
local SHOULDER = Vector2.new(22, 0)
local WING_REST = 23 -- degrees above flat that the traced wing already points

local function mirror(list: { string }): { string }
	local out: { string } = {}
	for i, row in list do
		out[i] = row:reverse()
	end
	return out
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function glint(row: string, at: number): string
	return row:sub(1, at - 1) .. "w" .. row:sub(at + 1)
end

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#D98F50", "#A64F2B", "#F8DDB9", "#E8A62A", nil, {
		outline = Color3.fromHex("#1C0B0D"),
		palette = PALETTE,
	}, "scanlines")

	-- Wings first so the head and chest overlap their roots.
	local wings = {}
	for _, side in { -1, 1 } do
		local layer
		if side > 0 then
			layer = part(13, -18, WING)
		else
			layer = part(-13 - WING_WIDTH * 3, -18, mirror(WING))
		end
		wings[side] = Pixel.hinge(layer, side * SHOULDER.X, SHOULDER.Y, true)
		wings[side].Name = if side < 0 then "LeftWing" else "RightWing"
	end

	local rows: { string } = {}
	for i, half in BODY_HALF do
		rows[i] = half .. half:sub(1, 8):reverse()
	end
	rows[8] = glint(glint(rows[8], 6), 14)
	local body = part(-25, -39, rows)
	body.Name = "Body"

	return model,
		Pixel.motion(function(t, _energy, flinch, lift, _brake, flight, clock)
			local power = math.max(lift, if flight then flight.power else 0)
			local prep = if flight then flight.prep else 0
			local brake = if flight then flight.brake else 0
			-- Degrees the wing tips sit above flat. Idle: soft hover with relaxed, partly open wings.
			local up = 4 + 5 * math.sin(t * 2)
			if flight and flight.launch then
				-- After answering: downward sweep for the launch, then spread into the flat glide.
				local launch = flight.launch :: number
				up = 58 + (-48 - 58) * smooth(launch / 0.26)
				up += (2 - up) * smooth((launch - 0.26) / 0.5)
			elseif power > 0.001 and clock ~= 0 then
				-- Climb: lift into the raised pose and sweep back down.
				local stroke = 0.5 - 0.5 * math.cos(if flight then flight.phase * math.pi * 2 else t * 7)
				up = 62 - 90 * stroke
			end
			up += (58 - up) * math.clamp(prep, 0, 1)
			up += (4 - up) * math.clamp(brake, 0, 1)
			for side, wing in wings do
				wing.Rotation = side * (WING_REST - up)
			end
			model.Position = UDim2.fromOffset(0, math.sin(t * 1.8) * 2 + flinch * 3 + 3 * prep)
		end, { model = model, crouch = 4, rise = 3, pitch = -3, stopPitch = 8 })
end
