--!strict
-- Noillirk server bootstrap: wires remotes (behind a per-player rate limit) to the services.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local DataService = require(script.DataService)
local RoundService = require(script.RoundService)
local ShopService = require(script.ShopService)
local MonetizationService = require(script.MonetizationService)
local EmoteService = require(script.EmoteService)
local RankedService = require(script.RankedService)
local TradeService = require(script.TradeService)
local RewardService = require(script.RewardService)
local TopService = require(script.TopService)

-- Token bucket per player shared by every client -> server remote, except Leave, Trade, Rewards and Tops,
-- which have their own so spamming guesses or settings can never block a player from exiting a run or a trade.
type Bucket = { tokens: number, at: number }
local buckets: { [Player]: Bucket } = {}
local leaveBuckets: { [Player]: Bucket } = {}
local tradeBuckets: { [Player]: Bucket } = {}
local rewardBuckets: { [Player]: Bucket } = {}
local topBuckets: { [Player]: Bucket } = {}
local function allow(player: Player, pool: { [Player]: Bucket }?): boolean
	local store = pool or buckets
	local t = os.clock()
	local b: Bucket = store[player] or { tokens = Config.RateBurst, at = t }
	b.tokens = math.min(Config.RateBurst, b.tokens + (t - b.at) * Config.RateBurst / Config.RateWindow)
	b.at = t
	store[player] = b
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end
Players.PlayerRemoving:Connect(function(player)
	buckets[player] = nil
	leaveBuckets[player] = nil
	tradeBuckets[player] = nil
	rewardBuckets[player] = nil
	topBuckets[player] = nil
end)

local function on(name: string, handler: (Player, ...any) -> ())
	local pool = if name == "Leave"
		then leaveBuckets
		elseif name == "Trade" then tradeBuckets
		elseif name == "Rewards" then rewardBuckets
		elseif name == "Tops" then topBuckets
		else nil
	Remotes[name].OnServerEvent:Connect(function(player, ...)
		if allow(player, pool) then
			handler(player, ...)
		end
	end)
end

local redeem = Instance.new("RemoteEvent")
redeem.Name = "Redeem"
Remotes.Redeem = redeem

on("Join", RoundService.join)
on("JoinCode", RoundService.joinCode)
on("JoinRoom", RoundService.joinRoom)
on("Leave", RoundService.leave)
on("Sync", RoundService.sync)
on("Settings", DataService.setSetting)
on("Next", RoundService.next)
on("Finish", RoundService.finish)
on("Report", RoundService.report)
on("Submit", RoundService.submit)
on("Pass", RoundService.pass)
on("Buy", ShopService.buy)
on("Equip", ShopService.equip)
on("Emote", EmoteService.play)
on("Product", MonetizationService.request)
on("Redeem", RoundService.redeem)
on("Ranked", RankedService.request)
on("Hatch", DataService.hatch)
on("Trade", TradeService.request)
on("Rewards", RewardService.request)
on("Tops", TopService.request)
redeem.Parent = Remotes.Product.Parent

RoundService.start()
RankedService.start(RoundService.busy, RoundService.startRanked)
DataService.onLoad = RoundService.refreshHome
DataService.onRemoving = function(player)
	TradeService.playerRemoving(player)
	RewardService.playerRemoving(player)
	RoundService.playerRemoving(player)
	TopService.playerRemoving(player)
end
DataService.start()
MonetizationService.start()
RewardService.start()
TopService.start()
TradeService.start(function(player)
	return RoundService.busy(player) or RankedService.inQueue(player)
end)
