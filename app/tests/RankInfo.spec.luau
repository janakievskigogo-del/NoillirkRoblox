--!strict
-- Run from app with lune run tests/RankInfo.spec.luau.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local V = roblox.Vector2
local events = {}
local function event(inst, key)
	events[inst] = events[inst] or {}
	if not events[inst][key] then
		local signal = {}
		function signal:Connect(fn)
			self.fire = fn
			return {
				Disconnect = function()
					self.fire = nil
				end,
			}
		end
		signal.Once = signal.Connect
		events[inst][key] = signal
	end
	return events[inst][key]
end
roblox.implementMethod("Instance", "GetPropertyChangedSignal", event)
roblox.implementProperty("Instance", "Destroying", function(inst)
	return event(inst, "Destroying")
end)
for _, key in { "Activated", "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost", "InputBegan" } do
	roblox.implementProperty("TextButton", key, function(inst)
		return event(inst, key)
	end)
end

local shared = { Theme = "Theme", Ranked = "Ranked", Config = "Config", RunSettings = "RunSettings" }
local client = { Ui = "Ui", Screen = "Screen", Sounds = "Sounds" }
local screens = { Parent = client, Toolbar = "Toolbar", RankBadge = "RankBadge", RankPixels = "RankPixels" }
local modules: any = {
	Config = { StudioSaves = false },
	Sounds = setmetatable({}, {
		__index = function()
			return function() end
		end,
	}) :: any,
	RunSettings = {},
}
local clock = 1
local encoding = {}
function encoding:Base64Decode(encoded)
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local s = buffer.tostring(encoded)
	local result = buffer.create(math.floor(#s * 3 / 4))
	local value, bits, n = 0, 0, 0
	for i = 1, #s do
		local c = s:sub(i, i)
		if c == "=" then
			break
		end
		value = value * 64 + assert(alphabet:find(c, 1, true)) - 1
		bits += 6
		if bits >= 8 then
			bits -= 8
			buffer.writeu8(result, n, bit32.rshift(value, bits))
			value %= 2 ^ bits
			n += 1
		end
	end
	return buffer.tostring(result):sub(1, n)
end
local decoded
function encoding:DecompressBuffer(packed)
	decoded = buffer.fromstring(serde.decompress("zstd", packed))
	return decoded
end
local services: any = {
	ReplicatedStorage = {
		Shared = shared,
		WaitForChild = function()
			return shared
		end,
	},
	GuiService = {},
	RunService = {
		IsStudio = function()
			return false
		end,
	},
	EncodingService = encoding,
	AssetService = {
		CreateEditableImage = function()
			return nil
		end,
	},
}
local function load(name, path, parent)
	local env = table.clone(roblox)
	env.script = { Parent = parent }
	env.os = {
		clock = function()
			return clock
		end,
	}
	env.game = {
		GetService = function(_, key)
			return services[key]
		end,
	}
	env.require = function(id)
		return assert(modules[id], id)
	end
	modules[name] =
		luau.load(fs.readFile("src/" .. path .. name .. ".luau"), { debugName = name, environment = env })()
end
for _, name in { "Theme", "Ranked" } do
	load(name, "shared/", shared)
end
for _, name in { "Ui", "Screen" } do
	load(name, "client/", client)
end
modules.Screen.singleLine = function() end
for _, name in { "Toolbar", "RankPixels", "RankBadge", "Home", "RankInfo" } do
	load(name, "client/Screens/", screens)
end

local gui = roblox.Instance.new("ScreenGui")
local layer = roblox.Instance.new("Frame")
layer.Parent = gui
local function press(button)
	clock += 1
	event(button, "Activated").fire()
end
local function has(parent, value)
	for _, item in parent:GetDescendants() do
		if item:IsA("TextLabel") and item.Text == value then
			return true
		end
	end
	return false
end
local function unexpected()
	error("unexpected Home action")
end
local shade, refresh
local function close()
	shade:Destroy()
	shade = nil
	layer.Interactable = true
end
local function open()
	assert(not shade)
	layer.Interactable = false
	shade, refresh = modules.RankInfo.open(layer, 42, close, false)
end
local home = modules.Home.create(layer, {
	openRankInfo = open,
	help = unexpected,
	shop = unexpected,
	sound = unexpected,
	mode = unexpected,
	solo = unexpected,
	multiplayer = unexpected,
}, gui)
local rank = home.root.RankBadge
home.update({}, {})
assert(rank.Text ~= "" and #rank.Badge:GetChildren() == 0)
local function record(rp, placed)
	return { rp = rp, placements = if placed then modules.Ranked.PLACEMENTS else 1, matches = 4, season = "A" }
end
for i, rp in { 1725, 0, 300, 600, 900, 1200, 1500, 1800 } do
	local r = record(rp, i ~= 1)
	home.update({ ranked = r }, {})
	assert(modules.RankBadge.index(r) == i)
	local strips = rank.Badge:FindFirstChildOfClass("Frame"):GetChildren()
	assert(#strips > 0 and #strips < 400)
	local count = 0
	for _, strip in strips do
		local x = strip.Position.X.Scale * 64
		local y = strip.Position.Y.Scale * 64
		local keys = strip.UIGradient.Color.Keypoints
		for j = 1, #keys, 2 do
			local p = ((i - 1) * 4096 + y * 64 + x + (j - 1) / 2) * 4
			assert(buffer.readu8(decoded, p + 3) == 255)
			assert(
				keys[j].Value
					== roblox.Color3.fromRGB(
						buffer.readu8(decoded, p),
						buffer.readu8(decoded, p + 1),
						buffer.readu8(decoded, p + 2)
					)
			)
			count += 1
		end
	end
	local opaque = 0
	for p = (i - 1) * 16384 + 3, i * 16384 - 1, 4 do
		if buffer.readu8(decoded, p) > 0 then
			opaque += 1
		end
	end
	assert(count == opaque)
end
print("All eight toolbar states and fallback pixels passed")

local rows = {}
for i = 1, 100 do
	rows[i] = { userId = i, name = "LongPlayerName" .. i, value = 2000 - i }
end
local info = { boards = { ranked = rows }, online = 2 }
for _, size in
	{
		V.new(1460, 758),
		V.new(844, 390),
		V.new(667, 375),
		V.new(390, 844),
		V.new(320, 568),
		V.new(320, 510),
		V.new(667, 317),
	}
do
	layer.AbsoluteSize = size
	home.layout(
		size.X,
		size.Y,
		8,
		8,
		8,
		8,
		if size.X > 420 then size.X - 60 else nil,
		-49,
		roblox.Rect.new(0, 0, 120, 90)
	)
	assert(home.root.Help.Position.X.Offset - rank.Position.X.Offset == 52)
	assert(rank.Position.Y == home.root.Help.Position.Y)
	assert(rank.Size == home.root.Help.Size)
	if size.X < 420 then
		local shop = home.root.LobbyShop
		assert(shop.Position.X.Offset + shop.Size.X.Offset + 6 <= rank.Position.X.Offset)
		assert(shop.Position.Y.Offset + shop.Size.Y.Offset < home.root.Logo.Position.Y.Offset)
	end
	press(rank)
	press(rank)
	local panel = shade.Window
	local body = panel.Content
	local width, height = panel.Size.X.Offset + 4, panel.Size.Y.Offset + 4
	assert(width * panel.UIScale.Scale <= size.X and height * panel.UIScale.Scale <= size.Y)
	if size.X == 1460 then
		assert(width == 574 and height == 564)
		assert(body.Ranks.Progress.Bar.Position == roblox.UDim2.fromOffset(115, 168))
		assert(body.Ranks.Progress.Bar.Size == roblox.UDim2.fromOffset(344, 18))
		assert(body.Leaderboard.Rows.Size == roblox.UDim2.fromOffset(542, 281))
		assert(body.Leaderboard.You.Position == roblox.UDim2.fromOffset(16, 446))
	end
	if size.X == 844 then
		assert(width == 574 and height == 378)
	end
	if size.X == 390 then
		assert(width == 370 and height == 578)
	end
	assert(body.Ranks.Visible and not body.Leaderboard.Visible and not body.StartClimb.Interactable)
	for _, name in modules.RankBadge.names do
		local tile = body.Ranks[name]
		assert(tile:IsA("Frame") and not tile.Interactable and not tile.Active and not tile.Selectable)
		for _, child in tile:GetChildren() do
			if child:IsA("Frame") then
				assert(child.Name == "Badge", "Unexpected corner mark")
			end
		end
		assert(tile.Position.Y.Offset + tile.Size.Y.Offset < body.Cancel.Position.Y.Offset)
		local icon = tile.Badge
		assert(
			icon.Size.X == icon.Size.Y and icon.Position.Y.Offset >= icon.Size.Y.Offset / 2,
			name .. " clipped at " .. tostring(size)
		)
	end
	local function update(r)
		home.update({ ranked = r }, info)
		refresh(r, info)
	end
	local ranks = body.Ranks
	local function selected(expected)
		assert(has(ranks, "RANK LADDER") and not ranks:FindFirstChildWhichIsA("GuiButton", true))
		for i, name in modules.RankBadge.names do
			local tile = ranks[name]
			assert(tile.UIStroke.Thickness == 2)
			assert(tile.UIStroke.Color == roblox.Color3.fromHex(if expected == i then "F4C542" else "262930"))
			assert(
				tile.BackgroundColor3 == roblox.Color3.fromHex(if expected == i then "2C2923" else "1D222B")
			)
		end
	end
	assert(not body:FindFirstChild("BoardPosition", true) and not ranks:FindFirstChild("Reset", true))
	selected(nil)
	assert(has(ranks.Progress, "Loading…") and not ranks.Season.Visible)
	for done = 0, 2 do
		local r = record(1725, false)
		r.placements = done
		update(r)
		selected(1)
		assert(has(ranks.Progress, "Unranked") and has(ranks.Progress, "Bronze"))
		assert(has(ranks.Progress, done .. " / 3") and has(ranks.Progress, "Placements"))
		assert(has(ranks.Progress, if done == 2 then "1 match left" else (3 - done) .. " matches left"))
		assert(math.abs(ranks.Progress.Bar.Track.Fill.Size.X.Scale - done / 3) < 0.001)
	end
	update(record(1725, true))
	selected(7)
	assert(has(ranks.Progress, "1,725 RP") and has(ranks.Progress, "1,800 RP"))
	assert(ranks.Progress.Bar.Track.Fill.Size.X.Scale == 0.75)
	for _, rp in { 1800, 2485 } do
		update(record(rp, true))
		selected(8)
		assert(not ranks.Progress.Visible and ranks.Season.Visible)
		assert(has(ranks.Season, "THIS SEASON") and has(ranks.Season, "#42"))
		assert(
			has(
				ranks.Season,
				modules.Screen.format(rp)
					.. ' <font size="'
					.. (if width < 510 then 12 else 15)
					.. '">PTS</font>'
			)
		)
		local dragon = ranks.Season.Badge
		assert(dragon.Position.X.Offset == ranks.Season.Size.X.Offset / 2)
		assert(
			dragon.Size.X == dragon.Size.Y
				and dragon.Size.X.Offset == (if size.Y < 470 then 58 elseif width < 510 then 74 else 86)
		)
	end
	update(record(1725, true))
	selected(7)
	assert(ranks.Progress.Visible and not ranks.Season.Visible)
	update(record(2485, true))
	press(body.BoardTab)
	assert(body.Leaderboard.Visible and has(body.Leaderboard.You, "#42"))
	local list = body.Leaderboard.Rows
	list.CanvasPosition = V.new(0, 470)
	event(list, "CanvasPosition").fire()
	update(record(600, true))
	assert(list.CanvasPosition.Y == 470 and has(body.Leaderboard.You, "Gold"))
	press(body.RanksTab)
	assert(ranks.Visible and ranks.Progress.Visible and not ranks.Season.Visible)
	selected(4)
	press(body.BoardTab)
	assert(body.Leaderboard.Visible)
	press(body.Cancel)
	assert(not shade)
	print("Layout and interactions passed", size)
end

press(rank)
local content = shade.Window.Content
press(content.BoardTab)
assert(has(content.Leaderboard, "Loading…"))
refresh(nil, { boards = {} })
assert(has(content.Leaderboard, "Leaderboard unavailable"))
refresh(nil, { boards = { ranked = {} } })
assert(has(content.Leaderboard, "No scores yet") and has(content.Leaderboard.You, "—"))
local function checkPosition(r, board, expected)
	refresh(r, board)
	assert(has(content.Leaderboard.You, expected))
	press(content.RanksTab)
	assert(content.Ranks.Season.Visible and has(content.Ranks.Season, expected))
	press(content.BoardTab)
end
rows[42].userId = 142
rows[12].userId = 42
local asc = record(2485, true)
checkPosition(asc, info, "#12")
layer.AbsoluteSize = V.new(390, 844)
event(shade, "AbsoluteSize").fire()
content = shade.Window.Content
assert(content.Leaderboard.Visible and has(content.Leaderboard.You, "#12"))
press(content.RanksTab)
assert(has(content.Ranks.Season, "#12"))
layer.AbsoluteSize = V.new(844, 390)
event(shade, "AbsoluteSize").fire()
content = shade.Window.Content
assert(content.Ranks.Season.Visible and content.Ranks.Season.Badge.Size.X.Offset == 58)
local reset = record(0, false)
reset.season = "B"
refresh(reset, info)
assert(
	content.Ranks.Progress.Visible
		and has(content.Ranks.Progress, "Bronze")
		and not content.Ranks.Season.Visible
)
press(content.BoardTab)
rows[12].userId = 12
for i, row in rows do
	row.value = 3000 - i
end
checkPosition(asc, info, "100+")
refresh(record(0, true), info)
assert(has(content.Leaderboard.You, "—"))
table.remove(rows)
checkPosition(asc, info, "—")
checkPosition(asc, { boards = { ranked = { rows[1] } }, online = 2 }, "—")
checkPosition(asc, { boards = {} }, "—")
press(content.Cancel)

-- Exercise the texture path independently of the fallback and verify that
-- every crop uses the same image, even across separate controls.
local writes = 0
services.AssetService.CreateEditableImage = function(_, options)
	assert(options.Size == V.new(64, 512))
	return {
		WritePixelsBuffer = function(_, origin, size, pixels)
			writes += 1
			assert(origin == V.zero and size == options.Size and pixels == decoded)
		end,
	}
end
local contentApi = roblox.Content
local function textureTest()
	local env = table.clone(roblox)
	env.Content = {
		fromObject = function()
			return contentApi.none
		end,
	}
	env.script = { Parent = screens }
	env.game = {
		GetService = function(_, key)
			return services[key]
		end,
	}
	env.require = function(id)
		return assert(modules[id], id)
	end
	return luau.load(fs.readFile("src/client/Screens/RankBadge.luau"), { environment = env })()
end
local badge = textureTest()
for i = 1, 8 do
	local root, set = badge.create(layer)
	set(i)
	local image = root.ImageLabel
	assert(image.ResampleMode == roblox.Enum.ResamplerMode.Pixelated)
	assert(image.ImageRectOffset == V.new(0, (i - 1) * 64) and image.ImageRectSize == V.new(64, 64))
end
assert(writes == 1)
print("Board edge states and shared badge atlas passed")
