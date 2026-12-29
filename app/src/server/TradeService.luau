--!strict
-- The market: who can be asked for a trade, the trade table, and its two steps (READY, then CONFIRM). Everything is
-- decided here; a client only says what it would like. DataService.trade moves the pets.
--
-- Trade remote, client -> server:
--   "open" | "close" (the market window) · "ask" | "unask" | "accept" | "decline" (user id)
--   "add" | "remove" (pet id) · "ready" | "confirm" (version) · "unready" | "change" | "leave"
-- Server -> client:
--   "asks" (how many players are asking) · "market" (view) · "table" (view, or nil when it closes) ·
--   "closed" (why, for a table that ended without a trade) · "done" ({ got, gave, name })

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Ranked = require(Shared.Ranked)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)

type Side = { player: Player, give: { string }, ready: boolean, confirmed: boolean }
type Table = {
	sides: { Side },
	stage: "open" | "check" | "trading",
	version: number, -- every change makes a new one; READY and CONFIRM only count for the one the player saw
	confirmAt: number,
	touched: number,
}

local TradeService = {}
local tables: { [Player]: Table } = {}
local visitors: { [Player]: string } = {} -- market windows that are open, with the last view each was sent
local asking: { [Player]: { to: Player, ends: number } } = {} -- one request at a time
local refused: { [Player]: { [Player]: number } } = {}
local asks: { [Player]: number } = {} -- the last count each player was sent
local allowed: { [Player]: boolean } = {} -- Roblox's own rule for this account; nil until it has answered
local checking: { [Player]: boolean } = {}
local busy: (Player) -> boolean = function(_player: Player)
	return false
end
local offline = RunService:IsStudio() and not Config.StudioSaves

-- Some places do not allow trading items that were bought. Unknown counts as no.
local function checkPolicy(player: Player)
	if allowed[player] ~= nil or checking[player] then
		return
	end
	if offline then
		allowed[player] = true
		return
	end
	checking[player] = true
	for attempt = 1, 3 do
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if player.Parent ~= Players then
			break
		end
		if ok and type(info) == "table" then
			allowed[player] = info.IsPaidItemTradingAllowed == true
			break
		end
		task.wait(2 * attempt)
	end
	checking[player] = nil
end

-- Why this player cannot trade at the moment: "egg", "account", "wait" or "busy". nil when they can.
local function blocked(player: Player): string?
	local data = DataService.get(player)
	if not data or allowed[player] == nil then
		return "wait"
	elseif not DataService.hatched(player) then
		return "egg"
	elseif not allowed[player] then
		return "account"
	elseif data.pendingTrade then
		return "wait"
	elseif busy(player) then
		return "busy"
	end
	return nil
end

local function askedBy(from: Player, to: Player): boolean
	local ask = asking[from]
	return ask ~= nil and ask.to == to and ask.ends > os.clock()
end

local function mayAsk(from: Player, to: Player): boolean
	local no = refused[to] and refused[to][from]
	return not no or no <= os.clock()
end

local function badge(data: DataService.Data): number
	local r = data.ranked
	return if r.placements < Ranked.PLACEMENTS then 1 else Ranked.tierIndex(r.rp) + 1
end

local function countAsks(player: Player): number
	local count = 0
	if not tables[player] then
		for from in asking do
			if askedBy(from, player) then
				count += 1
			end
		end
	end
	return count
end

local function marketView(player: Player): any
	local rows = {}
	for _, other in Players:GetPlayers() do
		local data = DataService.get(other)
		if other ~= player and data then
			local why = blocked(other)
			local state = if askedBy(other, player)
				then "asks"
				elseif askedBy(player, other) then "asked"
				elseif tables[other] then "trading"
				elseif why == "busy" then "playing"
				elseif why or not data.settings.tradeRequests then "off"
				elseif not mayAsk(player, other) then "later"
				else "free"
			table.insert(rows, {
				userId = other.UserId,
				name = other.DisplayName,
				pet = DataService.pet(data),
				badge = badge(data),
				pets = #data.ownedMascots,
				state = state,
			})
		end
	end
	table.sort(rows, function(a, b)
		if (a.state == "asks") ~= (b.state == "asks") then
			return a.state == "asks"
		end
		local x, y = string.lower(a.name), string.lower(b.name)
		return if x == y then a.userId < b.userId else x < y
	end)
	return { rows = rows, blocked = blocked(player) }
end

-- Sends what changed: the open market windows, and the number on the stall for everyone.
local function refresh()
	for player, last in visitors do
		if not tables[player] then
			local view = marketView(player)
			local text = HttpService:JSONEncode(view)
			if text ~= last then
				visitors[player] = text
				Remotes.Trade:FireClient(player, "market", view)
			end
		end
	end
	for _, player in Players:GetPlayers() do
		local count = countAsks(player)
		if (asks[player] or 0) ~= count then
			asks[player] = count
			Remotes.Trade:FireClient(player, "asks", count)
		end
	end
end

local function sides(t: Table, player: Player): (Side, Side)
	if t.sides[1].player == player then
		return t.sides[1], t.sides[2]
	end
	return t.sides[2], t.sides[1]
end

local function show(t: Table)
	for _, side in t.sides do
		local me, them = sides(t, side.player)
		local mine, theirs = DataService.get(me.player), DataService.get(them.player)
		if mine and theirs then
			-- Pets the other player already has cannot be given to them.
			local taken = {}
			for _, id in mine.ownedMascots do
				if table.find(theirs.ownedMascots, id) then
					table.insert(taken, id)
				end
			end
			Remotes.Trade:FireClient(me.player, "table", {
				kept = mine.keptMascots,
				stage = t.stage,
				version = t.version,
				confirmAt = t.confirmAt,
				taken = taken,
				you = {
					badge = badge(mine),
					give = me.give,
					ready = me.ready,
					confirmed = me.confirmed,
				},
				them = {
					name = them.player.DisplayName,
					userId = them.player.UserId,
					badge = badge(theirs),
					give = them.give,
					ready = them.ready,
					confirmed = them.confirmed,
				},
			})
		end
	end
end

-- Closes a table. why: said to both players, or to everyone but the one who left.
local function close(t: Table, why: string, leaver: Player?)
	for _, side in t.sides do
		tables[side.player] = nil
		if visitors[side.player] then
			visitors[side.player] = ""
		end
		Remotes.Trade:FireClient(side.player, "table", nil)
		if side.player ~= leaver then
			Remotes.Trade:FireClient(side.player, "closed", why)
		end
	end
	refresh()
end

local function open(a: Player, b: Player)
	asking[a], asking[b] = nil, nil
	local t: Table = {
		sides = {
			{ player = a, give = {}, ready = false, confirmed = false },
			{ player = b, give = {}, ready = false, confirmed = false },
		},
		stage = "open",
		version = 1,
		confirmAt = 0,
		touched = os.clock(),
	}
	tables[a], tables[b] = t, t
	show(t)
	refresh()
end

-- Any change takes both players back to choosing.
local function changed(t: Table)
	t.version += 1
	t.stage = "open"
	for _, side in t.sides do
		side.ready, side.confirmed = false, false
	end
	show(t)
end

-- Whether this player can put the pet on the table.
local function canGive(player: Player, other: Player, id: any): boolean
	local mine, theirs = DataService.get(player), DataService.get(other)
	return mine ~= nil
		and theirs ~= nil
		and type(id) == "string"
		and Catalog.tradable(id)
		and not table.find(mine.keptMascots, id)
		and table.find(mine.ownedMascots, id) ~= nil
		and table.find(theirs.ownedMascots, id) == nil
end

local function stillGood(t: Table): boolean
	for _, side in t.sides do
		local _, them = sides(t, side.player)
		if side.player.Parent ~= Players or blocked(side.player) or #side.give > Config.TradePets then
			return false
		end
		for i, id in side.give do
			if not canGive(side.player, them.player, id) or table.find(side.give, id) ~= i then
				return false
			end
		end
	end
	return #t.sides[1].give + #t.sides[2].give > 0
end

local function commit(t: Table)
	if not stillGood(t) then
		close(t, "THE TRADE DIDN'T GO THROUGH. NOTHING CHANGED.")
		return
	end
	t.stage = "trading"
	show(t)
	local a, b = t.sides[1], t.sides[2]
	local result = DataService.trade(a.player, b.player, a.give, b.give)
	if result ~= "done" then
		close(
			t,
			if result == "later"
				then "YOUR TRADE IS STILL BEING SAVED. YOUR PETS WILL UPDATE SOON."
				else "THE TRADE DIDN'T GO THROUGH. NOTHING CHANGED."
		)
		return
	end
	for _, side in t.sides do
		local me, them = sides(t, side.player)
		tables[me.player] = nil
		if visitors[me.player] then
			visitors[me.player] = ""
		end
		Remotes.Trade:FireClient(
			me.player,
			"done",
			{ got = them.give, gave = me.give, name = them.player.DisplayName }
		)
	end
	refresh()
end

local market: { [string]: (Player, any) -> () } = {}

function market.open(player: Player)
	visitors[player] = ""
	task.spawn(checkPolicy, player)
	local t = tables[player]
	if t then
		show(t)
	end
end

function market.close(player: Player)
	visitors[player] = nil
	asking[player] = nil
end

local function find(userId: any, player: Player): Player?
	local other = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	return if other ~= player then other else nil
end

function market.ask(player: Player, userId: any)
	local other = find(userId, player)
	local data = other and DataService.get(other)
	if not other or not data or blocked(player) or blocked(other) or tables[other] then
		return
	end
	if askedBy(other, player) then
		open(other, player)
	elseif data.settings.tradeRequests and mayAsk(player, other) then
		asking[player] = { to = other, ends = os.clock() + Config.TradeAskSeconds }
	end
end

function market.unask(player: Player)
	asking[player] = nil
end

function market.accept(player: Player, userId: any)
	local other = find(userId, player)
	if
		other
		and askedBy(other, player)
		and not tables[other]
		and not blocked(player)
		and not blocked(other)
	then
		open(other, player)
	end
end

function market.decline(player: Player, userId: any)
	local other = find(userId, player)
	if other and askedBy(other, player) then
		asking[other] = nil
		refused[player] = refused[player] or {}
		refused[player][other] = os.clock() + Config.TradeAgainSeconds
	end
end

local seat: { [string]: (Table, Side, Side, any) -> () } = {}

function seat.add(t: Table, me: Side, them: Side, id: any)
	if
		t.stage == "open"
		and #me.give < Config.TradePets
		and canGive(me.player, them.player, id)
		and not table.find(me.give, id)
	then
		table.insert(me.give, id)
		changed(t)
	end
end

function seat.remove(t: Table, me: Side, _them: Side, id: any)
	local index = table.find(me.give, id)
	if t.stage == "open" and index then
		table.remove(me.give, index)
		changed(t)
	end
end

function seat.ready(t: Table, me: Side, them: Side, version: any)
	if t.stage ~= "open" or version ~= t.version or #me.give + #them.give == 0 then
		return
	end
	me.ready = true
	if them.ready then
		t.stage = "check"
		t.confirmAt = workspace:GetServerTimeNow() + Config.TradeConfirmSeconds
	end
	show(t)
end

function seat.unready(t: Table, me: Side)
	if t.stage == "open" and me.ready then
		me.ready = false
		show(t)
	end
end

function seat.change(t: Table)
	if t.stage == "check" then
		changed(t)
	end
end

function seat.confirm(t: Table, me: Side, them: Side, version: any)
	if t.stage ~= "check" or version ~= t.version or workspace:GetServerTimeNow() < t.confirmAt then
		return
	end
	me.confirmed = true
	if them.confirmed then
		commit(t)
	else
		show(t)
	end
end

function seat.leave(t: Table, me: Side)
	if t.stage ~= "trading" then
		close(t, string.upper(me.player.DisplayName) .. " LEFT THE TRADE.", me.player)
	end
end

function TradeService.request(player: Player, action: any, value: any)
	if type(action) ~= "string" then
		return
	end
	local t = tables[player]
	if t and seat[action] then
		t.touched = os.clock()
		local me, them = sides(t, player)
		seat[action](t, me, them, value)
	elseif market[action] and (not t or action == "open" or action == "close") then
		market[action](player, value)
		refresh()
	end
end

function TradeService.playerRemoving(player: Player)
	local t = tables[player]
	-- A trade already being saved finishes without them.
	if t and t.stage ~= "trading" then
		close(t, string.upper(player.DisplayName) .. " LEFT THE GAME.", player)
	end
	tables[player], visitors[player], asking[player] = nil, nil, nil
	refused[player], asks[player], allowed[player] = nil, nil, nil
	for from, ask in asking do
		if ask.to == player then
			asking[from] = nil
		end
	end
	for _, list in refused do
		list[player] = nil
	end
end

-- Half a second is often enough for the window, and quick enough to close a table when someone starts a climb.
function TradeService.step()
	for from, ask in asking do
		if ask.ends <= os.clock() or blocked(from) or blocked(ask.to) then
			asking[from] = nil
		end
	end
	for _, t in table.clone(tables) do
		if t.stage ~= "trading" and tables[t.sides[1].player] == t then
			if blocked(t.sides[1].player) or blocked(t.sides[2].player) then
				close(t, "THE TRADE WAS CLOSED. NOTHING CHANGED.")
			elseif os.clock() - t.touched > Config.TradeIdleSeconds then
				close(t, "THE TRADE RAN OUT OF TIME.")
			end
		end
	end
	refresh()
end

function TradeService.start(isBusy: (Player) -> boolean)
	busy = isBusy
	Players.PlayerAdded:Connect(checkPolicy)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPolicy, player)
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			TradeService.step()
		end
	end)
end

return TradeService
