--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local buildMascot = require(script.Parent.Mascots)
local buildBalloons = require(script.Parent.Balloons)
local Art = require(script.Parent.World.Art)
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
	local particles = {}
	for i = 1, 24 do
		local pixel = Art.box(root, 0, 0, 3 + i % 3, 3 + i % 3, DEFAULT_BALLOONS[i % 4 + 1])
		pixel.Visible, pixel.ZIndex = false, 5
		particles[i] = pixel
	end

	local count = 3
	local profileSkin, profileMascot = "", Config.Mascots[1].id
	local cheerUntil = -1
	local popAt = -1
	local launchAt = -1
	local elapsed = 0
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
			model, animate = buildMascot(body, mascot)
			profileMascot = mascot
		end
	end
	colors("Sunrise", Config.Mascots[1].id)
	return {
		colors = colors,
		layout = function(scale: number)
			displayScale.Scale = scale
		end,
		setCount = function(value: number, popped: boolean, lift: number)
			if popped then
				poppedBalloon = math.clamp(count, 1, 4)
				refill = value > count
				local last = bundle.position(poppedBalloon)
				burstX, burstY = last.X.Offset, last.Y.Offset
				popAt = elapsed
				Sounds.play("pop")
			elseif lift > 0 then
				burstX, burstY = 0, 10
				launchAt = elapsed
				if lift >= 300 then
					cheerUntil = elapsed + 1.5
				end
				Sounds.play("whoosh")
			end
			count = math.clamp(value, 0, 4)
		end,
		update = function(climb: number, dt: number, time: number, center: number)
			elapsed = time
			if Screen.reduceMotion then
				popAt, launchAt, cheerUntil = -1, -1, -1
				lastClimb = 0
				root.Position = UDim2.new(0.5, 0, 0, center)
				body.Position, body.Rotation = UDim2.fromOffset(0, 0), 0
				animate(0, "idle")
				bundle.update(0, count, 0, false, 0)
				for _, pixel in particles do
					pixel.Visible = false
				end
				return
			end
			local pop = time - popAt
			local wobble = if pop < 0.43 then math.sin(pop * 42) * (1 - pop / 0.43) * 9 else 0
			lastClimb += (math.clamp(climb / 330, 0, 1) - lastClimb) * (1 - math.exp(-dt * 8.5))
			root.Position =
				UDim2.new(0.5, math.sin(time * 1.22) * 6 + wobble, 0, center + math.sin(time * 2.1) * 7)
			body.Rotation = math.sin(time * 1.45) * 4 + wobble
			animate(
				dt,
				if pop < 0.43
					then "pop"
					elseif time < cheerUntil then "cheer"
					elseif lastClimb > 0.07 then "climb"
					else "idle"
			)
			body.Position = UDim2.fromOffset(0, lastClimb * 5)
			bundle.update(
				time,
				count,
				lastClimb,
				pop < 0.24 and refill,
				if pop < 0.24 then poppedBalloon else 0
			)
			local age = time - math.max(launchAt, popAt)
			for i, pixel in particles do
				pixel.Visible = age < 0.59
				if pixel.Visible then
					local angle = i * math.pi * 2 / #particles
					local distance = (48 + i % 5 * 18) * age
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
