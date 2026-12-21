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
	local frames = 1
	for _, item in model:GetDescendants() do
		if item:IsA("GuiObject") then
			frames += 1
		end
	end
	assert(frames < 160, `The Phoenix rig draws both poses in under 160 GUI frames ({frames})`)
	local zoom = model:FindFirstChildOfClass("UIScale")
	local head, lid = model.Head, model.Head.EyeBlinkOverlay
	local leftWing, rightWing = model.LeftWing, model.RightWing
	local leftTip, rightTip = leftWing.LeftWingtip, rightWing.RightWingtip
	local plumes = { model.TailPlume1, model.TailPlume2, model.TailPlume3 }
	assert(lid.ZIndex > 2 and not lid.Visible, "The blink lid sits above the eye, open at rest")
	local function embers(): number
		local lit = 0
		for _, child in model:GetChildren() do
			if child.Name == "Ember" and child.Visible then
				lit += 1
				assert(child.Size == UDim2.fromOffset(3, 3), "Embers are single square art cells")
			end
		end
		return lit
	end
	local function still(): string
		local parts = {}
		for _, item in model:GetDescendants() do
			if item:IsA("GuiObject") and item.Visible then
				table.insert(
					parts,
					item:GetFullName() .. tostring(item.Position) .. tostring(item.Size) .. item.Rotation
				)
			end
		end
		table.sort(parts)
		return table.concat(parts, "|")
	end
	animate(0, "idle")
	local idleStill = still()

	-- IDLE hover: a 2.2 Hz mirrored beat from -16 to +14 degrees, the primaries trailing by 0.08 s, the
	-- plumes swaying out of phase, and 4 degree head tilts, all seeded so twin rigs stay in step.
	local minWing, maxWing, maxHead, maxPlume, maxEmbers = math.huge, -math.huge, 0, 0, 0
	local sawPhase, crossings, lastWing = false, 0, nil
	local closures, shutFrames, lastClose, shut = {}, 0, nil, false
	for i = 1, 1800 do
		animate(1 / 60, "idle")
		replay(1 / 60, "idle")
		assert(
			head.Rotation == twin.Head.Rotation and lid.Visible == twin.Head.EyeBlinkOverlay.Visible,
			"Glances and blinks are seeded"
		)
		assert(math.abs(leftWing.Rotation + rightWing.Rotation) < 1e-6, "The arm beat is mirrored")
		assert(math.abs(leftTip.Rotation + rightTip.Rotation) < 1e-6, "The primaries are mirrored")
		assert(zoom.Scale == 2, "The idle rig keeps its scale")
		minWing, maxWing = math.min(minWing, leftWing.Rotation), math.max(maxWing, leftWing.Rotation)
		maxHead = math.max(maxHead, math.abs(head.Rotation))
		for _, plume in plumes do
			maxPlume = math.max(maxPlume, math.abs(plume.Rotation))
		end
		sawPhase = sawPhase
			or (plumes[1].Rotation ~= plumes[2].Rotation and plumes[2].Rotation ~= plumes[3].Rotation)
		if lastWing and lastWing < 0 and leftWing.Rotation >= 0 then
			crossings += 1
		end
		lastWing = leftWing.Rotation
		maxEmbers = math.max(maxEmbers, embers())
		if lid.Visible then
			shutFrames += 1
			if not shut then
				table.insert(closures, i / 60)
			end
		end
		shut = lid.Visible
	end
	assert(
		minWing <= -15.5 and minWing >= -16.01 and maxWing >= 13.5 and maxWing <= 14.01,
		"Idle wings beat -16..+14"
	)
	-- The arm crosses zero upward once per beat: about 2.2 beats a second over 30 seconds.
	assert(crossings >= 63 and crossings <= 69, `The idle hover beats at 2.2 Hz ({crossings})`)
	assert(maxHead >= 2 and maxHead <= 4.001, `Head micro-tilts stay within 4 degrees ({maxHead})`)
	assert(sawPhase and maxPlume >= 9.5 and maxPlume <= 10.001, "Idle plumes sway 10 degrees out of phase")
	assert(maxEmbers >= 1 and maxEmbers <= 8, "Idle embers drift from a pool of eight")
	local doubles = 0
	for k = 2, #closures do
		local gap = closures[k] - closures[k - 1]
		if gap < 1 then
			doubles += 1
			assert(gap >= 0.18 and gap <= 0.23, "A double blink reopens briefly")
		else
			assert(gap >= 2.48 and gap <= 4.53, `Blinks come every 2.5-4.5 s ({gap})`)
		end
	end
	assert(#closures - doubles >= 7, "The Phoenix blinks through a 30 second hover")
	local perClosure = shutFrames / #closures
	assert(perClosure >= 6 and perClosure <= 7.5, `Each blink shuts for about 110 ms ({perClosure} frames)`)

	-- CLIMB: the swap launches the body upward, then a faster high-V stroke from -22 to +28 degrees.
	local lowest, minWing2, maxWing2, maxPlume2 = 0, math.huge, -math.huge, 0
	for i = 1, 240 do
		animate(1 / 60, "climb")
		assert(zoom.Scale == 2, "CLIMB keeps 100% of the IDLE scale")
		if i <= 30 then
			lowest = math.min(lowest, model.Position.Y.Offset)
		elseif i > 90 then
			minWing2, maxWing2 = math.min(minWing2, leftWing.Rotation), math.max(maxWing2, leftWing.Rotation)
			for _, plume in plumes do
				maxPlume2 = math.max(maxPlume2, math.abs(plume.Rotation))
			end
		end
		assert(math.abs(leftWing.Rotation + rightWing.Rotation) < 1e-6)
		assert(embers() <= 8)
	end
	assert(lowest <= -10, `The climb launches with a snappy upward kick ({lowest})`)
	assert(minWing2 <= -21 and maxWing2 >= 27 and maxWing2 <= 28.01, "Climb wings beat -22..+28")
	assert(maxPlume2 >= 15 and maxPlume2 <= 16.5, `Climb plumes sway up to 16 degrees ({maxPlume2})`)

	-- Still frames: stopping recycles every ember, opens the lid, squares the joints and redraws the art.
	animate(0, "climb")
	assert(embers() == 0 and not lid.Visible and leftWing.Rotation == 0 and head.Rotation == 0)
	assert(model.Position == UDim2.fromOffset(0, 0) and model.Rotation == 0)
	animate(0, "idle")
	assert(still() == idleStill, "Stopping redraws the idle reference exactly")
	animate(1 / 60, "cheer")
	animate(0, "cheer")
	assert(embers() == 0 and leftWing.Rotation == 0, "A frozen frame (Reduce Motion) holds the still pose")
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
	-- Pet cards centre a 58 px portrait between the tier line and the nameplate (Preview.PetTile).
	local tile = Preview.PetTile
	assert(left >= 0 and left + width <= card.Size.X.Offset and top == tile.top and height == tile.height)
	assert(top >= 6 and top + height <= tile.plateTop - 2)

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
	local outer = if id == "Phoenix" then "Wingtip" else "WingOuter"
	local leftOuter = assert(model:FindFirstChild("Left" .. outer, true))
	local rightOuter = assert(model:FindFirstChild("Right" .. outer, true))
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
		for i = 1, 3 do
			plumes[i] = assert(model:FindFirstChild("TailPlume" .. i))
		end
		local count = 0
		for _, child in model:GetChildren() do
			if child.Name:match("^TailPlume%d+$") then
				count += 1
			end
		end
		assert(count == 3, "Phoenix owns three independently hinged ribbon plumes")
		assert(not model:FindFirstChild("Balloon", true), "The Phoenix flies without balloons")
	else
		assert(left.Rotation == 0 and right.Rotation == 0, "Albatross begins in a horizontal glide")
		assert(model.AviatorScarf and model.ScarfEnd1 and model.ScarfEnd2)
	end
	for i = 1, 40 do
		mascot.update(0, 1 / 60, i / 60, center, false)
		assert(mascot.activeEffects() <= Kit.mascotLimit, id .. " idle stays within the mascot GUI budget")
		checkStage()
	end

	mascot.setCount(4, false, 4)
	local maxSweep, maxFx = 0, 0
	local sawLag, sawRipple = false, false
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
			-- The rig sheds its own pooled square embers off the wingtips and plume tips.
			local embers = 0
			for _, frame in named(model, "Ember") do
				if frame.Visible then
					embers += 1
				end
			end
			maxFx = math.max(maxFx, embers)
			sawRipple = sawRipple
				or (plumes[1].Rotation ~= plumes[2].Rotation and plumes[2].Rotation ~= plumes[3].Rotation)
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
		assert(maxFx >= 2 and maxFx <= 8, `Phoenix sheds embers from its pool of eight ({maxFx})`)
		-- The spectacle's back layer holds only its falling ember sprites: plain squares, never a second set of wings.
		for _, item in back:GetDescendants() do
			assert(not item.Name:find("Wing") and (item:IsA("Frame") or item:IsA("UIScale")))
		end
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
	for _, ember in named(model, "Ember") do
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
					or item.Name == "Ember"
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
