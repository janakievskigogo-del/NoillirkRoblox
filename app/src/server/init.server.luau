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

-- Token bucket per player shared by every client -> server remote.
local buckets: { [Player]: { tokens: number, at: number } } = {}
local function allow(player: Player): boolean
	local t = os.clock()
	local b: { tokens: number, at: number } = buckets[player] or { tokens = Config.RateBurst, at = t }
	b.tokens = math.min(Config.RateBurst, b.tokens + (t - b.at) * Config.RateBurst / Config.RateWindow)
	b.at = t
	buckets[player] = b
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end
Players.PlayerRemoving:Connect(function(player)
	buckets[player] = nil
end)

local function on(name: string, handler: (Player, ...any) -> ())
	Remotes[name].OnServerEvent:Connect(function(player, ...)
		if allow(player) then
			handler(player, ...)
		end
	end)
end

local redeem = Instance.new("RemoteEvent")
redeem.Name = "Redeem"
Remotes.Redeem = redeem

on("Join", RoundService.join)
on("Leave", RoundService.leave)
on("Sync", RoundService.sync)
on("Next", RoundService.next)
on("Finish", RoundService.finish)
on("Report", RoundService.report)
on("Submit", RoundService.submit)
on("Pass", RoundService.pass)
on("Buy", ShopService.buy)
on("Equip", ShopService.equip)
on("Product", MonetizationService.request)
on("Redeem", RoundService.redeem)
redeem.Parent = Remotes.Product.Parent

RoundService.start()
DataService.onLoad = RoundService.refreshHome
DataService.onRemoving = RoundService.playerRemoving
DataService.start()
MonetizationService.start()
