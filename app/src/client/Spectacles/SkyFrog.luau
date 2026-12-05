--!strict
local Kit = require(script.Parent.Kit)
local Pixel = require(script.Parent.Parent.Mascots.Pixel)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

local INK = Color3.fromHex("#0B0B12")
local CENTER = Vector2.new(0.5, 0.5)
local CYCLE = 2.8
local EXTEND = 1.17
local CATCH = 1.43
local RETRACT = 1.81
local RIPPLE_X = { -27, 19, -19, 9 }

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local pond, part = Pixel.rig(ctx.back, "#479FBC", "#2C698D", "#7FCCD5", "#51864A", nil, {
		palette = {
			m = Color3.fromHex("#6AAB55"),
			h = Color3.fromHex("#A5D575"),
			d = Color3.fromHex("#315A3E"),
		},
		outline = INK,
	}, "scanlines")
	pond.Name = "PixelPond"
	part(-39, -3, {
		".......llllllllllll.......",
		"....lllbbbbbbbbbbbblll....",
		"..llbbbbbbbbbbbbbbbbbbll..",
		".lbbbbbbbbbbbbbbbbbbbbbbb.",
		".bsbbbbbbbbbbbbbbbbbbbssb.",
		"...ssssbbbbbbbbbbbbssss...",
		"......ssssssssssssss......",
	})
	local ripples = {}
	for i, x in RIPPLE_X do
		ripples[i] = Screen.frame(pond, {
			Name = "RippleRow",
			Position = UDim2.fromOffset(x, 7 + i % 3 * 3),
			Size = UDim2.fromOffset(9, 1),
			BackgroundColor3 = Color3.fromHex(if i % 2 == 0 then "#A4DEE0" else "#6CBFD2"),
			BackgroundTransparency = 0,
		})
	end
	local pad = part(-21, -6, {
		"...hhhhhhh....",
		".hhmmmmmmmh...",
		"hmmmmammm...h.",
		"mmmmaaammmmmaa",
		".ddaaaaaaaaad.",
		"...ddddddd....",
	})
	pad.Name = "LilyPad"
	part(-35, 7, { ".hmm..", "hmm.hm", ".aadad", "..dd.." }).Name = "LilyPad"
	part(23, 3, { "..hhm.", "ma.mmh", ".amaad", "..dd.." }).Name = "LilyPad"
	part(-36, 2, { ".h..", ".mha", "daam" }).Name = "MossTuft"
	part(28, 8, { "..h..", "aamh.", ".daam" }).Name = "MossTuft"

	local tongue: { Frame } = {}
	for i = 1, 12 do
		local cell = Screen.frame(ctx.front, {
			Name = "TongueSegment",
			AnchorPoint = CENTER,
			Size = UDim2.fromOffset(6, 5),
			BackgroundTransparency = 0,
			Visible = false,
		})
		Kit.gradient(cell, Color3.fromHex("#FFABC1"), Color3.fromHex("#CB4A76"), 90)
		Ui.stroke(Color3.fromHex("#652945"), 1).Parent = cell
		tongue[i] = cell
	end
	local tip, tipPart =
		Pixel.rig(ctx.front, "#F27CA2", "#B84B72", "#FFD0DB", "#F5A4BC", nil, nil, "scanlines")
	tip.Name, tip.Visible = "TongueTip", false
	tipPart(-4.5, -3, { ".l.", "lbs", ".s." })

	local fly, flyPart =
		Pixel.rig(ctx.front, "#51495B", "#292739", "#91829A", "#B4E6E8", nil, nil, "scanlines")
	fly.Name = "PondFly"
	local up = flyPart(-7.5, -7, { "aw.wa", ".a.a." })
	local down = flyPart(-7.5, -2, { "a...a", "wa.aw" })
	up.Name, down.Name = "WingsUp", "WingsDown"
	flyPart(-4.5, -3, { ".l.", "lbs", ".s." })

	local feet = kit.bodyAnchor(ctx.body, "PondFrogModel", ctx.back, Vector2.new(0, 22))
	local mouth = kit.bodyAnchor(ctx.body, "PondFrogModel", ctx.front, Vector2.new(0, 12))
	local clock = 0
	return {
		frequency = 1.32,
		step = function(_dt, t)
			clock = t
		end,
		rest = function()
			clock = 0
		end,
		afterBody = function()
			local still = ctx.reduceMotion()
			local base = feet()
			pond.Position = UDim2.fromOffset(base.X, base.Y)
			for i, x in RIPPLE_X do
				local wave = math.sin(clock * 3 - i * 1.15)
				ripples[i].Position = UDim2.fromOffset(x + math.round(wave * 4), 7 + i % 3 * 3)
				ripples[i].Size = UDim2.fromOffset(10 + math.round(wave * 4), 1)
			end
			local t = clock % CYCLE
			local wobble = math.min(t, CATCH)
			local side = if math.floor(clock / CYCLE) % 2 == 0 then 1 else -1
			local origin = mouth()
			local target = origin
				+ Vector2.new(side * (38 + 8 * math.sin(wobble * 5)), -36 + 9 * math.cos(wobble * 8))
			fly.Visible = t < CATCH
			fly.Position = UDim2.fromOffset(math.round(target.X), math.round(target.Y))
			up.Visible = math.floor(clock * 22) % 2 == 0
			down.Visible = not up.Visible

			local reach = if still
				then 0
				else math.clamp(
					math.min((t - EXTEND) / (CATCH - EXTEND), (RETRACT - t) / (RETRACT - CATCH)),
					0,
					1
				)
			local endPoint = origin:Lerp(target, reach)
			local count = math.min(#tongue, math.ceil((endPoint - origin).Magnitude / 5))
			for i, cell in tongue do
				cell.Visible = i <= count
				if cell.Visible then
					local p = origin:Lerp(endPoint, (i - 0.5) / count)
					cell.Position = UDim2.fromOffset(math.round(p.X), math.round(p.Y))
				end
			end
			tip.Visible = reach > 0
			tip.Position = UDim2.fromOffset(math.round(endPoint.X), math.round(endPoint.Y))
		end,
	}
end
