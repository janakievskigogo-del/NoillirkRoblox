--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local listeners: { [Instance]: { [string]: () -> () } } = {}
local heartbeat: ((number) -> ())? = nil
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(instance, property)
	return {
		Connect = function(_, callback)
			listeners[instance] = listeners[instance] or {}
			listeners[instance][property] = callback
		end,
	}
end)
roblox.implementProperty("Instance", "Destroying", function()
	return { Once = function() end }
end)

-- Load the client controllers with Roblox instances and virtual module paths.
local nodes: { [string]: any } = {}
local modules: { [string]: any } = {}
local function node(path: string): any
	if not nodes[path] then
		nodes[path] = setmetatable({ path = path }, {
			__index = function(_, key: string): any
				if key == "Parent" then
					return node(assert(path:match("(.+)/[^/]+$")))
				elseif key == "FindFirstChild" then
					return function(_, name: string)
						local child = path .. "/" .. name
						return if fs.isFile(child .. ".luau") then node(child) else nil
					end
				elseif key == "IsA" then
					return function(_, class: string)
						return class == "ModuleScript"
					end
				end
				return node(path .. "/" .. key)
			end,
		})
	end
	return nodes[path]
end

local function load(module: any): any
	local path: string = module.path
	if not modules[path] then
		local file = if fs.isDir(path) then path .. "/init.luau" else path .. ".luau"
		local env: { [string]: any } = table.clone(roblox)
		env.script = module
		env.require = load
		env.game = {
			GetService = function(_, service)
				if service == "RunService" then
					return {
						Heartbeat = {
							Connect = function(_, callback)
								heartbeat = callback
								return { Disconnect = function() end }
							end,
						},
					}
				elseif service == "TextService" then
					return {
						GetTextSize = function(_, value, size)
							return roblox.Vector2.new(utf8.len(value) * size * 0.65, size)
						end,
					}
				end
				local shared = node("src/shared")
				return {
					Shared = shared,
					WaitForChild = function()
						return shared
					end,
				}
			end,
		}
		env.Random = {
			new = function(seed: number)
				local state = seed
				return {
					NextNumber = function(_, low: number?, high: number?)
						state = state * 48271 % 2147483647
						local a, b = low or 0, high or 1
						return a + (b - a) * state / 2147483647
					end,
				}
			end,
		}
		modules[path] = luau.load(fs.readFile(file), { debugName = path, environment = env })()
	end
	return modules[path]
end

modules["src/client/Sounds"] = { play = function() end }
local Ui = load(node("src/client/Ui"))
local make = Ui.make
Ui.make = function(class, props)
	local instance = make(class, props)
	if instance:IsA("GuiObject") then
		instance.AbsoluteSize = roblox.Vector2.zero
	end
	return instance
end
local Mascot = load(node("src/client/Mascot"))
local Banner = load(node("src/client/Banner"))
local Preview = load(node("src/client/Preview"))
local Catalog = load(node("src/shared/Catalog"))
local Kit = load(node("src/client/Spectacles/Kit"))
local Pixel = load(node("src/client/Mascots/Pixel"))
local Screen = load(node("src/client/Screen"))
local Vector2, UDim2 = roblox.Vector2, roblox.UDim2

local function named(root: Instance, name: string): { Frame }
	local results = {}
	for _, child in root:GetDescendants() do
		if child.Name == name and child:IsA("Frame") then
			table.insert(results, child)
		end
	end
	return results
end

local function checkGradients(root: Instance)
	for _, child in root:GetDescendants() do
		if child:IsA("UIGradient") then
			assert(
				#child.Color.Keypoints <= 20 and #child.Transparency.Keypoints <= 20,
				"Packed gradients fit Roblox"
			)
		end
	end
end

assert(Catalog.mascot("Albatross").name == "ALBATROSS")
assert(Catalog.mascot("Albatross").rarity == "JET STREAM")

local function checkTail(plumes)
	for _, plume in plumes do
		local count = #plume:GetChildren()
		assert(count >= 6 and count <= 10, "Every tail flame has six to ten linked segments")
		local endpoint
		for i = 1, count do
			local strip = assert(plume:FindFirstChild("Ribbon" .. i))
			local point = Vector2.new(strip.Position.X.Offset, strip.Position.Y.Offset)
			local angle = math.rad(strip.Rotation)
			local axis = Vector2.new(math.cos(angle), math.sin(angle))
			local width = strip.Size.Y.Offset
			local extension = if i == count then 1 else width * 0.5
			local span = (strip.Size.X.Offset - extension) * 0.5
			local keys = assert(strip:FindFirstChildOfClass("UIGradient")).Color.Keypoints
			local seam = (point - axis * span - (endpoint or Vector2.zero)).Magnitude
			assert(seam < 2.5, "Tail segments overlap after the GUI rounds their offsets")
			assert(
				keys[1].Value == roblox.Color3.fromHex("#3A0A06")
					and math.abs(width * keys[3].Time - 1) < 0.001
			)
			endpoint = point + axis * span
		end
	end
end

local reference = roblox.Instance.new("Frame")
local function artCorners(body: Frame, model: Frame, check: (Vector2) -> ())
	for _, strip in model:GetDescendants() do
		if strip:IsA("Frame") and strip.BackgroundTransparency == 0 then
			for _, dx in { 0, strip.Size.X.Offset } do
				for _, dy in { 0, strip.Size.Y.Offset } do
					check(Kit.bodyAnchor(body, strip, reference, Vector2.new(dx, dy))())
				end
			end
		end
	end
end

do
	local host = roblox.Instance.new("Frame")
	local build = load(node("src/client/Mascots/Phoenix"))
	local model, animate = build(host)
	local twin, replay = build(host)
	local head = model.Head
	local lastAngle, lastStart, starts = 0, 0, 0
	local moving = false
	for i = 1, 260 do
		animate(0.05, "idle")
		replay(0.05, "idle")
		assert(
			head.Rotation == twin.Head.Rotation and head.Position == twin.Head.Position,
			"Glances are seeded"
		)
		local delta = math.abs(head.Rotation - lastAngle)
		assert(delta < 6 and math.abs(head.Rotation) <= 12, "The head eases to a bounded glance")
		assert(math.abs(head.Position.X.Offset + 3) <= 4)
		if delta > 0.00001 and not moving then
			local interval = i * 0.05 - lastStart
			assert(interval >= 1.44 and interval <= 4.06, "Phoenix glances every 1.5–4 seconds")
			lastStart, starts = i * 0.05, starts + 1
		end
		moving, lastAngle = delta > 0.00001, head.Rotation
	end
	assert(starts >= 3)
	for _, particle in named(model, "IdleEmber") do
		assert(particle.Visible)
	end
	assert(#named(model, "IdleEmber") == 4 and #named(model, "TailEyespot") == 3)
	animate(0, "idle")
	assert(head.Rotation == 0 and head.Position == UDim2.fromOffset(-3, -10))
	for i = 1, 5 do
		assert(model["FlameLick" .. i].Visible)
	end
	host:Destroy()
end

local shelf = roblox.Instance.new("Frame")
for _, id in { "Phoenix", "Albatross" } do
	local card = roblox.Instance.new("TextButton")
	card.Size = UDim2.fromOffset(92, 96)
	card.Parent = shelf
	local viewport = Preview.addMascotTile(card, card, id)
	local left, top = viewport.Position.X.Offset, viewport.Position.Y.Offset
	local width = card.Size.X.Offset * viewport.Size.X.Scale + viewport.Size.X.Offset
	local height = viewport.Size.Y.Offset
	assert(viewport.ClipsDescendants and viewport.Rotation == 0, id .. " clips to its tile's art area")
	assert(left >= 0 and left + width <= card.Size.X.Offset and top >= 17 and top + height <= 62)

	local root = assert(viewport:FindFirstChildWhichIsA("Frame"))
	root.AbsolutePosition = Vector2.new(left, top)
	local content = assert(root:FindFirstChildWhichIsA("Frame"))
	local model = assert(content:FindFirstChildWhichIsA("Frame"))
	local center = Vector2.new(width * 0.5, height * 0.5)
	for _ = 1, 24 do
		Preview.update(1 / 30)
		artCorners(root, model, function(point)
			local pixel = center + point
			assert(pixel.X >= 2 and pixel.X <= width - 2, id .. " keeps both wingtips inside its icon")
			assert(pixel.Y >= 2 and pixel.Y <= height - 2, id .. " clears the perk and name rows")
		end)
	end
	card.Visible = false
end
shelf:Destroy()
print("Phoenix and Albatross shelf icons fit their tiles")

for _, id in { "Phoenix", "Albatross" } do
	local host = roblox.Instance.new("Frame")
	local mascot = Mascot.create(host)
	mascot.colors("Polka", id)
	local stageWidth, stageHeight = 139, 369
	local artWidth, artHeight = stageWidth - 16, stageHeight - 64
	local bounds = mascot.showcaseBounds(false, false, true)
	local scale = math.min(1.85, artWidth / bounds.Width, artHeight / bounds.Height)
	local center = 8 + artHeight / 2 - (bounds.Min.Y + bounds.Max.Y) * scale / 2
	mascot.layout(scale)
	mascot.update(0, 0, 0, center, false, 0, 0)
	local rig = host.Mascot
	local stage = assert(rig:FindFirstChildWhichIsA("Frame"))
	local stageBody = stage.StageBody
	local model = assert(stageBody:FindFirstChildWhichIsA("Frame"))
	local left, right = model.LeftWing, model.RightWing
	local leftOuter = assert(model:FindFirstChild("LeftWingOuter", true))
	local rightOuter = assert(model:FindFirstChild("RightWingOuter", true))
	local back = assert(stage.SpectacleBack:FindFirstChildWhichIsA("Frame"))
	local front = assert(stage.SpectacleFront:FindFirstChildWhichIsA("Frame"))
	local function checkStage()
		local stageScale = stage:FindFirstChildOfClass("UIScale").Scale
		artCorners(stageBody, model, function(point)
			assert(
				point.X * stageScale >= bounds.Min.X and point.X * stageScale <= bounds.Max.X,
				id .. " wing bounds"
			)
			assert(
				point.Y * stageScale >= bounds.Min.Y and point.Y * stageScale <= bounds.Max.Y,
				id .. " vertical bounds"
			)
			local x = stageWidth / 2 + rig.Position.X.Offset + point.X * stageScale * scale
			local y = rig.Position.Y.Offset + point.Y * stageScale * scale
			assert(
				x >= 0 and x <= stageWidth and y >= 0 and y <= artHeight + 16,
				id .. " fits the narrow Shop stage"
			)
		end)
	end
	local plumes = {}
	if id == "Phoenix" then
		for i = 1, 7 do
			plumes[i] = assert(model:FindFirstChild("TailPlume" .. i))
		end
		local count = 0
		for _, child in model:GetChildren() do
			if child.Name:match("^TailPlume%d+$") then
				count += 1
			end
		end
		assert(count == 7, "Phoenix owns seven independently hinged tail flames")
		checkTail(plumes)
	else
		assert(left.Rotation == 0 and right.Rotation == 0, "Albatross begins in a horizontal glide")
		assert(model.AviatorScarf and model.ScarfEnd1 and model.ScarfEnd2)
	end
	for i = 1, 40 do
		mascot.update(0, 1 / 60, i / 60, center, false)
		assert(mascot.activeEffects() <= Kit.mascotLimit, id .. " idle stays within the mascot GUI budget")
		checkStage()
		if id == "Phoenix" then
			checkTail(plumes)
		end
	end

	mascot.setCount(4, false, 4)
	local maxSweep, maxFx = 0, 0
	local sawLag, sawRipple = false, false
	local tailStrip = if id == "Phoenix" then model.TailPlume4.Ribbon4 else nil
	local stripPos = if tailStrip then tailStrip.Position else nil
	for i = 1, 125 do
		local time = i / 60
		mascot.update(65, 1 / 60, time, center, true, time, 1)
		checkStage()
		assert(mascot.activeEffects() <= Kit.mascotLimit, id .. " stays within the mascot GUI budget")
		assert(math.abs(left.Rotation + right.Rotation) < 0.01, id .. " arm beat is mirrored")
		assert(math.abs(leftOuter.Rotation + rightOuter.Rotation) < 0.01, id .. " outer beat is mirrored")
		maxSweep = math.max(maxSweep, math.abs(right.Rotation))
		sawLag = sawLag or math.abs(rightOuter.Rotation - right.Rotation) > 2
		if id == "Phoenix" then
			checkTail(plumes)
			local embers = 0
			for _, frame in named(front, "PhoenixEmber") do
				if frame.Visible then
					embers += 1
				end
			end
			maxFx = math.max(maxFx, embers)
			sawRipple = sawRipple
				or (
					tailStrip.Position ~= stripPos
					and plumes[1].Ribbon3.Rotation ~= plumes[2].Ribbon3.Rotation
				)
		else
			assert(left.Rotation <= 0 and right.Rotation >= 0 and rightOuter.Rotation >= 0, "No upward V")
			sawRipple = sawRipple or model.ScarfEnd1.Rotation ~= model.ScarfEnd2.Rotation
		end
	end
	assert(sawLag and sawRipple, id .. " flight uses independent moving layers")
	assert(maxSweep >= (if id == "Phoenix" then 20 else 23), id .. " reaches a full downstroke")
	assert(
		mascot.showcaseBounds(false) == mascot.showcaseBounds(true),
		"IDLE and CLIMB share showcase bounds"
	)

	if id == "Phoenix" then
		assert(
			maxFx == 16 and maxFx <= Kit.particleLimit,
			`Phoenix keeps the full sixteen-ember flight pool ({maxFx})`
		)
		assert(#back:GetChildren() == 0, "Phoenix spectacle does not overlay a second set of wings")
	else
		local build = load(node("src/client/Mascots/Albatross"))
		local poseStage = roblox.Instance.new("Frame")
		local poseBody = roblox.Instance.new("Frame")
		poseBody.Parent = poseStage
		local posed, animate = build(poseBody)
		local flight = { power = 1, lift = 1, phase = 0.5, prep = 0, brake = 0, bob = 0 }
		Pixel.setFlight(poseStage, flight)
		animate(1 / 60, "climb")
		for _, side in { -1, 1 } do
			local name = if side == -1 then "LeftWing" else "RightWing"
			local arm = posed[name]
			local outer = arm[name .. "Outer"]
			local tipJoint = outer[name .. "TipJoint"]
			local shoulder = Kit.bodyAnchor(poseBody, arm, reference, Vector2.zero)
			local armEnd = Kit.bodyAnchor(poseBody, arm, reference, Vector2.new(side * 30, 0))
			local wrist = Kit.bodyAnchor(poseBody, outer, reference, Vector2.zero)
			local outerEnd = Kit.bodyAnchor(poseBody, outer, reference, Vector2.new(side * 36, 0))
			local tipBase = Kit.bodyAnchor(poseBody, tipJoint, reference, Vector2.zero)
			local tip = Kit.bodyAnchor(poseBody, tipJoint[name .. "Tip"], reference, Vector2.zero)
			local function checkSeams()
				assert((armEnd() - wrist()).Magnitude < 0.001, "The wrist stays on the rotated shoulder")
				assert((outerEnd() - tipBase()).Magnitude < 0.001, "The tip stays on the rotated outer wing")
			end
			flight.phase = 0.5
			animate(1 / 60, "climb")
			assert(shoulder().Y < wrist().Y and wrist().Y < tip().Y, "Albatross arches down into a gull wing")
			local bend = math.abs(arm.Rotation + outer.Rotation + tipJoint.Rotation)
			assert(bend >= 70 and bend <= 90)
			for i = 0, 32 do
				flight.phase = i / 32
				animate(1 / 60, "climb")
				checkSeams()
			end
			assert(
				math.abs(shoulder().Y - wrist().Y) <= 2 and math.abs(wrist().Y - tip().Y) <= 2,
				"Albatross returns to a level glide"
			)
		end

		poseStage:Destroy()
		local ribbon = named(back, "Jetstream")
		assert(#ribbon == 16 and #named(back, "FlightLine") == 8)
		for _, name in { "LeftWingTip", "RightWingTip" } do
			local tip = Kit.bodyAnchor(stageBody, name, back, Vector2.zero)()
			local nearest = math.huge
			for _, segment in ribbon do
				local angle = math.rad(segment.Rotation)
				local midpoint = Vector2.new(segment.Position.X.Offset, segment.Position.Y.Offset)
				local halfLength = (segment.Size.X.Offset - segment.Size.Y.Offset / 2) / 2
				local start = midpoint - Vector2.new(math.cos(angle), math.sin(angle)) * halfLength
				nearest = math.min(nearest, (start - tip).Magnitude)
			end
			-- Kit.aim stores the midpoint and length in integer GUI offsets.
			assert(nearest <= 1.75, `Each cyan wake starts at its moving outer wing tip ({nearest})`)
		end
	end
	checkGradients(rig)

	Screen.reduceMotion = true
	mascot.update(65, 1 / 60, 3, 260, nil, 3, 1)
	assert(left.Rotation == 0 and right.Rotation == 0, "Reduce Motion holds a neutral wing pose")
	for _, ember in named(front, "PhoenixEmber") do
		assert(not ember.Visible, "Reduce Motion clears the ember pool")
	end
	Screen.reduceMotion = false
	mascot.destroy()
	assert(#host:GetChildren() == 0)

	local banner = Banner.create(host, id, "LongNavigatorUsername")
	if id == "Phoenix" then
		local holder = assert(banner.Badge:FindFirstChildWhichIsA("Frame"))
		local icon = assert(holder:FindFirstChildWhichIsA("Frame"))
		artCorners(holder, icon, function(point)
			local x, y = 22 + point.X, holder.Position.Y.Scale * 40 + point.Y
			assert(
				x >= 2 and x <= 42 and y >= 2 and y <= 38,
				`Phoenix fits the 44 x 40 banner badge ({x}, {y})`
			)
		end)
	end
	local art, rarity = banner.Art, banner.Rarity
	local username = assert(banner:FindFirstChild("Name"):FindFirstChildWhichIsA("TextLabel"))
	assert(username:FindFirstChildOfClass("UIGradient") and username:FindFirstChildOfClass("UIStroke"))
	for _, descendant in art:GetDescendants() do
		assert(not descendant:IsA("UICorner"), "Flight banners use square pixel scenery")
	end
	assert(#named(art, if id == "Phoenix" then "PixelFireWave" else "PixelCloud") == 5)
	local feature = named(art, if id == "Phoenix" then "BannerEmber" else "WindRibbon")[1]
	assert(feature)
	for _, width in { 155, 365 } do
		banner.AbsoluteSize = Vector2.new(width, 40)
		listeners[banner].AbsoluteSize()
		rarity.Text = Catalog.mark(Catalog.mascot(id).rarity)
		listeners[rarity].Text()
		local rightEdge = (rarity.Position.X.Scale + rarity.Size.X.Scale) * width
			+ rarity.Position.X.Offset
			+ rarity.Size.X.Offset
		assert(rightEdge <= width, "The rarity badge fits within the banner")
		assert((rarity.Size.Y.Offset > 0) == (width == 155), "Only the narrow tier badge needs its own row")
		assert(not rarity.TextWrapped and rarity.TextScaled)
	end
	local initial = feature.Position
	assert(heartbeat)(0.4)
	assert(feature.Position ~= initial, "The banner animates its illustrated scenery")
	Screen.reduceMotion = true
	local frozen = feature.Position
	assert(heartbeat)(0.4)
	assert(feature.Position == frozen, "Reduce Motion freezes the banner")
	Screen.reduceMotion = false
	checkGradients(banner)
end

print("Phoenix and Albatross flight rigs, spectacles, budgets and banners passed")

local function visibleCorners(body: Frame, root: Frame, check: (Vector2, Frame) -> ())
	for _, item in root:GetDescendants() do
		if item:IsA("Frame") and item.BackgroundTransparency < 1 then
			local node: Instance? = item
			while node and node ~= root and node:IsA("GuiObject") and node.Visible do
				node = node.Parent
			end
			if node == root then
				for _, offset in
					{
						Vector2.zero,
						Vector2.new(item.Size.X.Offset, 0),
						Vector2.new(0, item.Size.Y.Offset),
						Vector2.new(item.Size.X.Offset, item.Size.Y.Offset),
					}
				do
					check(Kit.bodyAnchor(body, item, reference, offset)(), item)
				end
			end
		end
	end
end

for _, id in { "NoillirkPrime", "AstralSovereign", "Phoenix", "Albatross", "StarAngler" } do
	local royal = id == "NoillirkPrime" or id == "AstralSovereign"
	local host = roblox.Instance.new("Frame")
	local mascot = Mascot.create(host)
	mascot.colors("Sunrise", id)
	local bounds = mascot.showcaseBounds(false)
	assert(bounds == mascot.showcaseBounds(true), id .. " keeps the same Shop fit in both modes")
	local rig = host.Mascot
	local stage = assert(rig:FindFirstChildWhichIsA("Frame"))
	local body = stage.StageBody
	local astralParticles = if id == "AstralSovereign" then stage.SpectacleFront else nil
	local stageScale = stage:FindFirstChildOfClass("UIScale").Scale
	local sawEffect = false
	for _, stageSize in { Vector2.new(139, 369), Vector2.new(455, 455) } do
		local scale, pivot = Mascot.fitShowcase(bounds, stageSize)
		mascot.layout(scale)
		mascot.perch(pivot.X, 0)
		local dt = 1 / 30
		for i = 1, 193 do
			local time = i * dt
			local climbing = i > 30 and i <= 155
			Screen.reduceMotion = i >= 192
			if i == 31 or i == 127 then
				mascot.setCount(3, false, 4)
			end
			mascot.update(if climbing then 400 else 0, dt, time, pivot.Y, climbing or i == 193)
			visibleCorners(body, stage, function(point, item)
				sawEffect = sawEffect
					or item.Name == "Jetstream"
					or item.Name == "PhoenixEmber"
					or item.Name == "AnglerLightCone"
					or (astralParticles ~= nil and item:IsDescendantOf(astralParticles))
				if royal then
					local p = point * stageScale
					assert(
						p.X >= bounds.Min.X
							and p.X <= bounds.Max.X
							and p.Y >= bounds.Min.Y
							and p.Y <= bounds.Max.Y,
						`{id} {item.Name} stays inside its showcase bounds ({p})`
					)
				end
				local x = stageSize.X / 2 + rig.Position.X.Offset + point.X * stageScale * scale
				local y = rig.Position.Y.Offset + point.Y * stageScale * scale
				assert(x >= 0 and x <= stageSize.X, id .. " art stays inside the Shop stage")
				assert(y >= 0 and y <= stageSize.Y - 48, id .. " art clears the Shop controls")
			end)
			assert(mascot.activeEffects() <= Kit.mascotLimit)
		end
		Screen.reduceMotion = false
	end
	if id == "Phoenix" or id == "Albatross" or id == "StarAngler" or astralParticles then
		assert(sawEffect, id .. " includes the active attached effect in the fit check")
	end
	mascot.destroy()

	if royal then
		local banner = Banner.create(host, id, "Navigator", { Size = UDim2.fromOffset(180, 40) })
		local badge = banner.Badge
		local holder = assert(badge:FindFirstChildWhichIsA("Frame"))
		local left, right, top, bottom = math.huge, -math.huge, math.huge, -math.huge
		visibleCorners(holder, badge, function(point)
			local x, y = point.X + holder.Position.X.Scale * 44, point.Y + holder.Position.Y.Scale * 40
			left, right = math.min(left, x), math.max(right, x)
			top, bottom = math.min(top, y), math.max(bottom, y)
		end)
		assert(left >= 0 and right <= 44 and top >= 0 and bottom <= 40, id .. " fits its badge column")
		assert(
			math.abs((left + right) / 2 - 22) < 1 and math.abs((top + bottom) / 2 - 20) < 1,
			id .. " is centered in its badge column"
		)
	end
	host:Destroy()
end

print("Royal badges and Shop showcase silhouettes and effects fit mobile and desktop")
