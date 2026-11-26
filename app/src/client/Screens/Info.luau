--!strict

local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)

local Info = {}

function Info.open(parent: Instance, title: string, info: { [string]: any }, close: () -> ()): Frame
	local modal, body =
		Screen.modal(parent, title, close, Vector2.new(480, if title == "Leaderboard" then 520 else 330))
	local scroll = Screen.scroll(body, UDim2.fromScale(1, 1))
	Screen.stack(scroll, 6, 8)
	if title == "Leaderboard" then
		for rank, player in (info.standings or {}) :: { any } do
			local row = Screen.row(scroll, 32)
			Screen.label(
				row,
				`#{rank}  {player.name}`,
				{ TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromScale(0.69, 1) }
			)
			Screen.label(row, Screen.format(player.altitude) .. "m", {
				Font = Theme.Mono,
				TextColor3 = Theme.Gold,
				TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.fromScale(0.7, 0),
				Size = UDim2.fromScale(0.3, 1),
			})
		end
		if not info.standings or #info.standings == 0 then
			Screen.label(scroll, "Waiting for server standings")
		end
	else
		local lines: { string } = if title == "How to play"
			then {
				"Join Party to climb with the server, or pick your own settings in Solo.",
				"Enter one guess before the timer runs out. Listed answers carry you higher.",
				"In Sky Climb, a miss, pass or timeout pops a balloon. Lose your last balloon and you return to the forest floor.",
			}
			else {
				"Crowd awards the biggest lift for the most popular answer.",
				"Rare awards the biggest lift for the least popular listed answer.",
				"Listed answers earn points, with a multiplier that increases as the run goes on. Unlimited keeps every balloon.",
			}
		for _, line in lines do
			Screen.label(scroll, line, {
				TextWrapped = true,
				Size = UDim2.new(1, 0, 0, 60),
				TextXAlignment = Enum.TextXAlignment.Left,
				MaxTextSize = 17,
			})
		end
	end
	return modal
end

return Info
