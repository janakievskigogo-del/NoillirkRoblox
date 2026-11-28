--!strict
-- Multiplayer room panel: room controls (INVITE, MUTE EMOTES, LEAVE) and every climber as a themed
-- nameplate, highest first, with their altitude. Rows are rebuilt only when the line-up changes.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Theme = require(Shared.Theme)
local Banner = require(script.Parent.Banner)
local Emotes = require(script.Parent.Emotes)
local Screen = require(script.Parent.Screen)

local RoomPanel = {}

type Climber = { userId: number, name: string, mascot: string?, altitude: number }

function RoomPanel.create(parent: Instance, leave: () -> (), muted: (boolean) -> ())
	local root = Screen.panel(
		parent,
		{ Name = "RoomPanel", Visible = false, BackgroundColor3 = Theme.LobbyNavy },
		Theme.LobbyCyan
	)
	root.BackgroundTransparency = 0.15
	local header = Screen.label(root, "PLAYERS", {
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.new(1, -16, 0, 18),
		Font = Theme.Mono,
		TextColor3 = Theme.LobbyCyan,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 13,
	})
	local controls =
		Screen.frame(root, { Position = UDim2.fromOffset(6, 24), Size = UDim2.new(1, -12, 0, 44) })
	local invite = Screen.button(controls, "INVITE", function()
		local player = Players.LocalPlayer
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and can then
			pcall(SocialService.PromptGameInvite, SocialService, player)
		end
	end, { Name = "Invite", BackgroundColor3 = Theme.SlateRaised })
	local isMuted = false
	local mute = Screen.button(
		controls,
		"MUTE",
		function() end,
		{ Name = "MuteEmotes", BackgroundColor3 = Theme.SlateRaised }
	)
	mute.Activated:Connect(function()
		isMuted = not isMuted
		mute.Text = if isMuted then "UNMUTE" else "MUTE"
		muted(isMuted)
	end)
	local leaveButton = Screen.button(controls, "LEAVE", leave, { Name = "Leave" })
	Screen.buttonColors(leaveButton, Theme.Danger, Color3.new(1, 1, 1))
	Screen.columns(controls, { invite, mute, leaveButton }, 4)
	local list = Screen.scroll(root, UDim2.new(1, -8, 1, -76), UDim2.fromOffset(4, 72))
	Screen.stack(list, 2, 4)

	local rows: { [number]: { plate: Frame, rarity: TextLabel } } = {}
	local lineup = ""
	return {
		root = root,
		set = function(climbers: { Climber })
			local sorted = table.clone(climbers)
			table.sort(sorted, function(a, b)
				return if a.altitude == b.altitude then a.userId < b.userId else a.altitude > b.altitude
			end)
			header.Text = `PLAYERS ({#sorted})`
			local key = ""
			for _, climber in sorted do
				key ..= `{climber.userId}:{climber.mascot or ""};`
			end
			if key ~= lineup then
				lineup = key
				for _, row in rows do
					row.plate:Destroy()
				end
				table.clear(rows)
				for i, climber in sorted do
					local you = climber.userId == Players.LocalPlayer.UserId
					local plate = Banner.create(
						list,
						climber.mascot or "Capybara",
						`{i}. {climber.name}{if you then " (you)" else ""}`,
						{
							Size = UDim2.new(1, -4, 0, 40),
							LayoutOrder = i,
						}
					)
					rows[climber.userId] =
						{ plate = plate, rarity = plate:FindFirstChild("Rarity") :: TextLabel }
				end
			end
			for _, climber in sorted do
				local row = rows[climber.userId]
				if row and row.rarity then
					row.rarity.Text = `{Screen.format(climber.altitude)}m`
				end
			end
		end,
		-- Another climber's emote plays on their own row: their badge mascot moves, the text shows.
		emote = function(userId: number, id: string)
			local row = rows[userId]
			local def = Emotes.get(id)
			if not row or not def then
				return
			end
			local nameFrame = row.plate:FindFirstChild("Name")
			local label = nameFrame and nameFrame:FindFirstChildOfClass("TextLabel")
			local badge = row.plate:FindFirstChild("Badge")
			local holder = badge and badge:FindFirstChildOfClass("Frame")
			if not label or not holder then
				return
			end
			local original = label.Text
			label.Text = `{original}  {def.text}`
			local started = os.clock()
			local connection
			connection = RunService.Heartbeat:Connect(function()
				local t = os.clock() - started
				if t > def.duration + 0.6 or not row.plate.Parent then
					connection:Disconnect()
					if label.Parent then
						label.Text = original
						holder.Position = UDim2.fromScale(0.5, 0.62)
						holder.Rotation = 0
					end
					return
				end
				if not Screen.reduceMotion then
					local dx, dy, rotation = Emotes.pose(def.motion, t, def.duration)
					holder.Position = UDim2.new(0.5, dx * 0.4, 0.62, dy * 0.4)
					holder.Rotation = rotation
				end
			end)
		end,
		layout = function(left: number, top: number, width: number, height: number)
			root.Position = UDim2.fromOffset(left, top)
			root.Size = UDim2.fromOffset(width, math.max(120, height))
		end,
	}
end

return RoomPanel
