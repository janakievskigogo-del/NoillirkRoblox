--!strict
-- Emotes: the server only relays an approved emote id from the player's own bar, with a per-emote
-- cooldown on top of the shared remote rate limit. Clients never send text. The points on the Score Card are drawn here,
-- so that everyone sees the same ones.

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local RoundService = require(script.Parent.RoundService)

local EmoteService = {}

local byId: { [string]: any } = {}
for _, emote in Config.Emotes do
	byId[emote.id] = emote
end
local readyAt: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(player)
	readyAt[player] = nil
end)

function EmoteService.play(player: Player, id: any)
	local emote = if type(id) == "string" and #id <= 20 then byId[id] else nil
	local data = DataService.get(player)
	if not emote or not data or not table.find(data.emoteBar, emote.id) then
		return
	end
	local now = os.clock()
	if now < (readyAt[player] or 0) then
		return
	end
	readyAt[player] = now + emote.cooldown
	local score = if emote.id == "ScoreCard"
		then Config.EmoteScores[math.random(#Config.EmoteScores)]
		else nil
	local pet = DataService.pet(data)
	for _, member in RoundService.audience(player) do
		Remotes.Emote:FireClient(member, player.UserId, emote.id, score, pet, data.equippedSkin)
	end
end

return EmoteService
