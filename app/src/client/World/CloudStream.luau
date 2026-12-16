--!strict
-- Jet Stream and higher (air-rush level 3+): a dense stream of pixel clouds sliding from above the top edge
-- down the screen while the camera climbs. The layer is one CanvasGroup whose vertical gradient dissolves
-- every cloud near the bottom edge, so nothing pops or clips. It sits above the sky and any sky takeover but
-- below the speed lines, the band banner, the mascot and the HUD. Every cloud is pooled once and the World's
-- single animation loop drives it; Reduce Motion and the end of an ascent hide the whole layer.
--
-- Clouds belong to the lower atmosphere only: the stream thins out over the last FADE metres below
-- CLEAR_ABOVE (10,000 m) and never plays above it (Stormreach and up are open space).

local Kit = require(script.Parent.Parent.Spectacles.Kit)
local Ui = require(script.Parent.Parent.Ui)

export type Update = (dt: number, level: number, intensity: number, altitude: number?) -> ()

local CloudStream = {}
CloudStream.CLEAR_ABOVE = 10000
local FADE = 600

local COUNT = 18
-- Screen heights per second at each air-rush level (index 3 Jet Stream, 4 Sky High, 5 True Noillirk).
local SPEED = { 0, 0, 0.62, 0.8, 0.95 }
-- Depth layers: far clouds are smaller, slower and dimmer; near clouds are larger and faster.
local DEPTHS = {
	{ scale = 0.55, speed = 0.7, dim = 0.34, z = 1 },
	{ scale = 0.8, speed = 0.88, dim = 0.16, z = 2 },
	{ scale = 1.05, speed = 1.08, dim = 0, z = 3 },
}
local SHAPES = {
	{
		"....ooo.....",
		"..oowwwo.oo.",
		".owwwwmwoowo",
		"ommmmmssmmso",
		".oooooooooo.",
	},
	{
		".....ooo........",
		"...oowwwo.ooo...",
		".oowwwwwwowwwo..",
		"owwwmmmmmwwwmmoo",
		"ommmsssssmmmmsso",
		".ooosssssssoooo.",
		"....ooooooo.....",
	},
	{
		"......oooo.........",
		"....oowwwwo..oo....",
		"..oowwwwwwwoowwo...",
		".owwwwwmmwwwwwmmoo.",
		"owwwwmmmmmmmwmmmwwo",
		"ommmmssmmmmmwwwmmso",
		".oosssssmmmsssssso.",
		"...ooooossssooooo..",
		"........oooo.......",
	},
}

type Cloud = { sprite: Frame, aspect: number, depth: typeof(DEPTHS[1]), x: number, y: number, width: number }

function CloudStream.create(parent: Instance, zIndex: number): Update
	local canvas: CanvasGroup = Ui.make("CanvasGroup", {
		Name = "CloudStream",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Interactable = false,
		Visible = false,
		ZIndex = zIndex,
		Parent = parent,
	})
	-- Clouds enter fully opaque and dissolve through the lowest third of the screen.
	Ui.make("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.58, 0),
			NumberSequenceKeypoint.new(0.86, 0.6),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = canvas,
	})

	local rng = Random.new(5120)
	local clouds: { Cloud } = {}
	for i = 1, COUNT do
		local depth = DEPTHS[(i - 1) % #DEPTHS + 1]
		local rows = SHAPES[(i * 7) % #SHAPES + 1]
		local palette = {}
		for key, tint in Kit.cloudPalette do
			palette[key] = tint:Lerp(Color3.fromHex("#52627C"), depth.dim)
		end
		-- Mirror every other cloud so neighbours never repeat a silhouette.
		if i % 2 == 0 then
			local mirrored = {}
			for y, row in rows do
				mirrored[y] = row:reverse()
			end
			rows = mirrored
		end
		local sprite = Kit.cloudSprite(canvas, "StreamCloud", rows, palette, depth.z)
		clouds[i] = {
			sprite = sprite,
			aspect = #rows[1] / #rows,
			depth = depth,
			x = rng:NextNumber(),
			y = rng:NextNumber(),
			width = 0,
		}
	end

	local active = false
	local function respawn(cloud: Cloud, w: number, h: number, top: number)
		local width = math.clamp(w * 0.3, 120, 250) * cloud.depth.scale * rng:NextNumber(0.85, 1.15)
		cloud.width = width
		cloud.x = rng:NextNumber(-0.12, 1.12) * w - width / 2
		cloud.y = top
		local height = width / cloud.aspect
		cloud.sprite.Size = UDim2.fromOffset(math.round(width), math.round(height))
		cloud.sprite.Position = UDim2.fromOffset(math.round(cloud.x), math.round(cloud.y))
		cloud.sprite.Visible = true
	end

	return function(dt: number, level: number, intensity: number, altitude: number?)
		local size = canvas.AbsoluteSize
		local w, h = size.X, size.Y
		local thin = if altitude then math.clamp((CloudStream.CLEAR_ABOVE - altitude) / FADE, 0, 1) else 1
		local streaming = level >= 3 and intensity > 0.01 and thin > 0 and w > 0 and h > 0
		if not streaming then
			if active then
				active = false
				canvas.Visible = false
				canvas.GroupTransparency = 1
			end
			return
		end
		if not active then
			-- A fresh ascent starts with the screen already full, spread from above the top edge to the bottom.
			active = true
			for i, cloud in clouds do
				respawn(cloud, w, h, (i / COUNT) * (h * 1.15) - h * 0.25 - 40)
			end
			canvas.Visible = true
		end
		canvas.GroupTransparency = 1 - math.clamp(intensity, 0, 1) * 0.92 * thin
		-- Keep sliding (slower) while the ascent eases out, so the layer never freezes mid-fade.
		local rate = h * (SPEED[math.clamp(level, 3, 5)] or 0.62) * (0.35 + 0.65 * intensity)
		for _, cloud in clouds do
			cloud.y += rate * cloud.depth.speed * dt
			local height = cloud.width / cloud.aspect
			if cloud.y > h then
				respawn(cloud, w, h, -height - rng:NextNumber(0, h * 0.2))
			else
				cloud.sprite.Position = UDim2.fromOffset(math.round(cloud.x), math.round(cloud.y))
			end
		end
	end
end

return CloudStream
