--!strict
local Pixel = require(script.Parent.Pixel)
local Plumage = require(script.Parent.Plumage)
local Screen = require(script.Parent.Parent.Screen)

local PALETTE = {
	o = Color3.fromHex("#0B101B"),
	d = Color3.fromHex("#1E293B"),
	s = Color3.fromHex("#334155"),
	m = Color3.fromHex("#CBD5E1"),
	h = Color3.fromHex("#E2E8F0"),
	w = Color3.fromHex("#FFFFFF"),
	p = Color3.fromHex("#F8CABB"),
	q = Color3.fromHex("#CD948C"),
	b = Color3.fromHex("#B8862B"),
	g = Color3.fromHex("#F4C86C"),
	c = Color3.fromHex("#7DD3FC"),
	l = Color3.fromHex("#297AA2"),
	t = Color3.fromHex("#82472E"),
	r = Color3.fromHex("#B8794D"),
}
local BODY = {
	"...................hhh.....",
	".................hwwwwh....",
	"................sbbgbww....",
	"...............hwbclbwhpp..",
	".............ssshbgbswpppp.",
	"..........sddssshhwwwww.qpq",
	".....sdsssmmmmmmhhwwwwm...q",
	"..dsmmhhwwwwhwwwwwwwwwm....",
	"dssmmhhhwwwwwwwwwwwwhm.....",
	"..sdsmhhhhwwwwwwwwhhm......",
	".....dsmmhhhhhhhhmm........",
	".......dsmmmmm.............",
}
local SCARF = {
	"..rr",
	".rrt",
	"trt.",
	".t..",
}
local SCARF_ENDS = {
	{ ".........rr", "......rrrtt", "..rrrttt...", "rtttt......" },
	{ ".......rrt", "....rtttt.", ".rttt....." },
}
local SPAN, WRIST, TIP_JOINT = 34, 12, 24

local function wingGrid(): Plumage.Grid
	local grid = Plumage.grid(SPAN, 7)
	for x = 2, SPAN - 1 do
		local u = (x - 2) / (SPAN - 3)
		local top = math.floor(2 + u ^ 3 * 2.4)
		local bottom = math.floor(6 - u ^ 4 * 1.3)
		for y = top, bottom do
			local glyph = if x >= 29
				then (if y == top then "s" else "d")
				elseif y == top then "w"
				elseif y == bottom then "d"
				elseif y == bottom - 1 then "s"
				else "h"
			Plumage.set(grid, x, y, glyph)
		end
	end
	-- Shingled diagonal secondaries under a long, bright leading edge.
	for i = 9, 0, -1 do
		Plumage.feather(
			grid,
			Vector2.new(1.5 + i * 2.9, 2.4),
			Vector2.new(0.8, 0.6),
			5.3,
			1.15,
			function(t, side, x, y)
				local base = Plumage.get(grid, x, y)
				if base == "." or base == "d" or base == "w" then
					return nil
				end
				if t > 0.72 or x >= 29 then
					return if side < 0 then "s" else "d"
				end
				return if side < -0.3 then "w" elseif side > 0.35 then "m" else "h"
			end
		)
	end
	Plumage.outline(grid, "o")
	return grid
end

local WING = Plumage.rows(wingGrid())
local function wingSection(first: number, last: number, side: number): { string }
	local rows = {}
	for y, row in WING do
		local section = row:sub(first, last)
		rows[y] = if side < 0 then section:reverse() else section
	end
	return rows
end

local function outlined(rows: { string }): { string }
	local grid = Plumage.grid(#rows[1] + 2, #rows + 2)
	Plumage.stamp(grid, 2, 2, rows)
	Plumage.outline(grid, "o")
	return Plumage.rows(grid)
end

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#FFFFFF", "#334155", "#E2E8F0", "#F8CABB", nil, {
		outline = PALETTE.o,
		palette = PALETTE,
	}, "scanlines")
	local wings = {}
	for _, side in { -1, 1 } do
		local wingName = if side < 0 then "LeftWing" else "RightWing"
		local function joint(first: number, last: number, pivot: number, name: string): Frame
			local x = if side < 0 then -last * 3 else (first - 1) * 3
			local layer = part(x, -13, wingSection(first, last, side), 0)
			layer.Name = wingName .. name
			layer.Size = UDim2.fromOffset(0, 0)
			return Pixel.hinge(layer, (pivot - 1) * 3 * side, -4, true)
		end
		-- Keep two feather columns on either side of each joint to cover the bend.
		local tip = joint(TIP_JOINT - 2, SPAN, TIP_JOINT, "TipJoint")
		local outer = joint(WRIST - 2, TIP_JOINT + 2, WRIST, "Outer")
		local arm = joint(1, WRIST + 2, 2, "")
		outer.Parent = arm
		outer.Position = UDim2.fromOffset((WRIST - 2) * 3 * side, 0)
		tip.Parent = outer
		tip.Position = UDim2.fromOffset((TIP_JOINT - WRIST) * 3 * side, 0)
		Screen.frame(tip, {
			Name = wingName .. "Tip",
			Position = UDim2.fromOffset((SPAN - TIP_JOINT - 1) * 3 * side, 0),
			Size = UDim2.fromOffset(0, 0),
		})
		wings[side] = { arm = arm, outer = outer, tip = tip }
	end

	local body = part(-42, -23, outlined(BODY), 0)
	body.Name = "GliderBody"
	local ends = {}
	for i, rows in SCARF_ENDS do
		local endY = -1 + (i - 1) * 3
		local scarfEnd = Pixel.hinge(part(13 - #rows[1] * 3, endY, outlined(rows), 0), 13, endY + 4, true)
		scarfEnd.Name = "ScarfEnd" .. i
		ends[i] = scarfEnd
	end
	local scarf = part(11, -4, outlined(SCARF), 0)
	scarf.Name = "AviatorScarf"

	return model,
		Pixel.motion(function(t, _energy, flinch, lift, _brake, flight, clock)
			local cycle = (if flight then flight.phase else t * 0.9) * math.pi * 2
			local power = math.clamp(math.max(lift, if flight then flight.power else 0), 0, 1)
			local beat = if clock == 0 then 0 else (1 - math.cos(cycle)) * 0.5 * power
			-- A phase offset travels along the feathers. Multiplying by the stroke envelope
			-- brings all three joints to the same level at the end of each cycle.
			local shoulderSweep = 28 * beat
			local wristSweep = (55 + 4 * math.sin(cycle - 0.4)) * beat
			local tipSweep = (82 + 6 * math.sin(cycle - 0.8)) * beat
			for side, wing in wings do
				wing.arm.Rotation = side * shoulderSweep
				wing.outer.Rotation = side * (wristSweep - shoulderSweep)
				wing.tip.Rotation = side * (tipSweep - wristSweep)
			end
			for i, scarfEnd in ends do
				scarfEnd.Rotation = if clock == 0
					then 0
					else math.sin(clock * (4 + 5 * power) - i * 0.8) * (6 + 5 * power)
			end
			model.Position = UDim2.fromOffset(0, math.sin(clock * 1.65) * 1.6 + 2 * flinch)
		end, { model = model, crouch = 2, rise = 3, pitch = 0, stopPitch = 0 })
end
