--!strict
-- The server hands an emote to everybody in the player's room, once per wait, and only one from the player's own bar.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Config =
	luau.load(fs.readFile("src/shared/Config.luau"), { environment = { Color3 = roblox.Color3 } })()
local clock = 100
local sent: { { any } } = {}
local leaving: ((any) -> ())? = nil
local me, friend = { UserId = 1 }, { UserId = 2 }
local data = { emoteBar = { "Tomato", "ScoreCard", "GG" }, equippedSkin = "Classics" }
local shared = {
	Config = Config,
	Remotes = {
		Emote = {
			FireClient = function(_, player, ...)
				table.insert(sent, { player, ... })
			end,
		},
	},
}
local EmoteService = luau.load(fs.readFile("src/server/EmoteService.luau"), {
	debugName = "EmoteService",
	environment = {
		os = {
			clock = function()
				return clock
			end,
		},
		game = {
			GetService = function(_, name)
				return if name == "Players"
					then {
						PlayerRemoving = {
							Connect = function(_, run)
								leaving = run
							end,
						},
					}
					else {
						WaitForChild = function()
							return shared
						end,
					}
			end,
		},
		require = function(module)
			return module
		end,
		script = {
			Parent = {
				DataService = {
					get = function(player)
						return if player == me then data else nil
					end,
					pet = function()
						return "Phoenix"
					end,
				},
				RoundService = {
					audience = function()
						return { me, friend }
					end,
				},
			},
		},
	},
})()

local function count(id: any): number
	table.clear(sent)
	EmoteService.play(me, id)
	return #sent
end
assert(count("Tomato") == 2, "Both players in the room get it")
for i, player in { me, friend } do
	local to, from, id, score, pet, skin = table.unpack(sent[i], 1, 6)
	assert(to == player and from == 1 and id == "Tomato" and score == nil)
	assert(pet == "Phoenix" and skin == "Classics", "The friend's screen knows which pet to show")
end
assert(count("GG") == 0, "Nothing during the wait")
clock += 7.9
assert(count("GG") == 0, "Not before the tomato's wait is over")
clock += 0.2
assert(count("ScoreCard") == 2 and sent[1][4] == sent[2][4], "Everybody sees the same points")
assert(table.find(Config.EmoteScores, sent[1][4]), "The points are from the list")
clock += 20
for _, bad in { "Clowned", "Wow", "", string.rep("x", 500), 7, {}, true } :: { any } do
	assert(count(bad) == 0, "Only emotes from the player's own bar")
end
table.clear(sent)
EmoteService.play(friend, "GG")
assert(#sent == 0, "Nothing before the data is there")
assert(leaving, "Leaving players are forgotten")
print("Emotes reach the whole room once per wait, only from the player's own bar")
