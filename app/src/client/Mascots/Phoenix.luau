--!strict
local Pixel = require(script.Parent.Pixel)

local PALETTE: { [string]: Color3 } = {
	o = Color3.fromHex("#1A0A0A"),
	d = Color3.fromHex("#8A0E1C"),
	r = Color3.fromHex("#C9182B"),
	f = Color3.fromHex("#FF5400"),
	a = Color3.fromHex("#FF9F1C"),
	y = Color3.fromHex("#FFD426"),
	w = Color3.fromHex("#FFF066"),
}

-- Pixel art traced cell by cell from the Phoenix reference (one character = one square pixel, drawn at 2x so
-- each is a crisp 6 px square). The head, neck and chest are ONE continuous silhouette; the wings hinge at the
-- shoulders behind it; the tail is three feathers.
local BODY = {
	"...................ff....",
	"................ffffffa...",
	"..............fffffffffaa",
	"..........ffffffff.fffff.",
	".........ffffffaoffffffa.",
	"........ffffaaoooyyffffa.",
	".yyyyyy.fffooyyyyfffffa..",
	"yyyyyyyyyyfffooffffff....",
	"yyyyyyyyyyyyyfffffff.....",
	"yyyyyooyyyyyaffffff......",
	"yyyy...ooyyyyaffff.......",
	"yy......ooyyyaffff.......",
	"y........oayyaffff.......",
	".........ooyyyfff........",
	"..........oyyyfff........",
	".......oyyyyffro.........",
	"......ooyyyffooooo.......",
	".....ooyyyyffoo..........",
	"....ooyyyyfffy...........",
	"....oyyyyyyff............",
	".....yyyyyyyff...........",
	".....yyyyyyyff...........",
	".....oyyyyyyaf...........",
	".....oyyyyyyafff.........",
	"......oyyyyyffff.........",
	"......oyyyyyffff.........",
	".......oyyyffff..........",
	"........yyyfff...........",
	".........yfff............",
	".........off.............",
	".........ffa.............",
	".........ffo.............",
}
local WING = {
	"..........................",
	"......................o...",
	".....................rr...",
	"....................rrr...",
	"...................rrrr...",
	".................orrrrr...",
	".................rrrrro...",
	"................frrrrr....",
	"..............yyffrrro....",
	"...........oyyyyffrrr.....",
	"..........yyyyyffrrro.....",
	".........yyyyyyffrrooo.or.",
	"........yyyyyyffrooooorrr.",
	".......oyyyyyyfrooorrrrr..",
	".......oyyyyyffffrrrrrrr..",
	"......oyyyyyyffffrrrrrr...",
	"....ooyyyyyyyfffrrrrrr....",
	"....yyyyyyyyfffrrrrrro....",
	".yyyyyyyyyyffffrrrrro.....",
	"yyyyyyyyffffffrrrroo......",
	"yyyyyyffffffooooooooo.....",
	"yyyyfffffffffrrrrrrrro....",
	"ffffffffffffrrrrrrrro.....",
	"fffffffffffrrrrrrrro......",
	"..rffffffrrrrrrrrro.......",
	"..rrrrrrooorrrrroo........",
	"..oorrrrrooooo............",
	".oooorrrrrrrr.............",
	"ooooooorrrrrr.............",
}
local TAIL = {
	"foorrrooo...",
	"ooorrrrr....",
	"orrrrrrro...",
	"rrrrorrrro..",
	"rrrrrorrrr..",
	"rorrrrorrr..",
	"rorrrrooor..",
	"roorrroo....",
	"ro.orro.....",
	"r...oro.....",
	"o....oo.....",
	".....oo.....",
	"............",
}
-- Art-grid origin of each piece, relative to the body centre column (31) and shoulder row (22), in cells.
local WING_WIDTH = 26
local SHOULDER = Vector2.new(15, 3)
local WING_REST = 44 -- degrees above flat that the traced wing already points

local function mirror(list: { string }): { string }
	local out: { string } = {}
	for i, row in list do
		out[i] = row:reverse()
	end
	return out
end

local TONE: { [string]: number } = { w = 0.04, y = 0.18, a = 0.36, f = 0.54, r = 0.76, d = 0.92 }

-- Re-ramps the traced colours into six shades: lemon, gold, amber, orange, crimson, deep crimson. A gradient out
-- from `cx, cy` plus a checkerboard offset gives pixel dithering at every band edge.
local function shade(rows: { string }, cx: number, cy: number, reach: number, spread: number): { string }
	local out: { string } = {}
	for r, row in rows do
		local chars = table.create(#row, ".")
		for c = 1, #row do
			local ch = row:sub(c, c)
			local tone = TONE[ch]
			if tone then
				local dist = math.sqrt((c - cx) ^ 2 + (r - cy) ^ 2) / reach
				tone = (1 - spread) * tone + spread * dist * 1.05 + (if (c + r) % 2 == 0 then 0.045 else -0.045)
				ch = if tone < 0.11 then "w" elseif tone < 0.27 then "y" elseif tone < 0.45 then "a" elseif tone < 0.65 then "f" elseif tone < 0.85 then "r" else "d"
			end
			chars[c] = ch
		end
		out[r] = table.concat(chars)
	end
	return out
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#FF5A23", "#F42A2A", "#FFC80C", "#FF7D1E", 1.7, {
		outline = PALETTE.o,
		palette = PALETTE,
	}, "scanlines")

	-- Wings first so the head and chest overlap their roots.
	local WING_S = shade(WING, 1.5, 21.5, 26, 0.6)
	local wings = {}
	for _, side in { -1, 1 } do
		local layer
		if side > 0 then
			layer = part(12, -60, WING_S)
		else
			layer = part(-12 - WING_WIDTH * 3, -60, mirror(WING_S))
		end
		wings[side] = Pixel.hinge(layer, side * SHOULDER.X, SHOULDER.Y, true)
		wings[side].Name = if side < 0 then "LeftWing" else "RightWing"
	end

	local tail = Pixel.hinge(part(6, 27, shade(TAIL, 5, 0, 12, 0.5)), 18, 27, true)
	tail.Name = "Tail"
	local body = part(-30, -57, shade(BODY, 12, 20, 20, 0.45))
	body.Name = "Body"

	return model,
		Pixel.motion(function(t, _energy, flinch, lift, _brake, flight, clock)
			local power = math.max(lift, if flight then flight.power else 0)
			local prep = if flight then flight.prep else 0
			local brake = if flight then flight.brake else 0
			-- Degrees the wing tips sit above flat. Idle: gentle hover with shallow wingbeats.
			local up = 14 + 10 * math.sin(t * 3)
			local bank = 0
			if flight and flight.launch then
				-- After answering: sweep the wings down for the launch, then open into the flat glide.
				local launch = flight.launch :: number
				up = 50 + (-34 - 50) * smooth(launch / 0.26)
				up += (6 - up) * smooth((launch - 0.26) / 0.5)
				bank = smooth((launch - 0.7) / 0.5) * math.sin(launch * 1.8) * 7
			elseif power > 0.001 and clock ~= 0 then
				-- Climb: lift into a V and sweep back down.
				local stroke = 0.5 - 0.5 * math.cos(if flight then flight.phase * math.pi * 2 else t * 7)
				up = 50 - 70 * stroke
			end
			up += (46 - up) * math.clamp(prep, 0, 1)
			up += (12 - up) * math.clamp(brake, 0, 1)
			for side, wing in wings do
				wing.Rotation = side * (WING_REST - up) + bank
			end
			tail.Rotation = math.sin(t * 2.4) * 5
			model.Position = UDim2.fromOffset(0, math.sin(t * 2) * 2.2 + flinch * 3 + 4 * prep)
		end, { model = model, crouch = 4, rise = 5, pitch = 0, stopPitch = 7 })
end
