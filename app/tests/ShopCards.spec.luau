--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector2, UDim2 = roblox.Vector2, roblox.UDim2

roblox.implementProperty("Instance", "Destroying", function()
	return { Once = function() end }
end)

local modules: { [string]: any } = { ["src/client/Sounds"] = {} }
local function node(path: string): any
	return setmetatable({ path = path }, {
		__index = function(_, key: string)
			return node(if key == "Parent" then assert(path:match("(.+)/[^/]+$")) else path .. "/" .. key)
		end,
	})
end

local function load(module: any): any
	local path: string = module.path
	if not modules[path] then
		local env: { [string]: any } = table.clone(roblox)
		env.script, env.require = module, load
		env.game = {
			GetService = function()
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
		local file = if fs.isDir(path) then path .. "/init.luau" else path .. ".luau"
		modules[path] = luau.load(fs.readFile(file), { debugName = path, environment = env })()
	end
	return modules[path]
end

local Config = load(node("src/shared/Config"))
local Preview = load(node("src/client/Preview"))
local Screen = load(node("src/client/Screen"))

local function resolve(value: UDim2, parentSize: Vector2): Vector2
	return Vector2.new(
		value.X.Offset + value.X.Scale * parentSize.X,
		value.Y.Offset + value.Y.Scale * parentSize.Y
	)
end

local function toViewport(point: Vector2, frame: Frame, viewport: Frame, size: Vector2): Vector2
	local transform = frame
	while transform ~= viewport do
		local dimensions: Vector2 = size
		local ancestors: { Frame } = {}
		local parent = transform.Parent :: Frame
		while parent ~= viewport do
			table.insert(ancestors, parent)
			parent = parent.Parent :: Frame
		end
		for i = #ancestors, 1, -1 do
			dimensions = resolve(ancestors[i].Size, dimensions)
		end
		local position = resolve(transform.Position, dimensions)
		local extent = resolve(transform.Size, dimensions)
		local center = extent / 2
		local relative = point - center
		local angle = math.rad(transform.Rotation)
		local zoom = transform:FindFirstChildOfClass("UIScale")
		point = position
			+ (
					center
					- extent * transform.AnchorPoint
					+ Vector2.new(
						relative.X * math.cos(angle) - relative.Y * math.sin(angle),
						relative.X * math.sin(angle) + relative.Y * math.cos(angle)
					)
				)
				* (if zoom then zoom.Scale else 1)
		transform = transform.Parent :: Frame
	end
	return point
end

local function visible(frame: Frame, viewport: Frame): boolean
	while frame ~= viewport do
		if not frame.Visible then
			return false
		end
		frame = frame.Parent :: Frame
	end
	return true
end

local host = roblox.Instance.new("Frame")
local cards = {}
local function addCard(id: string, mascot: string, emote: string?)
	local card = roblox.Instance.new("TextButton")
	card.Size, card.Parent = UDim2.fromOffset(92, 96), host
	local viewport = Preview.addMascotTile(card, host, mascot, emote)
	assert(viewport.ClipsDescendants and not viewport.Interactable and not viewport.Active)
	-- Pet cards are just the portrait and the name; emote cards keep their price line under the art.
	local top, bottom = 17, 62
	if not emote then
		local tile = Preview.PetTile
		top, bottom = tile.top, tile.top + tile.height
		-- The portrait sits centred in the backdrop between the 4 px tier line and the nameplate, and the
		-- name sits centred in the plate. The art box keeps its 58 px height, so pets keep their size.
		assert(tile.height == 58, id .. " pet portrait keeps its size")
		assert(top >= 4 + 2 and bottom <= tile.plateTop - 2, id .. " pet portrait fits inside the backdrop")
		assert(
			math.abs((top - 4) - (tile.plateTop - bottom)) <= 1,
			id .. " pet portrait is centred in the backdrop"
		)
		local above, below = tile.nameTop - tile.plateTop, 96 - (tile.nameTop + 16)
		assert(above >= 0 and math.abs(above - below) <= 1, id .. " pet name sits centred in the nameplate")
	end
	assert(
		viewport.Position.Y.Offset == top and viewport.Position.Y.Offset + viewport.Size.Y.Offset == bottom
	)
	local root = assert(viewport:FindFirstChildWhichIsA("Frame"))
	if emote then
		local content = assert(root:FindFirstChildWhichIsA("Frame"))
		assert(#content:GetChildren() > 2, id .. " draws emote props alongside the mascot and scale")
	end
	root.AbsolutePosition = Vector2.zero
	cards[id] = { viewport = viewport, root = root }
end
for _, def in Config.Mascots do
	addCard(def.id, def.id)
end
Preview.emoteMascot = "Phoenix"
for _, def in Config.Emotes do
	addCard(`Emote:{def.id}`, Preview.emoteMascot, def.id)
end

for sample = 0, 2 do
	if sample > 0 then
		Preview.update(if sample == 1 then math.pi / (2 * 1.6) else math.pi / 1.6)
	end
	for id, card in cards do
		local art = card.viewport
		local size = resolve(art.Size, Vector2.new(92, 96))
		local min, max = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
		for _, pixel in art:GetDescendants() do
			if pixel:IsA("Frame") and pixel.BackgroundTransparency < 1 and visible(pixel, art) then
				-- The drawn mascot's filled rectangles use pixel dimensions.
				for _, x in { 0, pixel.Size.X.Offset } do
					for _, y in { 0, pixel.Size.Y.Offset } do
						local p = toViewport(Vector2.new(x, y), pixel, art, size)
						min = Vector2.new(math.min(min.X, p.X), math.min(min.Y, p.Y))
						max = Vector2.new(math.max(max.X, p.X), math.max(max.Y, p.Y))
					end
				end
			end
		end
		assert(
			min.X >= 2 and min.Y >= 2 and max.X <= size.X - 2 and max.Y <= size.Y - 2,
			id .. " has 2 px margins"
		)
		local fill = (max - min) / size
		assert(
			math.max(fill.X, fill.Y) >= 0.6 and math.max(fill.X, fill.Y) <= 0.85,
			id .. " fills 60–85% on its dominant axis"
		)
		-- 2 px for a 45 px art box. The sway rotates the portrait, which moves its outline's centre in
		-- proportion to the art's size, so taller boxes (pet cards) get the same share of their height.
		local tolerance = 2 * math.max(1, size.Y / 45)
		assert(((min + max) / 2 - size / 2).Magnitude <= tolerance, id .. " is centered in its art box")
	end
end
Screen.reduceMotion = true
Preview.update(0.2)
for _, card in cards do
	assert(card.root.Rotation == 0)
end

-- Later tiles of a pet clone the first one's portrait, and a portrait warmed ahead of time matches one built
-- on a card: both read exactly like a fresh build, pixel for pixel.
local function signature(viewport: Instance): string
	local parts = {}
	local root = assert(viewport:FindFirstChildWhichIsA("Frame"))
	for _, d in root:GetDescendants() do
		local line = d.ClassName .. d.Name
		if d:IsA("GuiObject") then
			line ..= tostring(d.Position) .. tostring(d.Size) .. d.Rotation .. tostring(d.BackgroundColor3)
			line ..= d.BackgroundTransparency .. tostring(d.Visible) .. d.ZIndex
		elseif d:IsA("UIScale") then
			line ..= d.Scale
		end
		table.insert(parts, line)
	end
	return table.concat(parts, "\n")
end
local function tile(mascot: string, emote: string?, width: number?): Instance
	local card = roblox.Instance.new("TextButton")
	card.Size, card.Parent = UDim2.fromOffset(width or 92, 96), host
	return Preview.addMascotTile(card, host, mascot, emote)
end
-- A second copy of Preview has no portraits yet, so its tiles are built from scratch.
modules["src/client/Preview"] = nil
local FreshPreview = load(node("src/client/Preview"))
for _, def in Config.Mascots do
	assert(
		signature(tile(def.id)) == signature(cards[def.id].viewport),
		def.id .. " clones its first portrait"
	)
	assert(not Preview.warmTile(def.id, 92), def.id .. " is warmed once")
	assert(Preview.warmTile(def.id, 90), def.id .. " warms a new tile width")
	local card = roblox.Instance.new("TextButton")
	card.Size, card.Parent = UDim2.fromOffset(90, 96), host
	assert(
		signature(tile(def.id, nil, 90)) == signature(FreshPreview.addMascotTile(card, host, def.id)),
		def.id .. " warmed portrait matches a fresh build"
	)
end
local first = Config.Emotes[1]
assert(
	signature(tile(Preview.emoteMascot, first.id)) == signature(cards[`Emote:{first.id}`].viewport),
	"emote tiles clone their first portrait"
)
host:Destroy()

print(
	`Shop card art fit, sway margins, Reduce Motion and portrait clones verified for {#Config.Mascots} mascots and {#Config.Emotes} Phoenix emotes`
)
