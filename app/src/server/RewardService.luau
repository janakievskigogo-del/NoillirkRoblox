--!strict
-- Pays the Rewards window: playtime, daily and group prizes, and counts the friends in the server for the Feather
-- boost. A client only says which prize it would like.
--
-- Rewards remote, client -> server: "play" (index) | "plays" (all that are ready) | "day" | "group" | "look"
-- Server -> client: "paid" ({ { key, feathers, hints, skips, double, pet } })  key: "p1".."p12", "day" or "group"

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Rewards = require(Shared.Rewards)
local DataService = require(script.Parent.DataService)

type Paid = {
	key: string,
	feathers: number?,
	hints: number?,
	skips: number?,
	double: number?,
	pet: string?,
}

local RewardService = {}
local random = Random.new()
local checking: { [Player]: boolean } = {} -- a group check is on its way

-- A pet the egg may hold: one this player could buy and does not have.
local function hatch(data: DataService.Data): string?
	local pool, total = {}, 0
	for _, mascot in Config.Mascots do
		local weight = Rewards.EGG[mascot.rarity]
		if
			weight
			and mascot.price > 0
			and Catalog.purchasable(mascot)
			and not table.find(data.ownedMascots, mascot.id)
		then
			pool[mascot.rarity] = pool[mascot.rarity] or {}
			table.insert(pool[mascot.rarity], mascot.id)
		end
	end
	for rarity in pool do
		total += Rewards.EGG[rarity]
	end
	local roll = random:NextNumber() * total
	for rarity, pets in pool do
		roll -= Rewards.EGG[rarity]
		if roll < 0 then
			return pets[random:NextInteger(1, #pets)]
		end
	end
	return nil
end

local function pay(player: Player, data: DataService.Data, key: string, prize: Rewards.Prize): Paid
	local paid: Paid = { key = key, hints = prize.hints, skips = prize.skips, double = prize.double }
	local feathers = prize.feathers or 0
	if prize.egg then
		paid.pet = hatch(data)
		if paid.pet then
			DataService.keepMascot(data, paid.pet)
		else
			feathers *= 2 -- every pet it could hold is already here
		end
	end
	if feathers > 0 then
		paid.feathers = DataService.gift(player, feathers)
	end
	data.tokens.HintPeek += prize.hints or 0
	data.tokens.SkipPrompt += prize.skips or 0
	data.rewards.double += prize.double or 0
	return paid
end

local function finish(player: Player, list: { Paid })
	DataService.sendProfile(player)
	if #list > 0 then
		Remotes.Rewards:FireClient(player, "paid", list)
	end
end

local actions: { [string]: (Player, DataService.Data, Rewards.Record, any) -> () } = {}

function actions.look(player: Player)
	DataService.sendProfile(player)
end

local function takePlay(player: Player, data: DataService.Data, record: Rewards.Record, index: number): Paid?
	if not Rewards.playReady(record.taken, record.seconds, index) then
		return nil
	end
	table.insert(record.taken, index)
	return pay(player, data, "p" .. index, Rewards.PLAY[index].prize)
end

function actions.play(player: Player, data: DataService.Data, record: Rewards.Record, index: any)
	if type(index) == "number" and Rewards.PLAY[index] then
		finish(player, { takePlay(player, data, record, index) } :: { Paid })
	end
end

function actions.plays(player: Player, data: DataService.Data, record: Rewards.Record)
	local list = {}
	for index in Rewards.PLAY do
		local paid = takePlay(player, data, record, index)
		if paid then
			table.insert(list, paid)
		end
	end
	finish(player, list)
end

function actions.day(player: Player, data: DataService.Data, record: Rewards.Record)
	local now = os.time()
	local day, ready = Rewards.gift(record, now)
	if not ready then
		DataService.sendProfile(player)
		return
	end
	record.gifts += 1
	record.giftDay = Rewards.today(now)
	finish(player, { pay(player, data, "day", Rewards.DAYS[day]) })
	task.defer(DataService.save, player)
end

function actions.group(player: Player, _data: DataService.Data, record: Rewards.Record)
	if Config.GroupId == 0 or record.group or checking[player] then
		return
	end
	checking[player] = true
	local ok, answer = pcall(function()
		return GroupService:GetRolesInGroupAsync(player.UserId, Config.GroupId)
	end)
	checking[player] = nil
	-- The check took a moment: the player may have left.
	local data, current = DataService.get(player), DataService.rewards(player)
	if not data or not current or current.group or player.Parent ~= Players then
		return
	end
	if not ok or type(answer) ~= "table" or answer.IsMember ~= true then
		-- Roblox remembers a "no" for a while.
		Remotes.Notice:FireClient(player, "We can't see you in the group yet. Try again in a minute.")
		return
	end
	current.group = true
	finish(player, { pay(player, data, "group", Rewards.GROUP) })
	task.defer(DataService.save, player)
end

function RewardService.request(player: Player, action: any, value: any)
	local data, record = DataService.get(player), DataService.rewards(player)
	local run = if type(action) == "string" then actions[action] else nil
	if data and record and run then
		run(player, data, record, value)
	end
end

local friends: { [Player]: { [Player]: boolean } } = {}
local function count(player: Player)
	local number = 0
	for _ in friends[player] do
		number += 1
	end
	DataService.setFriends(player, number)
end

local function meet(player: Player)
	friends[player] = friends[player] or {}
	for _, other in Players:GetPlayers() do
		if other == player or not friends[other] then
			continue
		end
		local ok, yes = pcall(function()
			return player:IsFriendsWithAsync(other.UserId)
		end)
		if ok and yes and friends[player] and friends[other] then
			friends[player][other], friends[other][player] = true, true
			count(player)
			count(other)
		end
	end
end

function RewardService.playerRemoving(player: Player)
	friends[player], checking[player] = nil, nil
	for other, list in friends do
		if list[player] then
			list[player] = nil
			count(other)
		end
	end
end

function RewardService.start()
	Players.PlayerAdded:Connect(meet)
	for _, player in Players:GetPlayers() do
		task.spawn(meet, player)
	end
end

return RewardService
