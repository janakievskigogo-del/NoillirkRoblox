--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector2 = roblox.Vector2
local UDim2 = roblox.UDim2

type Slice = { pivot: Vector2, at: Vector2, angle: number, fill: { { string? } } }
local capturedSlices: { [Frame]: { Slice } } = setmetatable({}, { __mode = "k" })

local function node(path: string): any
	return setmetatable({ path = path }, {
		__index = function(_, key: string)
			if key == "FindFirstChild" then
				return function(_, name: string)
					local child = path .. "/" .. name
					return if fs.isFile(child .. ".luau") then node(child) else nil
				end
			elseif key == "IsA" then
				return function(_, class: string)
					return class == "ModuleScript"
				end
			end
			return node(if key == "Parent" then assert(path:match("(.+)/[^/]+$")) else path .. "/" .. key)
		end,
	})
end

local modules: { [string]: any } = {
	["src/client/Sounds"] = setmetatable({}, {
		__index = function()
			return function() end
		end,
	}) :: any,
	["src/client/Screens/Toolbar"] = {
		control = function(parent: Instance)
			return roblox.Instance.new("Frame", parent)
		end,
		sound = function(parent: Instance)
			return roblox.Instance.new("Frame", parent), function() end
		end,
		pixel = function(parent: Instance)
			return roblox.Instance.new("Frame", parent)
		end,
	},
	["src/shared/Remotes"] = {},
}
local function load(module: any): any
	local path = module.path
	if not modules[path] then
		local env: { [string]: any } = table.clone(roblox)
		env.script, env.require = module, load
		env.TweenInfo = { new = function() end }
		env.game = {
			GetService = function(_, name: string)
				if name == "TweenService" then
					return {
						Create = function()
							return { Play = function() end }
						end,
					}
				end
				return {
					Shared = node("src/shared"),
					WaitForChild = function()
						return node("src/shared")
					end,
				}
			end,
		}
		local file = if fs.isDir(path) then path .. "/init.luau" else path .. ".luau"
		local source = fs.readFile(file)
		if path == "src/client/Mascots/NoillirkPrime" then
			env.capture = function(model: Frame, slices: { Slice })
				capturedSlices[model] = slices
			end
			local matches
			source, matches = source:gsub("(local slices = bodySlices%b())", "%1\n\tcapture(model, slices)")
			assert(matches == 1, "Capture the rig's posed source slices for independent raster checks")
		end
		modules[path] = luau.load(source, { debugName = path, environment = env })()
	end
	return modules[path]
end

local Mascot = load(node("src/client/Mascot"))
local Kit = load(node("src/client/Spectacles/Kit"))
local dt, duration = 1 / 60, 4
local maxStep = 1.6 * dt + 1e-6
local reference = roblox.Instance.new("Frame")
local rest = {
	Vector2.new(0, -42),
	Vector2.new(-15, -36),
	Vector2.new(-30, -24),
	Vector2.new(-33, -6),
	Vector2.new(-15, 6),
	Vector2.new(9, 6),
	Vector2.new(30, 15),
	Vector2.new(33, 30),
	Vector2.new(15, 42),
	Vector2.new(-9, 45),
}

local function createPrime(localJoints: boolean?)
	local host = roblox.Instance.new("Frame")
	local mascot = Mascot.create(host)
	mascot.colors("Sunrise", "NoillirkPrime")
	local body = host:FindFirstChild("StageBody", true) :: Frame
	local model = body:FindFirstChildWhichIsA("Frame") :: Frame
	local jointSpace = if localJoints then model else body
	local joints = {}
	for i, point in rest do
		local layer = model:FindFirstChild("Spine" .. i) :: Frame
		local topLeft = Vector2.new(layer.Position.X.Offset, layer.Position.Y.Offset) - Vector2.one
		joints[i] = Kit.bodyAnchor(jointSpace, layer, reference, point - topLeft)
	end
	table.insert(joints, Kit.bodyAnchor(jointSpace, "Fluke", reference))
	return mascot, model, joints, host
end

local function assertNoRing(host: Frame)
	for _, child in host:GetDescendants() do
		if child:IsA("Frame") then
			local name = string.lower(child.Name)
			assert(not name:find("astrolabe") and not name:find("ring"), "Prime has no ring frames")
		end
	end
end

local function flightAlpha(age: number, seconds: number): number
	return math.clamp(math.min(age / 0.18, (seconds - age) / 0.38), 0, 1)
end

local live, liveModel, liveJoints, liveHost = createPrime()
local idle, idleModel, idleJoints, idleHost = createPrime()
local shop, shopModel, shopJoints, shopHost = createPrime()
local previousLive, previousShop = 0, 0
local liveStart, shopStart = 0.28, 0.5

local function checkRise(extension: number, previous: number, age: number)
	assert(math.abs(extension - previous) <= maxStep, "Extension changes at no more than 1.6 per second")
	if age <= 0 then
		assert(extension == 0, "Prime waits at the perch in its idle coil")
	elseif age <= 0.1 then
		assert(extension <= 0.1, "Prime is within 10% of the coil just after launch")
	end
	if age > 0 and age <= 0.2 + 1e-6 then
		assert(extension <= 0.15, "Prime stays mostly coiled through 5% of the rise")
	end
	if age > 0 and age <= 0.9 * duration + 1e-6 then
		assert(extension >= previous, "Extension increases throughout the rise")
		if age >= 0.9 * duration - dt then
			assert(extension >= 0.95, "Prime approaches full length by 90% progress")
		end
	end
end

for frame = 1, 360 do
	local time = frame * dt
	local liveAge, shopAge = time - liveStart, time - shopStart
	-- The round continues publishing its timed envelope. Shop clears its sequence on touchdown.
	live.update(0, dt, time, 260, nil, liveAge, flightAlpha(liveAge, duration), duration)
	local inPreview = shopAge >= 0 and shopAge < duration
	shop.update(
		0,
		dt,
		time,
		260,
		nil,
		if inPreview then shopAge else nil,
		if inPreview then flightAlpha(shopAge, duration) else nil,
		duration
	)
	idle.update(0, dt, time, 260)

	local liveExtension = liveModel:GetAttribute("PrimeExtension") :: number
	local shopExtension = shopModel:GetAttribute("PrimeExtension") :: number
	assert(
		liveModel:GetAttribute("PrimeProgress")
			== (if liveAge < duration then math.max(0, liveAge / duration) else 0),
		"Timed live climbs publish the current progress"
	)
	assert(
		shopModel:GetAttribute("PrimeProgress") == (if inPreview then shopAge / duration else 0),
		"Shop publishes progress only during its preview sequence"
	)
	checkRise(liveExtension, previousLive, liveAge)
	checkRise(shopExtension, previousShop, shopAge)
	previousLive, previousShop = liveExtension, shopExtension

	if frame == 1 or frame == 150 then
		assertNoRing(liveHost)
		assertNoRing(shopHost)
		assert(
			live.activeEffects() <= Kit.mascotLimit and shop.activeEffects() <= Kit.mascotLimit,
			"Both views meet the GUI budget"
		)
	end
end

assert(idleModel:GetAttribute("PrimeProgress") == 0, "An idle Prime has zero progress")
for i, joint in idleJoints do
	assert((liveJoints[i]() - joint()).Magnitude <= 1, "Live touchdown eases each joint back to the coil")
	assert((shopJoints[i]() - joint()).Magnitude <= 1, "Shop touchdown eases each joint back to the coil")
end
assert(
	liveModel:GetAttribute("PrimeBank") == 0 and shopModel:GetAttribute("PrimeBank") == 0,
	"The bank settles on touchdown"
)

local late, lateModel, _, lateHost = createPrime()
local shortDuration = 1.8
local age = shortDuration * 0.8
late.update(0, dt, age, 260, nil, age, flightAlpha(age, shortDuration), shortDuration)
local firstExtension = lateModel:GetAttribute("PrimeExtension") :: number
assert(
	math.abs((lateModel:GetAttribute("PrimeProgress") :: number) - 0.8) < 1e-6,
	"Late joins publish the elapsed progress"
)
assert(firstExtension > 0 and firstExtension <= 0.03, "A late reveal does not jump to the full pose")
age += 0.25
late.update(0, 0.25, age, 260, nil, age, flightAlpha(age, shortDuration), shortDuration)
local droppedExtension = lateModel:GetAttribute("PrimeExtension") :: number
assert(math.abs(droppedExtension - firstExtension) <= 1.6 / 15 + 1e-6, "A dropped frame cannot jump the pose")

local short, shortModel, _, shortHost = createPrime()
local previousShort, shortAge = 0, 0
while shortAge < shortDuration * 0.9 do
	local nextAge = math.min(shortAge + dt, shortDuration * 0.9)
	local step = nextAge - shortAge
	short.update(0, step, nextAge, 260, nil, nextAge, flightAlpha(nextAge, shortDuration), shortDuration)
	local extension = shortModel:GetAttribute("PrimeExtension") :: number
	assert(
		extension >= previousShort and extension - previousShort <= 1.6 * step + 1e-6,
		"Short climbs obey the extension rate limit"
	)
	previousShort, shortAge = extension, nextAge
end
assert(previousShort >= 0.95, "The shortest round ascent also approaches full length by 90% progress")

for frame = 1, 180 do
	shop.update(0, dt, 6 + frame * dt, 260, nil, frame * dt, flightAlpha(frame * dt, duration), duration)
end
local beforeCancel = shopModel:GetAttribute("PrimeExtension") :: number
assert(beforeCancel > 0.7, "Cancellation starts while the rig is extended")
shop.cancelFlight()
assert(shopModel:GetAttribute("PrimeProgress") == 0, "Cancellation clears the ascent progress")
assert(shopModel:GetAttribute("PrimeExtension") == beforeCancel, "Cancellation keeps the current pose")
shop.update(0, dt, 9 + dt, 260)
assert(
	math.abs((shopModel:GetAttribute("PrimeExtension") :: number) - beforeCancel) <= maxStep,
	"Cancellation eases out of extension"
)

for _, progress in { 0.17, 0.33, 0.425, 0.63, 0.75 } do
	local spinning, spinModel, spinJoints, spinHost = createPrime(true)
	local steady, steadyModel, steadyJoints, steadyHost = createPrime(true)
	local spinAge = progress * duration
	local previous = {}
	for frame = 1, 270 do
		if frame == 121 then
			spinning.emote("Wow")
		end
		for _, mascot in { spinning, steady } do
			mascot.update(0, dt, frame * dt, 260, nil, spinAge, 1, duration)
		end
		for i, joint in spinJoints do
			local point = joint()
			if frame > 120 then
				local travel = (point - previous[i]).Magnitude
				assert(
					travel <= 10,
					`Wow keeps joint {i} continuous at {progress} progress (moved {travel} px)`
				)
			end
			previous[i] = point
		end
	end
	local extension = spinModel:GetAttribute("PrimeExtension") :: number
	assert(
		extension > 0 and extension < 1 and extension == steadyModel:GetAttribute("PrimeExtension"),
		"Wow preserves the extension envelope"
	)
	for i, joint in spinJoints do
		assert(
			(joint() - steadyJoints[i]()).Magnitude < 1e-3,
			"Wow compensation settles to the unrotated pose"
		)
	end
	spinning.destroy()
	steady.destroy()
	spinHost:Destroy()
	steadyHost:Destroy()
end

local still, stillModel, _, stillHost = createPrime()
local Screen = load(node("src/client/Screen"))
local client = fs.readFile("src/client/init.client.luau"):gsub("\r\n", "\n")
-- Run the actual reveal timing and mascot call with the rest of the client stubbed out.
local timingState = assert(client:match("local localAscentSeconds = 0(.-)\nlocal STILL_SECONDS"))
local revealTiming =
	assert(client:match('if phase == "Reveal" then(.-)\n\t\tend\n\t\tlocal startsAt = ascentAt'))
local mascotUpdate = assert(client:match("\n\t(mascot%.update%([%s%S]-\n\t%))\n\trenderTakeover"))
local reveal = luau.load(
	string.format(
		[[
	local ascentAt, localAscentSeconds = nil, 0%s
	return function(payload)
		local lift = payload.lift
		%s
		return function(age, time, alpha)
			local climb, dt, center = 0, 1 / 60, 260
			%s
		end
	end
	]],
		timingState,
		revealTiming,
		mascotUpdate
	),
	{
		debugName = "client reveal timing",
		environment = {
			World = {
				climbDuration = function()
					return duration
				end,
			},
			mascot = still,
			profile = { equippedMascot = "NoillirkPrime" },
		},
	}
)()
Screen.reduceMotion = true
local renderReveal = reveal({ lift = 500, ascentSeconds = 0, ascentAt = 1 })
renderReveal(0.25, 1.25, 0)
Screen.reduceMotion = false
for frame = 16, 120 do
	local revealAge = frame * dt
	renderReveal(revealAge, 1 + revealAge, flightAlpha(revealAge, duration))
	assert(
		stillModel:GetAttribute("PrimeProgress") == 0 and stillModel:GetAttribute("PrimeExtension") == 0,
		"A zero-duration server reveal stays coiled after Reduce Motion is turned off"
	)
end
still.destroy()
stillHost:Destroy()

local CELL = 3
local INK = roblox.Color3.fromHex("#0B101B")

local function sampleGradient(keys: any, t: number): any
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t < b.Time then
			assert(a.Value == b.Value, "Cell centres fall on a solid run inside each scanline")
			return a.Value
		end
	end
	return keys[#keys].Value
end

local function rasterCheck(model: Frame, progress: number)
	local art = model:FindFirstChild("BodyArt") :: Frame
	local pixels: { [number]: { [number]: boolean } } = {}
	local left, right, top, bottom = math.huge, -math.huge, math.huge, -math.huge
	local firstFill: Vector2? = nil
	for _, child in art:GetChildren() do
		if child:IsA("Frame") and child.Visible then
			local gradient = child:FindFirstChildOfClass("UIGradient") :: UIGradient
			local colors, opacity = gradient.Color.Keypoints, gradient.Transparency.Keypoints
			local start = child.Position.X.Offset / CELL
			local y, width = child.Position.Y.Offset / CELL, child.Size.X.Offset / CELL
			local row = pixels[y] or {}
			pixels[y] = row
			for i = 0, width - 1 do
				local t = (i + 0.5) / width
				if sampleGradient(opacity, t) == 0 then
					local x, fill = start + i, sampleGradient(colors, t) ~= INK
					assert(row[x] == nil, "Each output pixel is composited once")
					row[x] = fill
					if fill and not firstFill then
						firstFill = Vector2.new(x, y)
					end
					left, right, top, bottom =
						math.min(left, x), math.max(right, x), math.min(top, y), math.max(bottom, y)
				end
			end
		end
	end

	local function pixel(x: number, y: number): boolean?
		local row = pixels[y]
		return if row then row[x] else nil
	end
	local neighbors = { Vector2.xAxis, -Vector2.xAxis, Vector2.yAxis, -Vector2.yAxis }
	local function key(x: number, y: number): number
		return (y - top) * (right - left + 3) + x - left
	end
	local function flood(start: Vector2, solid: boolean): { [number]: boolean }
		local seen, queue = { [key(start.X, start.Y)] = true }, { start }
		local i = 1
		while i <= #queue do
			for _, direction in neighbors do
				local nextPoint = queue[i] + direction
				local x, y = nextPoint.X, nextPoint.Y
				local index = key(x, y)
				if
					x >= left - 1
					and x <= right + 1
					and y >= top - 1
					and y <= bottom + 1
					and not seen[index]
					and (pixel(x, y) ~= nil) == solid
				then
					seen[index] = true
					queue[#queue + 1] = nextPoint
				end
			end
			i += 1
		end
		return seen
	end
	local exterior = flood(Vector2.new(left - 1, top - 1), false)
	local body = flood(assert(firstFill, "The body has fill pixels"), true)
	local slices = assert(capturedSlices[model], "The rig captured its source slices")
	local function unionContains(x: number, y: number): boolean
		local at = Vector2.new((x + 0.5) * CELL, (y + 0.5) * CELL)
		for _, slice in slices do
			local c, s = math.cos(slice.angle), math.sin(slice.angle)
			local delta = at - slice.at
			local source = slice.pivot + Vector2.new(c * delta.X + s * delta.Y, -s * delta.X + c * delta.Y)
			local column, line =
				math.floor((source.X + 90) / CELL) + 1, math.floor((source.Y + 102) / CELL) + 1
			local row = slice.fill[line]
			if row and row[column] then
				return true
			end
		end
		return false
	end
	for y = top, bottom do
		for x = left, right do
			local index = key(x, y)
			local value = pixel(x, y)
			if value == nil then
				assert(exterior[index], `Background hole at ({x}, {y}) at {progress} progress`)
			else
				assert(body[index], `Stray silhouette pixel at ({x}, {y}) at {progress} progress`)
				if value == false then
					assert(
						not unionContains(x, y),
						`Ink covers a slice fill at ({x}, {y}) at {progress} progress`
					)
					assert(
						not (pixel(x - 1, y) and pixel(x + 1, y) and pixel(x, y - 1) and pixel(x, y + 1)),
						`Ink is enclosed by fills at ({x}, {y}) at {progress} progress`
					)
				end
			end
		end
	end
	for i = 2, #slices do
		local seam = (slices[i].at + slices[i - 1].at) / (2 * CELL)
		local x, y = math.floor(seam.X), math.floor(seam.Y)
		assert(pixel(x, y) == true, `Spine seam {i} at {progress} progress has no fill`)
	end
end

local function pixelBoundsY(art: Frame): (number, number)
	local top, bottom = math.huge, -math.huge
	for _, child in art:GetChildren() do
		if child:IsA("Frame") and child.Visible and child.BackgroundTransparency < 1 then
			for _, corner in { Vector2.zero, Vector2.xAxis, Vector2.yAxis, Vector2.one } do
				local size = Vector2.new(child.Size.X.Offset, child.Size.Y.Offset)
				local resolve = Kit.bodyAnchor(nil, child, reference, corner * size)
				local y = resolve().Y
				top, bottom = math.min(top, y), math.max(bottom, y)
			end
		end
	end
	return top, bottom
end

local Hud = load(node("src/client/Screens/Hud"))
local Round = load(node("src/client/Screens/Round"))
local function absolute(frame: any, position: Vector2, size: Vector2)
	frame.AbsolutePosition = position
	frame.AbsoluteSize = size
end

local function checkTimedClimb(width: number, height: number, topInset: number, climbSeconds: number)
	local gui = roblox.Instance.new("ScreenGui")
	local scene = Screen.frame(gui, { Name = "Scene" })
	local world = Screen.frame(scene, { Name = "World" })
	local controls = Screen.frame(gui, { Name = "Controls" })
	local mascotLayer = Screen.frame(gui, { Name = "MascotLayer" })
	local host = Screen.frame(mascotLayer, { Name = "LocalStage" })
	-- Lune has no layout engine. Supply the absolute geometry computed by the client layout.
	absolute(host, Vector2.zero, Vector2.new(width, height))
	local hud = Hud.create(controls, function() end, function() end)
	local progress = hud.root:FindFirstChild("Progress")
	local hudBottom = hud.layout(width, 12, topInset, 12)
	local band = Screen.frame(world, { Name = "Band", Size = UDim2.fromOffset(138, 25) })
	absolute(band, Vector2.new(width / 2 - 69, hudBottom + 7), Vector2.new(138, 25))
	absolute(
		progress,
		Vector2.new(0, progress.Position.Y.Offset),
		Vector2.new(progress.Size.X.Offset, progress.Size.Y.Offset)
	)
	local edge = hudBottom + 7 + 25
	local center, scale = Round.fit(height, 16, hudBottom + 7 + 31)
	local mascot = Mascot.create(host)
	mascot.colors("Sunrise", "NoillirkPrime")
	mascot.layout(scale)
	local model = host:FindFirstChild("BodyArt", true).Parent :: Frame
	local head = model:FindFirstChild("HeadArt", true) :: Frame
	local leftWing = model:FindFirstChild("LeftWing") :: Frame
	local rightWing = model:FindFirstChild("RightWing") :: Frame
	local headAnchor = Kit.bodyAnchor(nil, head, reference, Vector2.one)
	local perch = math.min(center - 35, edge + 84)
	mascot.perch(-width * 0.16, 0, perch)
	mascot.update(0, dt, 0, center)
	local origin = mascot.position()
	mascot.perch(0, 0.28, center)
	local frames = math.floor(climbSeconds / dt)
	local tightest = math.huge
	for frame = 0, frames - 1 do
		local climbAge = frame * dt
		mascot.update(
			0,
			dt,
			climbAge + dt,
			center,
			nil,
			climbAge,
			flightAlpha(climbAge, climbSeconds),
			climbSeconds
		)
		local u = math.min(1, 4 * climbAge / climbSeconds)
		local glide = u * u * (3 - 2 * u)
		local delta = mascot.position() - origin:Lerp(Vector2.new(0, center), glide)
		assert(
			math.abs(delta.X) <= 1 and math.abs(delta.Y) <= 1,
			"Prime glides to the exact centre-stage root"
		)
		local headTop, headBottom = pixelBoundsY(head)
		local leftTop, leftBottom = pixelBoundsY(leftWing)
		local rightTop, rightBottom = pixelBoundsY(rightWing)
		local artTop = math.min(headTop, leftTop, rightTop)
		tightest = math.min(tightest, artTop - edge)
		assert(
			artTop - edge >= 24,
			`Prime clears the HUD at {width} x {height}, frame {frame} ({artTop - edge} px)`
		)
		assert(
			math.max(headBottom, leftBottom, rightBottom) <= height,
			"Head and wings stay inside the viewport"
		)
		if frame % 7 == 0 or frame == frames - 1 then
			rasterCheck(model, climbAge / climbSeconds)
			local bodyArt = model:FindFirstChild("BodyArt") :: Frame
			assert(pixelBoundsY(bodyArt) >= headTop, "The body's silhouette trails below the head")
		end
	end
	assert(math.abs(headAnchor().X) <= 1, "The head settles on the screen's centre line after the S-wave")
	assert(tightest < 30, "The case exercises the HUD clamp")
	assert(Kit.guiCount(model) <= 220, "The body and tail stay within the previous rig budget")
	local dust = 0
	for _, descendant in host:GetDescendants() do
		if descendant.Name == "PrimeStardust" then
			dust += 1
		end
	end
	assert(dust == 9, "Prime keeps its nine stardust particles")
	print(string.format("Prime %dx%d HUD clearance: %.1f px", width, height, tightest))
	mascot.destroy()
	gui:Destroy()
end

checkTimedClimb(1280, 750, 54, 4)
checkTimedClimb(390, 750, 54, 1.8)
checkTimedClimb(700, 375, 44, 2.5)

local preview, previewModel, _, previewHost = createPrime()
local shifted, shiftedModel, _, shiftedHost = createPrime()
local previewHead =
	Kit.bodyAnchor(nil, previewModel:FindFirstChild("HeadArt", true) :: Frame, reference, Vector2.one)
local shiftedHead =
	Kit.bodyAnchor(nil, shiftedModel:FindFirstChild("HeadArt", true) :: Frame, reference, Vector2.one)
for _, mascot in { preview, shifted } do
	mascot.perch(20, 0)
	mascot.update(0, dt, 0, 230)
end
for frame = 0, 60 do
	local previewAge = frame * dt
	local stageOffset = math.min(42, frame * 3)
	local alpha = flightAlpha(previewAge, duration)
	preview.update(0, dt, previewAge + dt, 230, nil, previewAge, alpha, duration)
	shifted.update(0, dt, previewAge + dt, 230 + stageOffset, nil, previewAge, alpha, duration)
	assert(
		shifted.position().Y - preview.position().Y == stageOffset,
		"Shop keeps the stage's vertical offset"
	)
	assert(
		math.abs(shiftedHead().Y - previewHead().Y - stageOffset) < 0.01,
		"The rig follows vertical root motion"
	)
end
preview.destroy()
shifted.destroy()
previewHost:Destroy()
shiftedHost:Destroy()

for _, mascot in { live, idle, shop, late, short } do
	mascot.destroy()
end
for _, host in { liveHost, idleHost, shopHost, lateHost, shortHost, reference } do
	host:Destroy()
end
print(
	"Prime ring-free spectacle, progressive climbs, late frames, cancellation, idle recoil, HUD clearance and seamless body raster passed"
)
