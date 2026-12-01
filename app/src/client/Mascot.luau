--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local buildMascot = require(script.Parent.Mascots)
local MascotSpectacle = require(script.Parent.MascotSpectacle)
local buildBalloons = require(script.Parent.Balloons)
local Art = require(script.Parent.World.Art)
local Emotes = require(script.Parent.Emotes)
local Screen = require(script.Parent.Screen)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

local DEFAULT_BALLOONS = {
	Color3.fromHex("#83BDEA"),
	Color3.fromHex("#F2C75E"),
	Color3.fromHex("#EE9FB7"),
	Color3.fromHex("#A6D6A7"),
}

local Mascot = {}

function Mascot.create(parent: Instance)
	local root = Screen.frame(parent, { Name = "Mascot" })
	local displayScale: UIScale = Ui.make("UIScale", { Parent = root })
	local body = Screen.frame(root, { Size = UDim2.fromOffset(1, 1), ZIndex = 3 })
	local bundle = buildBalloons(root)
	local model, animate = buildMascot(body, Config.Mascots[1].id)
	local spectacle = MascotSpectacle.create(root, Config.Mascots[1].id)
	-- Pooled burst pixels: created once, recoloured per mascot, never per frame.
	local particles = {}
	for i = 1, 32 do
		local pixel = Art.box(root, 0, 0, 3 + i % 3, 3 + i % 3, DEFAULT_BALLOONS[i % 4 + 1])
		pixel.Visible, pixel.ZIndex = false, 5
		particles[i] = pixel
	end
	-- Spectacle grows with rarity: more and bigger trail pixels.
	local burstCount, burstSize = #particles, 1
	local trail: { Color3 } = DEFAULT_BALLOONS
	local function paint(colors: { Color3 })
		for i, pixel in particles do
			pixel.BackgroundColor3 = colors[i % #colors + 1]
		end
	end
	local function style(id: string)
		local def = Catalog.mascot(id)
		local rank = Catalog.rank(def.rarity)
		trail = def.trail or DEFAULT_BALLOONS
		burstCount = math.min(#particles, 8 + rank * 3)
		burstSize = 0.8 + rank * 0.1
	end

	local count = 3
	local profileSkin, profileMascot = "", Config.Mascots[1].id
	local cheerUntil = -1
	-- Current emote: the equipped mascot performs it; the bubble hangs to the left of the mascot,
	-- level with its head, clear of the balloons above and the prompt card to the right.
	local emote: any = nil
	local emoteAt = -1
	local bubble: Frame? = nil
	local emoteScale: UIScale = Ui.make("UIScale", { Parent = body })
	local popAt = -1
	local launchAt = -1
	local elapsed = 0
	-- Timed horizontal glide between the left perch and center stage (beat 1 of every ascent).
	local perchX, perchFrom, perchTarget, perchStart, perchSeconds = 0, 0, 0, 0, 0.28
	local tilt = 0
	local crowned = false
	local burstX, burstY = 0, -66
	local poppedBalloon = 0
	local refill = false
	local lastClimb = 0
	local function colors(skin: string, mascot: string)
		if skin ~= profileSkin then
			profileSkin = skin
			bundle.skin(skin)
		end
		if mascot ~= profileMascot then
			model:Destroy()
			spectacle.destroy()
			model, animate = buildMascot(body, mascot)
			spectacle = MascotSpectacle.create(root, mascot)
			profileMascot = mascot
			style(mascot)
		end
	end
	colors("Sunrise", Config.Mascots[1].id)
	style(profileMascot)
	return {
		colors = colors,
		emote = function(id: string)
			local def = Emotes.get(id)
			if not def then
				return
			end
			if bubble then
				bubble:Destroy()
			end
			emote, emoteAt = def, elapsed
			local shown = Emotes.bubble(root, def.text)
			shown.Position = UDim2.fromOffset(-30, -18)
			-- Undo the mascot's display scale so the text stays readable on short screens.
			Ui.make("UIScale", { Scale = 1 / math.max(displayScale.Scale, 0.25), Parent = shown })
			bubble = shown
		end,
		layout = function(scale: number)
			displayScale.Scale = scale
			local counter = bubble and bubble:FindFirstChildOfClass("UIScale")
			if counter then
				counter.Scale = 1 / math.max(scale, 0.25)
			end
		end,
		-- Horizontal resting offset (pixels from screen center): the left perch while the prompt card is
		-- open, 0 (center stage) for the ascent and reveal. The mascot glides there smoothly.
		perch = function(x: number, seconds: number?)
			if x ~= perchTarget then
				perchFrom, perchTarget, perchStart = perchX, x, elapsed
				perchSeconds = seconds or 0.28
			end
		end,
		-- Current horizontal offset from screen center, so the answer pill can sit right under the mascot.
		offset = function(): number
			return perchX
		end,
		-- True Noillirk: the balloons morph into the prismatic crown emblem shown by the reveal.
		crown = function(on: boolean)
			crowned = on
		end,
		-- `level`: the answer's air-rush tier (4 = Sky High cheers on arrival).
		setCount = function(value: number, popped: boolean, level: number)
			if popped then
				poppedBalloon = math.clamp(count, 1, 4)
				refill = value > count
				local last = bundle.position(poppedBalloon)
				burstX, burstY = last.X.Offset, last.Y.Offset
				popAt = elapsed
				paint(DEFAULT_BALLOONS)
				Sounds.play("pop")
			elseif level > 0 then
				burstX, burstY = 0, 10
				launchAt = elapsed
				paint(trail)
				if level >= 4 then
					cheerUntil = elapsed + 1.5
				end
				Sounds.play("whoosh")
			end
			count = math.clamp(value, 0, 4)
		end,
		update = function(climb: number, dt: number, time: number, center: number)
			elapsed = time
			local emoteTime = time - emoteAt
			local emoting = emote ~= nil and emoteTime < emote.duration
			if bubble and (not emote or emoteTime > emote.duration + 0.4) then
				bubble:Destroy()
				bubble, emote = nil, nil
			end
			emoteScale.Scale = 1
			if Screen.reduceMotion then
				popAt, launchAt, cheerUntil = -1, -1, -1
				lastClimb = 0
				perchX = perchTarget
				root.Position = UDim2.new(0.5, perchX, 0, center)
				body.Position, body.Rotation = UDim2.fromOffset(0, 0), 0
				animate(0, "idle")
				spectacle.update(0, time, 0)
				bundle.update(0, count, 0, false, 0)
				for _, pixel in particles do
					pixel.Visible = false
				end
				return
			end
			local pop = time - popAt
			local wobble = if pop < 0.43 then math.sin(pop * 42) * (1 - pop / 0.43) * 9 else 0
			local climbTarget = if climb > 3 then math.clamp(0.45 + climb / 150, 0.45, 1) else 0
			lastClimb += (climbTarget - lastClimb) * (1 - math.exp(-dt * 7.5))
			spectacle.update(dt, time, lastClimb)
			local glideU = math.clamp((time - perchStart) / math.max(perchSeconds, 0.001), 0, 1)
			perchX = perchFrom + (perchTarget - perchFrom) * glideU * glideU * (3 - 2 * glideU)
			-- Lift tilt: the whole rig leans into the climb, harder on faster tiers.
			tilt += (lastClimb * 9 - tilt) * (1 - math.exp(-dt * 6))
			root.Position = UDim2.new(
				0.5,
				perchX + math.sin(time * 1.22) * 6 + wobble,
				0,
				center + math.sin(time * 2.1) * 7
			)
			body.Rotation = math.sin(time * 1.45) * 4 + wobble - tilt
			animate(
				dt,
				if pop < 0.43
					then "pop"
					elseif time < cheerUntil or emoting then "cheer"
					elseif lastClimb > 0.07 then "climb"
					else "idle"
			)
			body.Position = UDim2.fromOffset(0, lastClimb * 5)
			if emoting then
				local dx, dy, rotation, scale = Emotes.pose(emote.motion, emoteTime, emote.duration)
				body.Position += UDim2.fromOffset(dx, dy)
				body.Rotation += rotation
				emoteScale.Scale = scale
			end
			-- Hide the default balloons during climb for CLOUD NINE+ mascots so their spectacle owns the sky.
			local visibleBalloons = if crowned or (spectacle.ownsSky and lastClimb > 0.05) then 0 else count
			bundle.update(
				time,
				visibleBalloons,
				lastClimb,
				pop < 0.24 and refill,
				if pop < 0.24 then poppedBalloon else 0
			)
			local launching = launchAt > popAt
			local age = time - math.max(launchAt, popAt)
			local shown = if launching then burstCount else #particles
			local spread = if launching then burstSize else 1
			for i, pixel in particles do
				pixel.Visible = age < 0.59 and i <= shown
				if pixel.Visible then
					-- Launch sprays down like exhaust (no expanding circle); a pop bursts all around.
					local angle = if launching
						then math.pi / 2 + (i / shown - 0.5) * 1.6
						else i * math.pi * 2 / shown
					local distance = (48 + i % 5 * 18) * age * spread
					pixel.Position = UDim2.fromOffset(
						burstX + math.cos(angle) * distance,
						burstY + math.sin(angle) * distance + age * age * 52
					)
					pixel.BackgroundTransparency = math.clamp(age / 0.59, 0, 1)
					pixel.Rotation = i * 20 + age * 120
				end
			end
		end,
	}
end

return Mascot
