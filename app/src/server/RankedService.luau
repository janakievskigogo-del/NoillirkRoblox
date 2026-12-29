--!strict
-- Noillirk Ranked 1v1: skill-based queue, server-authoritative RP results, forfeits and the global
-- TOP ALTITUDES / RANKED TOP 100 boards. RoundService plays the match itself.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Ranked = require(Shared.Ranked)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)

type Entry = { since: number, rp: number }
export type Row = { userId: number, name: string, value: number }

local RankedService = {}
local queue: { [Player]: Entry } = {}
local names: { [number]: string } = {}
local boards: { altitude: { Row }, ranked: { Row } } = { altitude = {}, ranked = {} }
local lastPublish: { [Player]: number } = {}
local offline = RunService:IsStudio() and not Config.StudioSaves
local WIN_FEATHERS = 150

local function serverTime(): number
	return workspace:GetServerTimeNow()
end

local function status(player: Player, reason: string?)
	local entry = queue[player]
	Remotes.Ranked:FireClient(player, "queue", if entry then { since = entry.since } else nil, reason)
end

-- Ranked boards only exist when DataStores do; Studio without saves uses the live server players.
local function ordered(name: string): OrderedDataStore?
	if offline then
		return nil
	end
	local ok, store = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, name)
	return if ok then store else nil
end

local function rankedStoreName(): string
	return "NoillirkRP_" .. Ranked.seasonKey(os.time())
end

-- Publishes a player's best altitude and season RP, at most once a minute per player.
function RankedService.publish(player: Player, force: boolean?)
	local data = DataService.get(player)
	if not data or (not force and os.clock() - (lastPublish[player] or -math.huge) < 60) then
		return
	end
	lastPublish[player] = os.clock()
	names[player.UserId] = player.Name
	local altitude, rp, key = data.bestAltitude, data.ranked.rp, tostring(player.UserId)
	task.spawn(function()
		local altitudeStore, rankedStore = ordered("NoillirkBestAltitude_v1"), ordered(rankedStoreName())
		if altitudeStore then
			pcall(altitudeStore.SetAsync, altitudeStore, key, altitude)
		end
		if rankedStore and data.ranked.matches > 0 then
			pcall(rankedStore.SetAsync, rankedStore, key, rp)
		end
	end)
end

local function readTop(store: OrderedDataStore?): { Row }
	local rows: { Row } = {}
	if not store then
		return rows
	end
	local ok, pages = pcall(store.GetSortedAsync, store, false, 100)
	if not ok then
		return rows
	end
	for _, item in (pages :: DataStorePages):GetCurrentPage() do
		local userId = tonumber(item.key)
		if userId then
			if not names[userId] then
				local found, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
				names[userId] = if found then name else "Climber"
			end
			table.insert(rows, { userId = userId, name = names[userId], value = item.value })
		end
	end
	return rows
end

-- Global rows merged with everyone on this server (fresh values win), best first, top 100.
local function merged(rows: { Row }, value: (any) -> number?): { Row }
	local byId: { [number]: Row } = {}
	for _, row in rows do
		byId[row.userId] = row
	end
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		local live = if data then value(data) else nil
		if live then
			byId[player.UserId] = { userId = player.UserId, name = player.Name, value = live }
		end
	end
	local list: { Row } = {}
	for _, row in byId do
		if row.value > 0 then
			table.insert(list, row)
		end
	end
	table.sort(list, function(a, b)
		return if a.value == b.value then a.userId < b.userId else a.value > b.value
	end)
	while #list > 100 do
		table.remove(list)
	end
	return list
end

function RankedService.leaderboards(): { altitude: { Row }, ranked: { Row } }
	return {
		altitude = merged(boards.altitude, function(data)
			return data.bestAltitude
		end),
		ranked = merged(boards.ranked, function(data)
			return if data.ranked.matches > 0 then data.ranked.rp else nil
		end),
	}
end

-- Applies a finished match to one player. result: "win" | "loss" | "draw".
function RankedService.settle(player: Player, opponentRp: number, result: string): { [string]: any }?
	local data = DataService.get(player)
	if not data then
		return nil
	end
	DataService.rollSeason(player)
	local record = data.ranked
	local before = record.rp
	local placement = record.placements < Ranked.PLACEMENTS
	local change, promoted, shieldUsed =
		Ranked.apply(record, Ranked.delta(before, opponentRp, result, placement), result == "win")
	local feathers = if result == "win" then DataService.addFeathers(player, WIN_FEATHERS) else 0
	RankedService.publish(player, true)
	return {
		result = result,
		before = before,
		rp = record.rp,
		delta = change,
		promoted = promoted,
		shieldUsed = shieldUsed,
		placement = placement,
		placementsLeft = Ranked.PLACEMENTS - record.placements,
		feathers = feathers,
		label = Ranked.label(record.rp),
	}
end

-- Leaving or disconnecting mid-match: a -25 RP loss, applied before the profile closes.
function RankedService.forfeit(player: Player): { [string]: any }?
	local data = DataService.get(player)
	if not data then
		return nil
	end
	local before = data.ranked.rp
	local change = Ranked.apply(data.ranked, -Ranked.FORFEIT_RP, false)
	RankedService.publish(player, true)
	task.defer(DataService.save, player)
	return { result = "forfeit", before = before, rp = data.ranked.rp, delta = change }
end

function RankedService.cancel(player: Player)
	if queue[player] then
		queue[player] = nil
		status(player, "cancelled")
	end
end

function RankedService.sync(player: Player)
	if queue[player] then
		status(player)
	end
end

function RankedService.inQueue(player: Player): boolean
	return queue[player] ~= nil
end

local busy: (Player) -> boolean = function(_player: Player)
	return false
end
local startMatch: (Player, Player) -> () = function(_a: Player, _b: Player) end

function RankedService.request(player: Player, action: any)
	if action == "ack" then
		DataService.ackSeasonClaim(player)
	elseif action == "cancel" then
		if queue[player] then
			RankedService.cancel(player)
		elseif not busy(player) then
			status(player, "cancelled")
		end
	elseif action == "status" then
		status(player, if busy(player) then "paired" else "idle")
	elseif action == "queue" then
		local data = DataService.get(player)
		if not data then
			status(player, "loading")
			Remotes.Notice:FireClient(player, "Your profile is still loading. Try again in a moment.")
		elseif not DataService.hatched(player) then
			status(player, "busy")
			Remotes.Notice:FireClient(player, "Hatch your egg to open Ranked.")
		elseif busy(player) then
			status(player, "busy")
		else
			if not queue[player] then
				queue[player] = { since = serverTime(), rp = data.ranked.rp }
			end
			status(player)
		end
	end
end

-- Pairs the longest-waiting players first with the closest RP inside either player's window.
-- shortcut: matches players on this server only; cross-server pairing needs a MemoryStore queue plus
-- reserved-server teleports. Upgrade once the game runs more than one server.
local function pairUp()
	local list: { Player } = {}
	for player in queue do
		if player.Parent ~= Players or busy(player) or not DataService.get(player) then
			queue[player] = nil
			if player.Parent == Players then
				status(player, "busy")
			end
		else
			table.insert(list, player)
		end
	end
	table.sort(list, function(a, b)
		return queue[a].since < queue[b].since
	end)
	local time = serverTime()
	local taken: { [Player]: boolean } = {}
	for _, a in list do
		if taken[a] then
			continue
		end
		local best: Player? = nil
		local bestGap = math.huge
		for _, b in list do
			if b ~= a and not taken[b] then
				local gap = math.abs(queue[a].rp - queue[b].rp)
				local window =
					math.max(Ranked.window(time - queue[a].since), Ranked.window(time - queue[b].since))
				if gap <= window and gap < bestGap then
					best, bestGap = b, gap
				end
			end
		end
		if best then
			taken[a], taken[best] = true, true
			queue[a], queue[best] = nil, nil
			status(a, "paired")
			status(best, "paired")
			startMatch(a, best)
		end
	end
end

function RankedService.start(isBusy: (Player) -> boolean, onMatch: (Player, Player) -> ())
	busy, startMatch = isBusy, onMatch
	Players.PlayerRemoving:Connect(function(player)
		queue[player] = nil
		lastPublish[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			pairUp()
		end
	end)
	task.spawn(function()
		while true do
			local altitude, ranked =
				readTop(ordered("NoillirkBestAltitude_v1")), readTop(ordered(rankedStoreName()))
			boards = { altitude = altitude, ranked = ranked }
			task.wait(60)
		end
	end)
end

return RankedService
