--!strict
-- The TOP 100 boards: saves every player's numbers, reads the best hundred of each board, and marks whoever is first
-- with a crown (the "Crown" attribute on their Player, which every client can see). Tops holds the rules.
--
-- Tops remote, client -> server: "open" (which board is on screen)
-- Server -> client: "board" (board, { season = rows, all = rows, mine = { season, all } })
--   rows: { ids, names, values, pets } side by side, best first

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Ranked = require(Shared.Ranked)
local Remotes = require(Shared.Remotes)
local Tops = require(Shared.Tops)
local DataService = require(script.Parent.DataService)

local PUBLISH_SECONDS = 180 -- a player's numbers are saved this often, and when they leave
local READ_SECONDS = 15 -- one board after the other: all eight take two minutes, well inside Roblox's limits
local ASK_SECONDS = 4 -- how soon the same player gets the boards again

local TopService = {}
local offline = RunService:IsStudio() and not Config.StudioSaves
local saved: { [string]: { Tops.Row } } = {} -- by board .. period, as last read
local seasonOf: { [string]: string } = {} -- the month a season board was read for
local names: { [number]: string } = {}
local sent: { [Player]: { [string]: number } } = {} -- what the stores already hold for a player
local asked: { [Player]: number } = {}

local function month(): string
	return Ranked.seasonKey(os.time())
end

local function budget(kind: string): boolean
	local ok, left = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType((Enum.DataStoreRequestType :: any)[kind])
	end)
	return not ok or left > 0
end

local function ordered(name: string): OrderedDataStore?
	if offline then
		return nil
	end
	local ok, store = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, name)
	return if ok then store else nil
end

-- Saves whatever changed for one player. The numbers are taken at once; the writing may take a moment.
function TopService.publish(player: Player)
	local data, record = DataService.get(player), DataService.tops(player)
	if not data or not record or offline or not DataService.canSave(player) then
		return
	end
	local before = sent[player] or {}
	sent[player] = before
	local key, season, pet = tostring(player.UserId), month(), data.equippedMascot
	local writes = {}
	for _, board in Tops.BOARDS do
		for _, period in Tops.PERIODS do
			local value = Tops.value(record, data.ranked, board, period)
			local name, packed = Tops.store(board, period, season), Tops.pack(value, pet)
			if value > 0 and before[name] ~= packed then
				table.insert(writes, { name = name, packed = packed })
			end
		end
	end
	task.spawn(function()
		for _, write in writes do
			local store = ordered(write.name)
			if store and budget("OrderedWrite") then
				local ok = pcall(function()
					store:SetAsync(key, write.packed)
				end)
				if ok then
					before[write.name] = write.packed
				end
			end
		end
	end)
end

local function learnNames(ids: { number })
	local unknown = {}
	for _, id in ids do
		if not names[id] then
			table.insert(unknown, id)
		end
	end
	if #unknown == 0 then
		return
	end
	local ok, list = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(unknown)
	end)
	if ok then
		for _, info in list do
			names[info.Id] = info.Username
		end
	end
end

local function read(board: string, period: string)
	local season = month()
	local store = ordered(Tops.store(board, period, season))
	if not store then
		return
	end
	while not budget("OrderedList") do
		task.wait(2)
	end
	local ok, entries = pcall(function()
		return (store:GetSortedAsync(false, Tops.SIZE) :: DataStorePages):GetCurrentPage()
	end)
	if not ok then
		return
	end
	local ids, rows = {}, {}
	for _, entry in entries do
		local id = tonumber(entry.key)
		if id then
			table.insert(ids, id)
			local value, pet = Tops.unpack(entry.value)
			table.insert(rows, { userId = id, name = "", value = value, pet = pet })
		end
	end
	learnNames(ids)
	for _, row in rows do
		row.name = names[row.userId] or "Climber"
	end
	saved[board .. period], seasonOf[board .. period] = rows, season
end

-- Studio only (Config.StudioTops): made-up players, so the boards can be looked at without any saves.
local function pretend()
	if not offline or Config.StudioTops == "" then
		return
	end
	local first =
		"LunaClimbs GoldenGus PipSkips Miloverse JunoSky CloudNoah SunnyBee Tofu RocketRae MapleFox Kumo StarryIvy Otto PixelPenny Nori MossyMax Bubbles CometCleo Waffle Echo Dune KiteKid Pebble Biscuit Ozzy"
	local list = first:split(" ")
	local peak = {
		rank = { 2874, 3942 },
		time = { 214 * 60, 1486 * 60 },
		["true"] = { 386, 2214 },
		robux = { 12400, 61300 },
	}
	local scale = if Config.StudioTops == "first" then 0 else 1
	for b, board in Tops.BOARDS do
		for p, period in Tops.PERIODS do
			local rows = {}
			for i = 1, if scale == 0 then 0 else Tops.SIZE do
				local at = i * 7 + b * 13 + p * 5
				table.insert(rows, {
					userId = -i,
					name = list[at % #list + 1] .. (if i > #list then tostring(at % 90 + 10) else ""),
					value = math.floor(peak[board][p] / (1 + (i - 1) * 0.21)) + Tops.SIZE - i,
					pet = Tops.PETS[(i * 11 + b * 17 + p * 3) % #Tops.PETS + 1],
				})
			end
			saved[board .. period], seasonOf[board .. period] = rows, month()
		end
	end
end

local function rows(board: string, period: string): { Tops.Row }
	local live = {}
	for _, player in Players:GetPlayers() do
		local data, record = DataService.get(player), DataService.tops(player)
		if data and record then
			table.insert(live, {
				userId = player.UserId,
				name = player.Name,
				value = Tops.value(record, data.ranked, board, period),
				pet = data.equippedMascot,
			})
		end
	end
	local id = board .. period
	-- After midnight on the 1st the old month's rows no longer count.
	local old = if period == "all" or seasonOf[id] == month() then saved[id] else nil
	return Tops.merge(old or {}, live)
end

-- The first of every board wears its crown: this month's come before the ones since the start.
local function crown()
	local worn: { [number]: string } = {}
	for _, period in Tops.PERIODS do
		for _, board in Tops.BOARDS do
			-- Nobody is first before the board has been read.
			if offline or saved[board .. period] then
				local best = rows(board, period)[1]
				if best and not worn[best.userId] then
					worn[best.userId] = board
				end
			end
		end
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Crown") ~= worn[player.UserId] then
			player:SetAttribute("Crown", worn[player.UserId])
		end
	end
end

local function send(player: Player, board: string)
	local data, record = DataService.get(player), DataService.tops(player)
	if not data or not record then
		return
	end
	local message: { [string]: any } = { mine = {} }
	for _, period in Tops.PERIODS do
		local ids, who, values, pets = {}, {}, {}, {}
		for i, row in rows(board, period) do
			ids[i], who[i], values[i], pets[i] = row.userId, row.name, row.value, row.pet
		end
		message[period] = { ids = ids, names = who, values = values, pets = pets }
		message.mine[period] = Tops.value(record, data.ranked, board, period)
	end
	Remotes.Tops:FireClient(player, "board", board, message)
end

function TopService.request(player: Player, action: any, first: any)
	if action ~= "open" or os.clock() - (asked[player] or -math.huge) < ASK_SECONDS then
		return
	end
	asked[player] = os.clock()
	if table.find(Tops.BOARDS, first) then
		send(player, first)
	end
	for _, board in Tops.BOARDS do
		if board ~= first then
			send(player, board)
		end
	end
end

function TopService.playerRemoving(player: Player)
	TopService.publish(player)
	sent[player], asked[player] = nil, nil
end

function TopService.start()
	pretend()
	task.spawn(function()
		while true do
			task.wait(5)
			crown()
		end
	end)
	if offline then
		return
	end
	task.spawn(function()
		local first = true
		while true do
			for _, period in Tops.PERIODS do
				for _, board in Tops.BOARDS do
					read(board, period)
					task.wait(if first then 0.5 else READ_SECONDS)
				end
			end
			first = false
		end
	end)
	task.spawn(function()
		while true do
			-- Everyone within the interval, spread out.
			local list = Players:GetPlayers()
			for _, player in list do
				TopService.publish(player)
				task.wait(PUBLISH_SECONDS / #list)
			end
			if #list == 0 then
				task.wait(5)
			end
		end
	end)
end

return TopService
