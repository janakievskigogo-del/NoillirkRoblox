--!strict
local Pixel = require(script.Parent.Parent.Mascots.Pixel)
local Kit = require(script.Parent.Kit)

local REVEAL_SECONDS = 0.6

local function sunRows(): { string }
	local rows: { string } = {}
	for y = -7, 7 do
		local cells = {}
		for x = -7, 7 do
			local edge = math.max(math.abs(x), math.abs(y), math.ceil((math.abs(x) + math.abs(y)) * 2 / 3))
			table.insert(
				cells,
				if edge > 7
					then "."
					elseif edge == 7 then "a"
					elseif edge >= 5 then "s"
					elseif x + y < 0 then "l"
					else "b"
			)
		end
		table.insert(rows, table.concat(cells))
	end
	return rows
end

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local sky, skyPart = Pixel.rig(ctx.back, "#FFE9A3", "#FFD36B", "#FFF8D2", "#FFBE50", nil, {
		outline = Color3.fromHex("#473624"),
		palette = {
			w = Color3.fromHex("#FFFCED"),
			c = Color3.fromHex("#FCEAD1"),
			d = Color3.fromHex("#E7C9AD"),
			e = Color3.fromHex("#CCA88B"),
		},
	}, "scanlines")
	sky.Name = "BalloonSky"
	skyPart(27, -59, sunRows()).Name = "PixelSun"
	local cloud = skyPart(-65, -17, {
		"........www.......",
		"......wwwwwc......",
		"...wwwwwwwwcc.....",
		"..wwwcwwwwcccwww..",
		".wwwwwwccccwwwwcc.",
		"wwcccccccccccccccd",
		".cccccccddddddddde",
		"...ddddddeeeeeee..",
	}, 0.1)
	cloud.Name = "BalloonCloud"
	Pixel.fade(sky, 1)

	local burner, flamePart =
		Pixel.rig(ctx.front, "#FF8A22", "#DE4C17", "#FFF1A8", "#FFC446", nil, nil, "scanlines")
	burner.Name = "BurnerFlame"
	local frames = {
		flamePart(-4, -9, { ".b.", "bal", "blb" }, 0),
		flamePart(-4, -9, { "b..", "lab", "blb" }, 0),
		flamePart(-4, -9, { "..b", ".al", "blb" }, 0),
		flamePart(-4, -9, { "...", "ala", "slb" }, 0),
	}
	for _, frame in frames do
		frame.Visible = false
	end
	local anchor = kit.bodyAnchor(ctx.body, "BurnerNozzle", ctx.front, Vector2.zero)
	local reveal = 0

	local function flame(index: number)
		for i, frame in frames do
			frame.Visible = i == index
		end
	end

	return {
		frequency = 1.8,
		visibility = function(visible)
			if not visible then
				reveal = 0
				Pixel.fade(sky, 1)
				flame(0)
			end
		end,
		step = function(dt, clock, _alpha)
			reveal = math.min(1, reveal + dt / REVEAL_SECONDS)
			Pixel.fade(sky, 1 - reveal * reveal * (3 - 2 * reveal))
			cloud.Position = UDim2.fromOffset(-65 + math.round(3 * math.sin(clock * 1.1)), -17)
			flame(math.floor(clock * 11) % #frames + 1)
		end,
		rest = function()
			reveal = 1
			Pixel.fade(sky, 0)
			cloud.Position = UDim2.fromOffset(-65, -17)
			flame(4)
		end,
		afterBody = function()
			local position = anchor()
			burner.Position = UDim2.fromOffset(position.X, position.Y)
		end,
	}
end
