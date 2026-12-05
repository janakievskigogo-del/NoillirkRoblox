--!strict
local Pixel = require(script.Parent.Pixel)
local Kit = require(script.Parent.Parent.Spectacles.Kit)
local Screen = require(script.Parent.Parent.Screen)

local ROPE = Color3.fromHex("#4A2A22")
local ENVELOPE_WIDTH = 19
local ENVELOPE_INSETS = { 6, 4, 3, 2, 1, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6 }
local GORE_COUNT = 7
local CENTER_Y = 8 -- Keep the envelope and basket centred in the room badge as well as the stage.

local function envelopeRows(): { string }
	local rows = {}
	local halfHeight = (#ENVELOPE_INSETS - 1) / 2
	for row, inset in ENVELOPE_INSETS do
		local width = ENVELOPE_WIDTH - 2 * inset
		local y = (row - 1) / halfHeight - 1
		local cells = table.create(width)
		for column = 1, width do
			local x = (2 * column - 1) / width - 1
			-- Equal angles around the envelope put narrower gores at the sides.
			local gore = math.floor((math.asin(x) / math.pi + 0.5) * GORE_COUNT)
			local ramp = if gore % 2 == 0 then "Rrd" else "Ccs"
			local facing = math.sqrt(math.max(0, 1 - x * x - y * y))
			local light = facing * 0.76 - x * 0.52 - y * 0.38
			local tone = if light > 0.73 then 1 elseif light > 0.37 then 2 else 3
			cells[column] = ramp:sub(tone, tone)
		end
		local padding = string.rep(".", inset)
		rows[row] = padding .. table.concat(cells) .. padding
	end
	return rows
end

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#E0624F", "#C44B3C", "#F6E7C8", "#8B5A2B", nil, {
		palette = {
			R = Color3.fromHex("#F98B75"),
			r = Color3.fromHex("#E0624F"),
			d = Color3.fromHex("#C44B3C"),
			C = Color3.fromHex("#FFF3D9"),
			c = Color3.fromHex("#F6E7C8"),
			s = Color3.fromHex("#E5CFA6"),
			h = Color3.fromHex("#B47C43"),
			u = Color3.fromHex("#6B4220"),
			p = Color3.fromHex("#DAB48B"),
			t = Color3.fromHex("#A76F48"),
		},
		outline = Color3.fromHex("#281916"),
	}, "scanlines")

	local function cord(parentFrame: Frame, points: { Vector2 })
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local rope = Screen.frame(parentFrame, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = ROPE,
				BackgroundTransparency = 0,
			})
			Kit.aim(rope, a.X, a.Y, b.X, b.Y, 1)
		end
	end

	local cables = Kit.group(model, 0, 0)
	cables.Name = "SuspensionCables"
	for _, side in { -1, 1 } do
		cord(cables, { Vector2.new(side * 23, -10), Vector2.new(side * 7, 17) })
		cord(cables, { Vector2.new(side * 8, 5), Vector2.new(side * 6, 17) })
	end

	local envelope = part(-ENVELOPE_WIDTH * 3 / 2, -45, envelopeRows())
	envelope.Name = "Envelope"

	local net = Kit.group(model, 0, 0)
	net.Name = "RopeNet"
	for _, side in { -1, 1 } do
		cord(net, {
			Vector2.new(side * 3, -44),
			Vector2.new(side * 16, -37),
			Vector2.new(side * 24, -31),
		})
	end
	cord(net, { Vector2.new(-28, -20), Vector2.new(28, -20) })

	local basket = part(-7, 17, {
		"hhhaa",
		"hauau",
		"auhhu",
		".auu.",
	})
	basket.Name = "WovenBasket"
	for i, x in { -10, 5 } do
		local bag = part(x, 19, { ".h", "pt", "tu" })
		bag.Name = "Sandbag" .. i
	end
	local burnerNozzle = Kit.group(model, 0, 17)
	burnerNozzle.Name = "BurnerNozzle"

	return model,
		Pixel.motion(function(t, _energy, _flinch, lift)
			model.Position = UDim2.fromOffset(0, CENTER_Y + math.sin(t * 2.1) * (0.6 + 1.4 * lift))
		end, { model = model, crouch = 1, rise = 5, pitch = 0, stopPitch = 3 })
end
