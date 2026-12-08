--!strict

local Art = require(script.Parent.Art)

type Particle = { pixel: Frame, x: number, y: number, velocity: number, drift: number }
local Weather = {}

local function ramp(altitude: number, start: number, finish: number, fadeIn: number, fadeOut: number): number
	local enter = math.clamp((altitude - start) / fadeIn, 0, 1)
	local exit = math.clamp((finish - altitude) / fadeOut, 0, 1)
	local x = enter * exit
	return x * x * (3 - 2 * x)
end

-- Gentle pixel snow drifting past the snow-capped ridges (1,500 m - 8,000 m). The starry
-- stratosphere above stays clear: no rain or lightning over the aurora.
function Weather.create(parent: Frame)
	local random = Random.new(820)
	local snow: { Particle } = {}
	for i = 1, 48 do
		local size = 2 + i % 3
		local pixel = Art.box(parent, 0, 0, size, size, Color3.fromHex(if i % 4 == 0 then "#DCE6FA" else "#FCF7ED"))
		pixel.Name = "Snow"
		pixel.Visible = false
		snow[i] = {
			pixel = pixel,
			x = random:NextNumber(),
			y = random:NextNumber(),
			velocity = random:NextNumber(0.65, 1.5),
			drift = random:NextNumber(0.75, 1.3),
		}
	end
	local active = false

	return function(altitude: number, dt: number, time: number)
		local alpha = ramp(altitude, 1500, 8500, 1200, 900) * 0.85
		local visible = alpha > 0.002
		if not visible and not active then
			return 0
		end
		local changed = active ~= visible
		active = visible
		local gust = math.max(0, math.sin(time * 0.93)) ^ 4
		local vx = 0.013 + gust * 0.3 * math.cos(time * 0.41)
		for i, particle in snow do
			if changed then
				particle.pixel.Visible = visible
			end
			if visible then
				particle.x = (particle.x + dt * (vx * particle.drift + math.sin(time + i) * 0.025)) % 1
				particle.y = (particle.y + dt * 0.12 * particle.velocity) % 1
				particle.pixel.Position = UDim2.fromScale(particle.x, particle.y)
				particle.pixel.BackgroundTransparency = 1 - alpha * (0.4 + i % 4 * 0.11)
			end
		end
		return 0
	end
end

return Weather
