--!strict
-- Multiplayer room panel: room controls (INVITE, MUTE EMOTES, LEAVE) and every climber as a themed
-- nameplate, highest first, with their altitude. Rows are rebuilt only when the line-up changes.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Banner = require(script.Parent.Banner)
local Emotes = require(script.Parent.Emotes)
local Screen = require(script.Parent.Screen)
local Kit = require(script.Parent.Spectacles.Kit)

local RoomPanel = {}

type Climber = { userId: number, name: string, mascot: string?, altitude: number }
type Row = {
	plate: Frame,
	rarity: TextLabel,
	name: TextLabel?,
	label: string,
	emoteLabel: string,
	emoteSerial: number,
	mascot: string?,
	badge: Frame,
	holder: Frame,
	restPosition: UDim2,
	tint: Color3,
}

local function makeRow(parent: GuiObject, climber: Climber): Row
	local def = Catalog.mascot(climber.mascot)
	local main = def.trail and def.trail[1] or def.color
	local plate = Banner.create(parent, def.id, "", { Size = UDim2.new(1, -4, 0, 40) })
	local badge = plate:FindFirstChild("Badge") :: Frame
	local name = plate:FindFirstChild("Name")
	local holder = badge:FindFirstChildOfClass("Frame") :: Frame
	return {
		plate = plate,
		name = name and name:FindFirstChildOfClass("TextLabel"),
		rarity = plate:FindFirstChild("Rarity") :: TextLabel,
		label = "",
		emoteLabel = "",
		emoteSerial = 0,
		mascot = climber.mascot,
		badge = badge,
		holder = holder,
		restPosition = holder.Position,
		tint = main,
	}
end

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

	local auras: { { frame: Frame, edge: UIStroke } } = {}
	for i = 1, Config.PartyCapacity - 1 do
		local frame = Kit.ring(root, 0, 0, 34, 34, Theme.LobbyCyan, 2, 0.28)
		frame.ZIndex, frame.Visible, frame.Interactable = 4, false, false
		auras[i] = { frame = frame, edge = frame:FindFirstChildOfClass("UIStroke") :: UIStroke }
	end
	local function removeRow(row: Row)
		for _, aura in auras do
			if aura.frame.Parent == row.badge then
				aura.frame.Visible = false
				aura.frame.Parent = root
			end
		end
		row.plate:Destroy()
	end

	local rows: { [number]: Row } = {}
	local order: { number } = {}
	return {
		root = root,
		set = function(climbers: { Climber })
			local sorted = table.clone(climbers)
			table.sort(sorted, function(a, b)
				return if a.altitude == b.altitude then a.userId < b.userId else a.altitude > b.altitude
			end)
			header.Text = `PLAYERS ({#sorted})`
			local seen: { [number]: boolean } = {}
			table.clear(order)
			for i, climber in sorted do
				local id = climber.userId
				seen[id], order[i] = true, id
				local row = rows[id]
				if not row or row.mascot ~= climber.mascot then
					if row then
						removeRow(row)
					end
					local created: Row = makeRow(list, climber)
					rows[id] = created
					row = created
				end
				local you = id == Players.LocalPlayer.UserId
				row.label = `{i}. {climber.name}{if you then " (you)" else ""}`
				if row.name then
					row.name.Text = row.label .. row.emoteLabel
				end
				row.plate.LayoutOrder = i
				row.rarity.Text = `{Screen.format(climber.altitude)}m`
			end
			for id, row in rows do
				if not seen[id] then
					removeRow(row)
					rows[id] = nil
				end
			end
		end,
		climbs = function(active: { [number]: number }, clock: number, budget: Kit.FrameBudget)
			local still = Screen.reduceMotion
			local used = 0
			for _, id in order do
				local row = rows[id]
				local alpha = active[id] or 0
				local aura = auras[used + 1]
				if aura and root.Visible and alpha > 0.01 and budget.claim(1) then
					used += 1
					if aura.frame.Parent ~= row.badge then
						aura.frame.Parent = row.badge
						aura.edge.Color = row.tint
					end
					local beat = if still then 0.54 else 0.5 + 0.5 * math.sin(clock * 11 + id % 9)
					local diameter = 30 + beat * 8
					aura.frame.Position = row.holder.Position
					aura.frame.Size = UDim2.fromOffset(diameter, diameter)
					aura.frame.Visible = true
					aura.edge.Transparency = 1 - alpha * (0.42 + beat * 0.52)
				end
			end
			for i = used + 1, #auras do
				auras[i].frame.Visible = false
			end
		end,
		-- Another climber's emote plays on their own row: their badge mascot moves, the text shows.
		emote = function(userId: number, id: string)
			local row = rows[userId]
			local def = Emotes.get(id)
			if not row or not def then
				return
			end
			local label = row.name
			local holder = row.holder
			if not label then
				return
			end
			local suffix = `  {def.text}`
			row.emoteSerial += 1
			local serial = row.emoteSerial
			row.emoteLabel = suffix
			label.Text = row.label .. suffix
			local started = os.clock()
			local connection
			connection = RunService.Heartbeat:Connect(function()
				local t = os.clock() - started
				if t > def.duration + 0.6 or not row.plate.Parent or row.emoteSerial ~= serial then
					connection:Disconnect()
					if label.Parent and row.emoteSerial == serial then
						row.emoteLabel = ""
						label.Text = row.label
						holder.Position = row.restPosition
						holder.Rotation = 0
					end
					return
				end
				if not Screen.reduceMotion then
					local dx, dy, rotation = Emotes.pose(def.motion, t, def.duration)
					holder.Position = row.restPosition + UDim2.fromOffset(dx * 0.4, dy * 0.4)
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
