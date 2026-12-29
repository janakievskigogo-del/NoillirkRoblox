--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector2 = roblox.Vector2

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
}
local function load(module: any): any
	local path = module.path
	if not modules[path] then
		local env: { [string]: any } = table.clone(roblox)
		env.script, env.require = module, load
		env.game = {
			GetService = function()
				return {
					Shared = node("src/shared"),
					WaitForChild = function()
						return node("src/shared")
					end,
				}
			end,
		}
		local file = if fs.isDir(path) then path .. "/init.luau" else path .. ".luau"
		modules[path] = luau.load(fs.readFile(file), { debugName = path, environment = env })()
	end
	return modules[path]
end

local build = load(node("src/client/Mascots/NoillirkPrime"))
local Pixel = load(node("src/client/Mascots/Pixel"))
local stage = roblox.Instance.new("Frame")
local body = roblox.Instance.new("Frame")
body.Parent = stage

local Kit = load(node("src/client/Spectacles/Kit"))
local stageSpace = roblox.Instance.new("Frame")
local model, animate = build(body)
local idleStage = roblox.Instance.new("Frame")
local idleBody = roblox.Instance.new("Frame")
idleBody.Parent = idleStage
local idleModel, animateIdle = build(idleBody)

-- Link endpoints in the unposed rig, relative to each layer's Roblox pivot.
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
	Vector2.new(-33, 42),
}
local function links(rig: Frame, parent: Frame): { { () -> Vector2 } }
	local sockets = {}
	for i = 1, #rest - 1 do
		local part = rig:FindFirstChild("Spine" .. i) :: Frame
		local topLeft = Vector2.new(part.Position.X.Offset, part.Position.Y.Offset) - Vector2.one
		sockets[i] = {
			Kit.bodyAnchor(parent, part, stageSpace, rest[i] - topLeft),
			Kit.bodyAnchor(parent, part, stageSpace, rest[i + 1] - topLeft),
		}
	end
	return sockets
end
local sockets = links(model, body)
local idleSockets = links(idleModel, idleBody)
local head = model:FindFirstChild("Head") :: Frame
local wing = model:FindFirstChild("LeftWing") :: Frame
local headCenter = Kit.bodyAnchor(body, head, stageSpace, Vector2.one)
local function assertRestLengths()
	for i, socket in sockets do
		local start, finish = socket[1](), socket[2]()
		assert(
			math.abs((finish - start).Magnitude - (rest[i + 1] - rest[i]).Magnitude) < 1,
			"Link keeps its length"
		)
		if sockets[i + 1] then
			assert((finish - sockets[i + 1][1]()).Magnitude < 0.01, "Adjacent links share a joint")
		end
	end
end

local dt = 1 / 120
local flight = { phase = 0, power = 1, lift = 0, prep = 0, brake = 0, bob = 0, launch = nil :: number? }
Pixel.setFlight(stage, flight)
local function advance(state: "idle" | "climb")
	animate(dt, state)
	animateIdle(dt, "idle")
	assertRestLengths()
end
local function span(): number
	return sockets[#sockets][2]().Y - sockets[1][1]().Y
end

assert(not model:FindFirstChild("LaunchFx", true), "Prime has no launch effect layer")
local count = #model:GetDescendants()
local previous = headCenter()
local duration = 4
for frame = 1, math.round(duration / dt) do
	local age = frame * dt
	flight.lift = math.min(1, age / 0.18)
	model:SetAttribute("PrimeProgress", age / duration)
	flight.prep = if age < 0.15 then 1 else 0
	flight.launch = if age >= 0.15 then age - 0.15 else nil
	advance("climb")
	assert(model.Rotation == 0, "Prep and ignition leave the rig upright")
	assert((headCenter() - previous).Magnitude < 5, "The head extends without a jump")
	if age <= 0.1 then
		assert(span() < 93, "The first tenth of the climb still resembles the compact coil")
	end
	previous = headCenter()
end
assert(span() > 100, "Near the top the fluke trails the leading head")
flight.launch = nil

-- Sample exactly one high-power period. Undo the model transform and torso bank to measure the wave.
local frames = 168
local neck, later = {}, {}
local neckMin, neckMax, tailMin, tailMax = math.huge, -math.huge, math.huge, -math.huge
local neckCrest, laterCrest = 0, 0
local maxLater = -math.huge
local function rotate(point: Vector2, angle: number): Vector2
	return Vector2.new(
		point.X * math.cos(angle) - point.Y * math.sin(angle),
		point.X * math.sin(angle) + point.Y * math.cos(angle)
	)
end
local function modelPoint(point: Vector2): Vector2
	local pivot = Vector2.one / 2
	local delta = point - Vector2.new(model.Position.X.Offset, model.Position.Y.Offset) - pivot
	return rotate(delta, math.rad(-model.Rotation)) + pivot
end
local function lateral(point: Vector2): number
	local torso = modelPoint((sockets[2][1]() + sockets[3][1]()) * 0.5)
	local bank = model:GetAttribute("PrimeBank") :: number
	return (torso + rotate(modelPoint(point) - torso, math.rad(model.Rotation - bank))).X
end
for frame = 1, frames + 1 do
	advance("climb")
	local headX = lateral(headCenter()) - 4
	local laterX = lateral(sockets[6][1]())
	local tailX = lateral(sockets[#sockets][2]())
	neck[frame], later[frame] = headX, laterX
	if frame > frames then
		assert(
			math.abs(headX - neck[1]) < 0.03 and math.abs(laterX - later[1]) < 0.03,
			"Swim repeats after 1.4 seconds"
		)
		break
	end
	neckMin = math.min(neckMin, headX)
	if headX > neckMax then
		neckMax, neckCrest = headX, frame
	end
	if laterX > maxLater then
		maxLater, laterCrest = laterX, frame
	end
	tailMin, tailMax = math.min(tailMin, tailX), math.max(tailMax, tailX)
	local sweep = wing.Rotation - head.Rotation
	if math.abs(headX) < 1 then
		assert(sweep > 33, "The wings reach the downbeat at the head's center crossing")
	elseif math.abs(headX) > 19.8 then
		assert(sweep < -3, "The wings sweep back as the head eases into the turn")
	end
end
local lead = (laterCrest - neckCrest) % frames
assert(neckMin < -13 and neckMax > 13, "The head weaves right and left of its center")
assert(math.abs(lead - frames / 2) < 2, "The sixth joint crests five phase steps after the head")
assert(tailMax - tailMin > 25, "The downward swim preserves a broad fluke stroke")

flight.power = 0
advance("climb")
local slowStart = lateral(headCenter())
for _ = 1, 216 do
	advance("climb")
end
assert(math.abs(lateral(headCenter()) - slowStart) < 0.03, "The low-power stroke repeats after 1.8 seconds")

flight.lift, flight.power, flight.launch = 0, 0, nil
model:SetAttribute("PrimeProgress", 0)
advance("idle")
assert(span() > 90, "Landing starts from the extended pose")
for _ = 1, 240 do
	advance("idle")
end
for i, socket in sockets do
	assert(
		(socket[1]() - idleSockets[i][1]()).Magnitude < 0.01,
		"Zero lift returns each joint to the idle coil"
	)
end
assert((sockets[#sockets][2]() - idleSockets[#sockets][2]()).Magnitude < 0.01, "Zero lift returns the fluke")

animate(0, "climb")
local frozen = headCenter()
assert(span() > 85 and frozen.Y < rest[1].Y - 20, "Reduce Motion extends the fluke below the head")
animate(0, "climb")
assert(headCenter() == frozen, "Reduce Motion holds the extended pose")
animate(0, "idle")
for i, socket in sockets do
	assert((socket[1]() - rest[i]).Magnitude < 0.01, "Static IDLE holds the original coil")
end
assert(#model:GetDescendants() == count, "Sky swim reuses the complete rig")
model:Destroy()
assert(#body:GetDescendants() == 0, "Prime teardown releases every wing and spine segment")
stage:Destroy()
idleStage:Destroy()
print(
	"Prime extension, weave, crest travel, linked joints, wingbeats, landing, Reduce Motion and teardown passed"
)

-- Run the live mascot controller with the Shop's four-second flight envelope.
local Mascot = load(node("src/client/Mascot"))
local Screen = load(node("src/client/Screen"))
local host = roblox.Instance.new("Frame")
local mascot = Mascot.create(host)
mascot.colors("Sunrise", "NoillirkPrime")
local root = host:FindFirstChild("Mascot") :: Frame
local showcaseStage = root:FindFirstChildWhichIsA("Frame") :: Frame
local stageBody = showcaseStage:FindFirstChild("StageBody") :: Frame
local rig = stageBody:FindFirstChildWhichIsA("Frame") :: Frame
assert(not rig:FindFirstChild("LaunchFx", true), "The Shop build has no launch layer")
local back = (showcaseStage:FindFirstChild("SpectacleBack") :: CanvasGroup):FindFirstChildWhichIsA(
		"Frame"
	) :: Frame
local fluke = Kit.bodyAnchor(stageBody, "Fluke", back)
local wake: { Frame } = {}
local corners: { () -> Vector2 } = {}
for _, part in back:GetChildren() do
	if part.Name == "PrimeStardust" then
		table.insert(wake, part :: Frame)
	end
end
for _, part in rig:GetDescendants() do
	if part:IsA("Frame") and part.Size.X.Offset > 2 and part.Size.Y.Offset > 0 then
		for _, x in { 0, part.Size.X.Offset } do
			for _, y in { 0, part.Size.Y.Offset } do
				table.insert(corners, Kit.bodyAnchor(stageBody, part, stageSpace, Vector2.new(x, y)))
			end
		end
	end
end
assert(#wake >= 8 and #wake <= Kit.particleLimit, "The prismatic wake has room in the shared pool")
local guiCount = Kit.guiCount(root)
local zoom = (showcaseStage:FindFirstChildOfClass("UIScale") :: UIScale).Scale
local bounds = mascot.showcaseBounds(false)
local idleBounds = roblox.Rect.new(Vector2.new(-128, -148) * zoom, Vector2.new(111, 85) * zoom)
assert(
	bounds == idleBounds and bounds == mascot.showcaseBounds(true),
	"Both poses keep the original IDLE scale"
)

local function assertArtBounds(point: Vector2)
	assert(
		point.X >= bounds.Min.X
			and point.X <= bounds.Max.X
			and point.Y >= bounds.Min.Y
			and point.Y <= bounds.Max.Y,
		"Prime's idle art stays inside the original Shop bounds"
	)
end

local function assertNoRing(view: string)
	for _, part in root:GetDescendants() do
		if part:IsA("Frame") then
			local name = string.lower(part.Name)
			assert(not name:find("astrolabe") and not name:find("ring"), view .. " has no Prime ring")
		end
	end
end

mascot.layout(1, true)
mascot.update(0, 1 / 60, 0, 260)
assertNoRing("Home")

for _, size in { Vector2.new(1251, 594), Vector2.new(139, 514) } do
	local scale, pivot = Mascot.fitShowcase(bounds, size)
	-- Shop's normal stage sits below the header and beside the details panel. Focus expands it to the viewport.
	local top, shelf = 122, 176
	local viewport = size + Vector2.new((if size.X < 200 then 200 else 320) + 36, top + shelf)
	mascot.cancelFlight()
	mascot.layout(scale)
	local focus = 0
	local minSpawn, maxSpawn = math.huge, -math.huge
	local ageByParticle: { [Frame]: number } = {}
	for i = 1, 300 do
		local time = i / 60
		local age = time - 0.5
		local climbing = age >= 0 and age < 4
		local alpha = if climbing then math.clamp(math.min(age / 0.18, (4 - age) / 0.38), 0, 1) else nil
		local target = if age < 4 then 1 else 0
		focus = if math.abs(target - focus) < 0.01
			then target
			else focus + (target - focus) * (1 - math.exp(-12 / 60))
		local blend = focus * focus * (3 - 2 * focus)
		local stageSize = size:Lerp(viewport, blend)
		local stageY = math.round(top * (1 - blend))
		mascot.perch(pivot.X * (1 - blend), 0)
		mascot.update(
			0,
			1 / 60,
			time,
			pivot.Y + top - stageY,
			nil,
			if climbing then age else nil,
			alpha,
			duration
		)
		assert(mascot.activeEffects() <= Kit.mascotLimit, "Body and spectacle fit the GUI budget")
		if i == 1 or i == 150 or i == 300 then
			assertNoRing(if climbing then "Shop CLIMB" else "Shop IDLE")
		end
		local extension = rig:GetAttribute("PrimeExtension") :: number
		for _, particle in wake do
			local particleAge = if particle.Visible and extension > 0.01
				then 1 - (1 - particle.BackgroundTransparency) / extension
				else 1
			if particleAge < 0.04 and particleAge < (ageByParticle[particle] or 1) then
				local point = Vector2.new(particle.Position.X.Offset, particle.Position.Y.Offset)
				assert((point - fluke()).Magnitude < 2.5, "Fresh stardust starts at the posed fluke")
				minSpawn, maxSpawn = math.min(minSpawn, point.X), math.max(maxSpawn, point.X)
			end
			ageByParticle[particle] = particleAge
		end
		if i % 4 == 0 then
			local position = Vector2.new(stageSize.X / 2 + root.Position.X.Offset, root.Position.Y.Offset)
			local stageOffset = Vector2.new(showcaseStage.Position.X.Offset, showcaseStage.Position.Y.Offset)
			for _, corner in corners do
				local art = corner() * zoom + stageOffset
				if age < 0 or age >= 4.45 then
					assertArtBounds(art)
				end
				local point = position + art * scale
				if point.X < 0 or point.X > stageSize.X or point.Y < 0 or point.Y > stageSize.Y - 48 then
					error(
						string.format(
							"Prime exceeds the Shop stage at age %.2f (%s within %s)",
							age,
							tostring(point),
							tostring(stageSize)
						)
					)
				end
			end
		end
	end
	assert(maxSpawn - minSpawn > 24, "The wake sheds along the fluke's lateral path")
end
assert(Kit.guiCount(root) == guiCount, "The spectacle reuses its geometry and stardust")
mascot.cancelFlight()
for i = 1, 60 do
	local age = i / 60
	mascot.update(0, 1 / 60, age, 260, nil, age, math.min(1, age / 0.18), duration)
end
assert(wake[1].Visible, "Stardust is active before switching to Reduce Motion")
Screen.reduceMotion = true
mascot.update(0, 1 / 60, 5, 260, nil, 1, 1)
for _, particle in wake do
	assert(not particle.Visible, "Reduce Motion clears the stardust pool")
end
mascot.update(0, 1 / 60, 5.1, 260, nil, nil, 0)
local idleFluke = fluke()
assert(showcaseStage.Position == roblox.UDim2.fromOffset(0, 0), "Reduce Motion centers the idle pose")
mascot.update(0, 1 / 60, 5.2, 260, nil, 0.02, 0.02)
local staticFluke = fluke()
local shift = showcaseStage.Position
assert(
	shift.X.Offset == math.round(7 * zoom) and shift.Y.Offset == math.round(-24 * zoom),
	"The first static climb frame steps to the full offset"
)
for _, alpha in { 0.2, 0.55, 1, 0.48, 0.08, 0.004 } do
	mascot.update(0, 1 / 60, 5.3, 260, nil, 0.5, alpha)
	assert(showcaseStage.Position == shift and fluke() == staticFluke, "The static climb stays put")
end
assert(staticFluke.Y > idleFluke.Y + 60, "Static CLIMB lets the fluke trail below the idle coil")
mascot.update(0, 1 / 60, 5.4, 260, nil, nil, 0.003)
assert(
	showcaseStage.Position == roblox.UDim2.fromOffset(0, 0) and fluke() == idleFluke,
	"The offset resets with the static landing pose"
)
mascot.destroy()
host:Destroy()
stageSpace:Destroy()
print(
	"Prime ring-free Home and Shop, pooled stardust, desktop and 375 px Shop bounds, and static shift passed"
)
