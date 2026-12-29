--!strict
-- Noillirk remotes. The server creates them; clients wait for them.
--   Settings(key, value) goes to the server. Bounce(promptId, message) goes to the guessing player.
--   Server -> client: State(phase, data), Altitude(room, list), Profile(profile), Notice(text), Hint(promptId, top5)
--   Client -> server: Join(kind, settings) with kind Solo | Daily | Party | Private, JoinCode(code), JoinRoom(roomId), Leave(), Sync(), Submit(promptId, text), Pass(promptId), Next(promptId), Finish(promptId), Report(promptId), Buy(kind, id), Equip(kind, id), Product(name), Emote(id), Ranked("queue" | "cancel" | "ack"), Hatch()
--   Trade(action, value), Rewards(action, value) and Tops(action, value) go both ways; TradeService, RewardService and
--   TopService list the actions and the answers.
--   Ranked("queue", { since }?) goes back to the queueing player
--   Emote(userId, emoteId, score?, pet, balloons) goes back to the player and their room. Equip("Emote", id) toggles a bar slot.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NAMES = {
	"State",
	"Altitude",
	"Profile",
	"Notice",
	"Hint",
	"Bounce",
	"Settings",
	"Join",
	"JoinCode",
	"JoinRoom",
	"Leave",
	"Sync",
	"Next",
	"Finish",
	"Report",
	"Submit",
	"Pass",
	"Buy",
	"Equip",
	"Emote",
	"Product",
	"Ranked",
	"Hatch",
	"Trade",
	"Rewards",
	"Tops",
}

local folder: Folder
if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = "NoillirkRemotes"
	for _, name in NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("NoillirkRemotes") :: Folder
end

local Remotes: { [string]: RemoteEvent } = {}
for _, name in NAMES do
	Remotes[name] = folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
