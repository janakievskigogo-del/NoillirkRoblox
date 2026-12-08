--!strict
local Kit = require(script.Parent.Kit)
local Pixel = require(script.Parent.Parent.Mascots.Pixel)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

local CENTER = Vector2.new(0.5, 0.5)
local CYCLE = 2.8
local EXTEND = 1.17
local CATCH = 1.43
local RETRACT = 1.81

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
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
