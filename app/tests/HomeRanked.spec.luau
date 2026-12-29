--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local function signal()
	local callbacks: { [() -> ()]: (...any) -> () } = {}
	local function connect(_: any, callback: (...any) -> ())
		local function disconnect()
			callbacks[disconnect] = nil
		end
		callbacks[disconnect] = callback
		return { Disconnect = disconnect }
	end
	return {
		Connect = connect,
		Once = function(self: any, callback: (...any) -> ())
			local connection
			connection = self:Connect(function(...)
				connection:Disconnect()
				callback(...)
			end)
			return connection
		end,
		fire = function(...: any)
			for disconnect, callback in table.clone(callbacks) do
				if callbacks[disconnect] then
					callback(...)
				end
			end
		end,
		hasListeners = function()
			return next(callbacks) ~= nil
		end,
	}
end

-- Lune provides the GUI instances but needs signal dispatch supplied by the test.
local heartbeat = signal()
local signals: { [any]: { [string]: typeof(heartbeat) } } = {}
local function event(instance: any, name: string)
	local events = signals[instance]
	if not events then
		events = {}
		signals[instance] = events
	end
	events[name] = events[name] or signal()
	return events[name]
end
roblox.implementMethod("Instance", "GetPropertyChangedSignal", event)
roblox.implementProperty("Instance", "Destroying", function(instance)
	return event(instance, "Destroying")
end)
for _, name in { "Activated", "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost", "InputBegan" } do
	roblox.implementProperty("TextButton", name, function(instance)
		return event(instance, name)
	end)
end

local clock = 1
local client: { [string]: any } = {
	Screen = "Screen",
	Ui = "Ui",
	Sounds = "Sounds",
	Skin = "Skin",
	PetMarkers = "PetMarkers",
	RankArt = "RankArt",
	StallArt = "StallArt",
	RewardArt = "RewardArt",
}
local shared = {
	Theme = "Theme",
	RunSettings = "RunSettings",
	Topics = "Topics",
	Scoring = "Scoring",
	Ranked = "Ranked",
	Rewards = "Rewards",
}
local screens = {
	Parent = client,
	Toolbar = "Toolbar",
	RankBadge = "RankBadge",
	RankBoard = "RankBoard",
	SideMenu = "SideMenu",
	Locks = "Locks",
	ModeTab = "ModeTab",
}
client.Mascots = { CrackedEgg = "CrackedEgg" }
local services = {
	ReplicatedStorage = {
		Shared = shared,
		WaitForChild = function()
			return shared
		end,
	},
	UserInputService = {},
	RunService = { Heartbeat = heartbeat, RenderStepped = signal() },
	Workspace = {},
	TextService = {
		GetTextSize = function(_, text: string, size: number)
			return roblox.Vector2.new(#text * size * 0.6, size)
		end,
	},
}
local modules: { [string]: any } =
	{ Sounds = setmetatable({}, {
		__index = function()
			return function() end
		end,
	}) :: any }
modules.CrackedEgg = {
	picture = function(parent: any, name: string)
		local frame = roblox.Instance.new("Frame")
		frame.Name, frame.Parent = name, parent
		return frame
	end,
}
local function load(name: string, path: string, parent: any)
	local env: { [string]: any } = table.clone(roblox)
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
	env.require = function(id: string)
		return assert(modules[id], id)
	end
	modules[name] = luau.load(fs.readFile(path), { debugName = name, environment = env })()
end

for _, name in { "Theme", "Topics", "Scoring", "RunSettings", "Ranked", "Rewards" } do
	load(name, "src/shared/" .. name .. ".luau", shared)
end
for _, name in { "Ui", "Screen", "Skin", "PetMarkers", "RankArt", "StallArt", "RewardArt" } do
	load(name, "src/client/" .. name .. ".luau", client)
end
for _, name in { "Toolbar", "RankBadge", "SideMenu", "RankBoard", "Locks", "ModeTab", "Home" } do
	if name == "RankBoard" then
		-- The badge pictures need the engine.
		modules.RankBadge.create = function(parent)
			local badge = modules.Screen.frame(parent, { Name = "Badge" })
			return badge, function() end
		end
	end
	load(name, "src/client/Screens/" .. name .. ".luau", screens)
	if name == "ModeTab" then
		-- So does drawing in screen pixels.
		modules.ModeTab.create = function()
			return { select = function() end, layout = function() end, say = function() end }
		end
	end
end

-- Lune does not calculate AbsoluteSize for the currency label.
modules.Screen.singleLine = function() end
local gui = roblox.Instance.new("ScreenGui")
local layer = roblox.Instance.new("Frame")
layer.Parent = gui
local safe = modules.Screen.frame(layer, { Name = "SafeContent" })
local phaseLayer = modules.Screen.frame(safe, { Name = "CurrentScreen" })
local selected: string? = nil
local pressed: { string } = {}
local function note(name: string): () -> ()
	return function()
		table.insert(pressed, name)
	end
end
local Duel = require("../src/client/Screens/DuelState")
local state = Duel.new()
local opens = 0
local home
home = modules.Home.create(phaseLayer, {
	solo = note("solo"),
	multiplayer = note("multiplayer"),
	openRankInfo = note("ranks"),
	openRanked = function()
		if Duel.request(state, "open") then
			opens += 1
		end
	end,
	shop = note("shop"),
	top = note("top"),
	invite = note("invite"),
	hatch = note("hatch"),
	mode = function(mode: string)
		selected = mode
	end,
}, gui)
home.selection(nil, false)
local root = home.root
local dock, board, menu =
	root:FindFirstChild("LobbyActions"), root:FindFirstChild("RankedBoard"), root:FindFirstChild("SideMenu")
local daily, classic = dock:FindFirstChild("Daily", true), dock:FindFirstChild("Classic", true)
local ranked, badge = board.Ranked, board.Ranked.RankBadge
assert(not dock:FindFirstChild("Ranked", true), "Ranked has its own board, not a tab")
for _, old in { "Help", "MuteSound", "EnableSound", "LobbyShop", "Stalls", "Leg", "Grass" } do
	assert(not root:FindFirstChild(old, true), old .. " left the lobby")
end

-- Every control on every screen: inside it, apart from the others, big enough to tap.
type Box = { name: string, x: number, y: number, w: number, h: number }
local function boxes(width: number, height: number): { Box }
	local list = {}
	local function add(name: string, item: any, w: number, h: number, pad: { number }?)
		local x = width * item.Position.X.Scale + item.Position.X.Offset - w * item.AnchorPoint.X
		local y = height * item.Position.Y.Scale + item.Position.Y.Offset - h * item.AnchorPoint.Y
		local p = pad or { 0, 0, 0, 0 }
		table.insert(
			list,
			{ name = name, x = x - p[1], y = y - p[2], w = w + p[1] + p[3], h = h + p[2] + p[4] }
		)
	end
	local scale = dock.UIScale.Scale
	-- The painted panel reaches past the controls: a lantern on its left, its rim elsewhere.
	add("panel", dock, 298 * scale, 134 * scale, { 49 * scale, 19 * scale, 23 * scale, 0 })
	add("board", board, board.Size.X.Offset, board.Size.Y.Offset)
	add("squares", menu, menu.Size.X.Offset, menu.Size.Y.Offset)
	add("feathers", root.Balance, root.Balance.Size.X.Offset, root.Balance.Size.Y.Offset)
	add("logo", root.Logo, root.Logo.Size.X.Offset, root.Logo.Size.Y.Offset)
	if root.FriendBoost.Visible then
		local art = root.FriendBoost.Art
		add("boost", root.FriendBoost, art.Size.X.Offset, art.Size.Y.Offset)
		list[#list].y += art.Position.Y.Offset
	end
	return list
end
local views = {
	{ 1920, 1080, 0 },
	{ 1454, 764, 0 },
	{ 1366, 768, 0 },
	{ 1280, 720, 0 },
	{ 1024, 768, 0 },
	{ 1024, 600, 0 },
	{ 932, 430, 47 },
	{ 844, 390, 47 },
	{ 736, 414, 0 },
	{ 667, 375, 0 },
	{ 568, 320, 0 },
	{ 375, 667, 0 },
	{ 390, 844, 0 },
	{ 430, 932, 0 },
	{ 768, 1024, 0 },
	{ 820, 1180, 0 },
}
local INSET = 58
for _, games in { "open", "locked" } do
	home.egg(if games == "locked" then 1 else nil)
	for _, view in views do
		local width, total, notch = view[1] - 2 * view[3], view[2], view[3]
		local height = total - INSET
		safe.Position = roblox.UDim2.fromOffset(0, INSET)
		safe.Size = roblox.UDim2.new(1, 0, 0, height)
		local pad = math.round(4 + 8 * math.clamp(math.min(view[1] / 1024, total / 720), 0.5, 1))
		local center, scale, petX = home.layout(
			width,
			height,
			pad,
			pad,
			pad,
			268, -- Roblox's buttons end at 208, the gear at 260
			roblox.Vector2.new(216, 12),
			roblox.Rect.new(-70, -115, 70, 45)
		)
		local name = `{view[1]}x{total} {games}`
		local all = boxes(width, height)
		for i, a in all do
			assert(a.x >= -4 and a.x + a.w <= width + 4, `{name}: {a.name} leaves the screen ({a.x}, {a.w})`)
			assert(a.y + a.h <= height + 1, `{name}: {a.name} is cut off at the bottom`)
			assert(a.y >= -INSET - 1, `{name}: {a.name} is cut off at the top`)
			for j = i + 1, #all do
				local b = all[j]
				local dx = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
				local dy = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
				-- The logo's art has a clear margin around its painted sign.
				local slack = if a.name == "logo" or b.name == "logo" then 24 else 1
				assert(dx <= slack or dy <= slack, `{name}: {a.name} and {b.name} overlap by {dx} x {dy}`)
			end
		end
		-- Sign, pet and panel share the exact middle; Ranked is on the right edge; the feathers fill the lower left corner.
		assert(petX == 0 and dock.Position.X.Offset == 0 and dock.Position.X.Scale == 0.5, name)
		assert(root.Logo.Position.X.Offset == 0 and root.Logo.Position.X.Scale == 0.5, name)
		local plank, squares, feathers, logo = all[2], all[3], all[4], all[5]
		local gap = width - plank.x - plank.w
		assert(gap >= 7 and gap <= 14, `{name}: Ranked is {gap} px from the edge`)
		assert(
			feathers.x <= 16 and height - feathers.y - feathers.h <= 12,
			name .. ": the feathers left their corner"
		)
		-- Roblox's own buttons and the gear, top left: only the sign's ropes may pass there.
		for _, item in { plank, squares, feathers } do
			assert(item.x > 268 or item.y >= -2, `{name}: {item.name} is under the top row ({item.y})`)
		end
		local painted = logo.y + INSET + logo.h * 0.3
		assert(logo.x >= 260 or painted >= 57, `{name}: the sign is under the gear ({painted})`)
		assert(root.FriendBoost.Visible == (games == "open"), name .. ": the friend boost waits for the egg")
		for _, item in { menu.Shop, menu.Top, root.FriendBoost, ranked } do
			local w = if item == ranked then board.Size.X.Offset else item.Size.X.Offset
			local h = if item == ranked then board.Size.Y.Offset else item.Size.Y.Offset
			assert(w >= 44 and h >= 44, name .. ": a control is too small to tap")
		end
		assert(44 * dock.UIScale.Scale >= 26, `{name}: the panel is too small ({dock.UIScale.Scale})`)
		assert(scale > 0.3, `{name}: the pet has no room ({scale})`)
		-- The pet stands clear of the sign and the panel.
		assert(
			center + INSET - 115 * scale >= logo.y + INSET + logo.h * 0.8,
			name .. ": the pet is under the sign"
		)
		assert(center + 43 * scale <= all[1].y + 1 or height > width, name .. ": the pet is behind the panel")
	end
end
home.egg(nil)

-- Everything still opens what it says, and Ranked cannot be opened twice.
local function tap(button: any)
	clock += 1
	event(button, "Activated").fire()
end
tap(ranked)
tap(ranked)
assert(opens == 1 and state.mode == "Setup" and selected == nil)
assert(Duel.request(state, "close"))
tap(menu.Shop)
tap(menu.Top)
tap(root.FriendBoost)
tap(badge)
tap(dock.BeginAscent)
tap(dock.PlayMultiplayer)
assert(table.concat(pressed, " ") == "shop top invite ranks solo multiplayer", table.concat(pressed, " "))
local active = classic.BackgroundColor3
assert(daily.BackgroundColor3 ~= active)
tap(daily)
assert(selected == "Daily")
home.selection(nil, true)
assert(daily.BackgroundColor3 == active and classic.BackgroundColor3 ~= active)

-- A new player's closed buttons do nothing but say why.
table.clear(pressed)
selected = nil
home.egg(0)
for _, button in { ranked, badge, menu.Shop, daily } do
	tap(button)
end
assert(#pressed == 0 and opens == 1 and selected == nil, "closed buttons opened something")
tap(dock.PlayMultiplayer)
tap(menu.Top)
assert(table.concat(pressed, " ") == "multiplayer top", "friends can be joined and the boards looked at")
home.egg(nil)
tap(ranked)
assert(opens == 2)
assert(Duel.request(state, "queue") and not Duel.request(state, "queue"))
assert(Duel.status(state, { since = 10 }) and state.since == 10)
assert(Duel.request(state, "cancel") and not Duel.request(state, "cancel"))
assert(not Duel.status(state, nil) and not Duel.status(state, { since = 10 }))
assert(Duel.status(state, nil, "cancelled") and state.mode == "Closed")

-- Every rank's wings fit in the room its board keeps at the screen's edge.
local lobbyBoard = modules.RankBoard
for _, plan in { lobbyBoard.FULL, lobbyBoard.SMALL, lobbyBoard.CARD } do
	local long = plan == lobbyBoard.FULL
	local wings = if long then lobbyBoard.WINGS else lobbyBoard.SMALL_WINGS
	for rank = 1, 8 do
		local reach = 0
		for _, r in modules.Skin.art("rank", "forest", plan.w, plan.h, { rank = rank, small = not long }) do
			reach = math.max(reach, r.x + r.w - plan.w)
		end
		assert(reach == wings[rank] and reach <= plan.reach, `rank {rank}: wings reach {reach}`)
	end
end

-- The board's words for every rank.
local words = modules.RankBoard.words
local function record(rp: number, placements: number?)
	return { rp = rp, placements = placements or 3 }
end
local function same(got: { any }, want: { any })
	for i, value in want do
		assert(got[i] == value, `{got[i]} instead of {value}`)
	end
end
same({ words(nil) }, { 1, "UNRANKED", 0, "0 OF 3 PLACEMENTS" })
same({ words(record(150, 1)) }, { 1, "UNRANKED", 1 / 3, "1 OF 3 PLACEMENTS" })
same({ words(record(764)) }, { 4, "GOLD II", 0.64, "64 / 100 TO GOLD III" })
same({ words(record(899)) }, { 4, "GOLD III", 0.99, "99 / 100 TO PLATINUM I" })
same({ words(record(1750)) }, { 7, "MASTER III", 0.5, "50 / 100 TO ASCENDANT" })
same({ words(record(2140)) }, { 8, "ASCENDANT", 1, "2,140 RP" })
print("Lobby layout on 16 screens, locks, Ranked board words, duplicate opens and queue cancellation passed")
