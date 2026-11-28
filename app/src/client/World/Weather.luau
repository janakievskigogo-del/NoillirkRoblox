--!strict

local Art = require(script.Parent.Art)

type Particle = { pixel: Frame, x: number, y: number, velocity: number, drift: number }
local Weather = {}

local function ramp(altitude: number, start: number, finish: number): number
	local enter = math.clamp((altitude - start) / 260, 0, 1)
	local exit = math.clamp((finish - altitude) / 320, 0, 1)
	local x = enter * exit
	return x * x * (3 - 2 * x)
end

function Weather.create(parent: Frame)
	local lightning = Art.box(parent, 0, 0, 0, 0, Color3.fromHex("#E0E1FF"))
	lightning.Size = UDim2.fromScale(1, 1)
	lightning.BackgroundTransparency = 1
	local random = Random.new(820)
	local snow: { Particle } = {}
	local rain: { Particle } = {}
	local lines: { Particle } = {}
	local wind: { Particle } = {}
	for _, group in { snow, rain, lines, wind } do
		local frozen = group == snow
		local speed = group == lines
		local diagonal = group == wind
		for i = 1, (if frozen then 66 elseif speed then 24 elseif diagonal then 10 else 78) do
			local pixel = Art.box(
				parent,
				0,
				0,
				if speed then 2 elseif diagonal then 4 + (i % 3) * 2 elseif frozen then 2 + i % 3 else 2,
				if speed
					then 22 + i % 3 * 14
					elseif diagonal then 140 + (i % 4) * 45
					elseif frozen then 2 + i % 3
					else 12 + i % 4 * 3,
				Color3.fromHex(
					if frozen
						then "#FCF7ED"
						elseif diagonal then "#FFFDF0"
						elseif speed then "#FFF3CA"
						else "#B3CBE2"
				)
			)
			pixel.Rotation = if group == rain then 24 elseif diagonal then 28 else 0
			pixel.Visible = false
			group[i] = {
				pixel = pixel,
				x = random:NextNumber(),
				y = random:NextNumber(),
				velocity = random:NextNumber(0.65, 1.5),
				drift = random:NextNumber(0.75, 1.3),
			}
		end
	end
	local active: { [{ Particle }]: boolean } = {}
	local function move(group: { Particle }, alpha: number, dt: number, vx: number, vy: number, time: number)
		local visible = alpha > 0.002
		if not visible and not active[group] then
			return
		end
		local changed = active[group] ~= visible
		active[group] = visible
		for i, particle in group do
			if changed then
				particle.pixel.Visible = visible
			end
			if visible then
				particle.x = (
					particle.x
					+ dt
						* (vx * particle.drift + (if group == snow then math.sin(time + i) * 0.025 else 0))
				) % 1
				particle.y = (particle.y + dt * vy * particle.velocity) % 1
				particle.pixel.Position = UDim2.fromScale(particle.x, particle.y)
				particle.pixel.BackgroundTransparency = 1 - alpha * (0.4 + i % 4 * 0.11)
			end
		end
	end

	return function(altitude: number, lineStrength: number, dt: number, time: number)
		local snowfall = ramp(altitude, 5000, 8000)
		local storm = ramp(altitude, 8000, 19000)
		local gust = math.max(0, math.sin(time * 0.93)) ^ 4
		move(snow, snowfall, dt, 0.013 + gust * 0.46 * math.cos(time * 0.41), 0.14 + gust * 0.04, time)
		move(rain, storm, dt, -0.27, 1.4, time)
		-- Speed lines and diagonal wind streaks stream downward as the mascot ascends.
		move(lines, lineStrength * 0.9, dt, 0, 1.75, time)
		move(wind, lineStrength * 0.42, dt, -0.45, 0.85, time)
		local flash = time % 12.7
		local pulse = math.max(0, 1 - flash * 14, 0.57 - math.abs(flash - 0.19) * 9)
		local intensity = storm * pulse
		lightning.Visible = intensity > 0
		lightning.BackgroundTransparency = 1 - intensity * 0.22
		return intensity
	end
end

return Weather
