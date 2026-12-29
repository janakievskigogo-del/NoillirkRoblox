--!strict
-- Ranked 1v1 client views: rank emblems, the RANKED tab (rank card, queue, ladder, season rewards),
-- the VS face-off, the post-match RP block and the SEASON REWARDS CLAIMED! modal.

local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Ranked = require(Shared.Ranked)
local Theme = require(Shared.Theme)
local Banner = require(script.Parent.Parent.Banner)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)
local Toolbar = require(script.Parent.Toolbar)

local RankedUi = {}

-- 11x9 pixel emblems, one per tier.
local EMBLEMS: { [string]: { string } } = {
	Leaf = {
		"........###",
		"......#####",
		"....######.",
		"...######..",
		"..######...",
		".######....",
		".#####.....",
		".##........",
		"#..........",
	},
	Cloud = {
		"...........",
		"....###....",
		"...#####...",
		"..#######..",
		".#########.",
		"###########",
		"###########",
		".#########.",
		"...........",
	},
	Peak = {
		".....#.....",
		"....###....",
		"...#####...",
		"..###.###..",
		"..#######..",
		".#########.",
		".#########.",
		"###########",
		"###########",
	},
	Wings = {
		"#.........#",
		"##.......##",
		"###.....###",
		"####...####",
		".####.####.",
		"..#######..",
		"...#####...",
		"....###....",
		".....#.....",
	},
	Moon = {
		"...#####...",
		"..###......",
		".###.......",
		"###........",
		"###........",
		"###........",
		".###.......",
		"..###......",
		"...#####...",
	},
	Nova = {
		".....#.....",
		".#...#...#.",
		"..#.###.#..",
		"...#####...",
		"###########",
		"...#####...",
		"..#.###.#..",
		".#...#...#.",
		".....#.....",
	},
	Crown = {
		"#....#....#",
		"##..###..##",
		"###.###.###",
		"###########",
		"###########",
		"###########",
		"...........",
		"###########",
		"###########",
	},
}

-- Rank emblem centred in a `size` px square. TRUE NOILLIRK gets a prismatic gradient.
function RankedUi.emblem(parent: Instance, tier: number, size: number): Frame
	local def = Ranked.Tiers[tier]
	local unit = math.max(1, math.floor(size / 11))
	local holder = Screen.frame(parent, { Name = "Emblem", Size = UDim2.fromOffset(size, size) })
	local art =
		Toolbar.pixel(holder, EMBLEMS[def.emblem], Color3.fromHex(def.color), UDim2.fromScale(0.5, 0.5), unit)
	if tier == #Ranked.Tiers then
		for _, pixel in art:GetChildren() do
			Ui.make("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromHex("#FACC15")),
					ColorSequenceKeypoint.new(0.5, Color3.fromHex("#EC4899")),
					ColorSequenceKeypoint.new(1, Color3.fromHex("#38BDF8")),
				}),
				Parent = pixel,
			})
		end
	end
	return holder
end

local function label(parent: Instance, value: string, props: { [string]: any }?): TextLabel
	local values: { [string]: any } = {
		Size = UDim2.new(1, 0, 0, 20),
		TextColor3 = Color3.new(1, 1, 1),
		Font = Theme.BodyBold,
		MaxTextSize = 14,
		TextWrapped = false,
	}
	for key, v in (props or {}) :: { [string]: any } do
		values[key] = v
	end
	local text = Screen.label(parent, value, values)
	text.TextStrokeColor3 = Color3.fromHex("#0D1320")
	text.TextStrokeTransparency = 0.55
	return text
end

local function card(parent: Instance, height: number): Frame
	local frame = Screen.frame(parent, {
		Size = UDim2.new(1, -4, 0, height),
		BackgroundColor3 = Theme.LobbyNavy,
		BackgroundTransparency = 0.25,
	})
	Ui.corner(10).Parent = frame
	return frame
end

-- RP bar: fill fraction plus a "from / to RP" readout that never wraps.
function RankedUi.bar(parent: Instance, rp: number, props: { [string]: any }?): (Frame, Frame, TextLabel)
	local values: { [string]: any } = table.clone(props or {})
	values.Skin = false
	local track = Screen.panel(parent, values, Theme.LobbyCyan)
	track.BackgroundColor3 = Color3.fromHex("#0B1222")
	local fill = Screen.frame(track, {
		Name = "Fill",
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromHex(Ranked.Tiers[Ranked.tierIndex(rp)].color),
		Size = UDim2.fromScale(0, 1),
	})
	Ui.corner(6).Parent = fill
	local readout = label(track, "", {
		Size = UDim2.fromScale(1, 1),
		Font = Theme.Mono,
		MaxTextSize = 13,
		ZIndex = 3,
	})
	local function set(value: number)
		local _, to, fraction = Ranked.progress(value)
		fill.Size = UDim2.fromScale(fraction, 1)
		fill.BackgroundColor3 = Color3.fromHex(Ranked.Tiers[Ranked.tierIndex(value)].color)
		readout.Text = `{Screen.format(value)} / {Screen.format(to)} RP`
	end
	set(rp)
	track:SetAttribute("Rp", rp)
	track:GetAttributeChangedSignal("Rp"):Connect(function()
		set(track:GetAttribute("Rp") :: number)
	end)
	return track, fill, readout
end

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function countdown(seconds: number): string
	local days, hours = seconds // 86400, (seconds % 86400) // 3600
	return if days > 0 then `{days}d {hours}h` else `{hours}h {(seconds % 3600) // 60}m`
end

export type TabContext = {
	ranked: { [string]: any }?,
	queue: { since: number }?,
	showRewards: boolean,
	findMatch: () -> (),
	cancel: () -> (),
	toggleRewards: () -> (),
	primary: (Instance, string, () -> (), { [string]: any }?) -> TextButton,
}

-- Renders the RANKED tab into a vertical stack. Returns a cleanup for its timers.
function RankedUi.tab(body: Instance, context: TabContext): () -> ()
	local record = context.ranked or Ranked.new(Ranked.seasonKey(os.time()))
	local rp = record.rp
	local tier = Ranked.tierIndex(rp)
	local tierDef = Ranked.Tiers[tier]
	local connections: { RBXScriptConnection } = {}

	-- Rank card: emblem, AURORA II • 1,420 RP, progress bar and season status.
	local rank = card(body, 112)
	rank.Name = "RankCard"
	local emblem = RankedUi.emblem(rank, tier, 66)
	emblem.Position = UDim2.fromOffset(10, 23)
	label(rank, `{Ranked.label(rp)} • {Screen.format(rp)} RP`, {
		Name = "RankLabel",
		Position = UDim2.fromOffset(86, 10),
		Size = UDim2.new(1, -96, 0, 30),
		Font = Theme.Title,
		MaxTextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromHex(tierDef.color),
	})
	RankedUi.bar(rank, rp, {
		Name = "RpBar",
		Position = UDim2.fromOffset(86, 46),
		Size = UDim2.new(1, -96, 0, 26),
	})
	local placementsLeft = Ranked.PLACEMENTS - (record.placements or 0)
	local earned = Ranked.earnedTier(record :: any)
	local winsHere = 0
	for i = tier, #Ranked.Tiers do
		winsHere += (record.wins or {})[i] or 0
	end
	label(
		rank,
		if placementsLeft > 0
			then `PLACEMENT MATCHES LEFT: {placementsLeft}`
			else `WINS IN RANK {math.min(winsHere, Ranked.WINS_FOR_REWARD)}/{Ranked.WINS_FOR_REWARD}{if earned
					> 0
				then ` · {Ranked.Tiers[earned].id} REWARDS LOCKED`
				else ""}`,
		{
			Position = UDim2.fromOffset(86, 80),
			Size = UDim2.new(1, -96, 0, 22),
			Font = Theme.Mono,
			MaxTextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
		}
	)

	-- Queue: FIND RANKED MATCH, or the live search with elapsed timer, RP window and CANCEL QUEUE.
	if context.queue then
		local since = context.queue.since
		local search = card(body, 104)
		search.Name = "Searching"
		local status = label(search, "SEARCHING FOR SIMILAR RANK…", {
			Position = UDim2.fromOffset(12, 8),
			Size = UDim2.new(1, -24, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 15,
		})
		local timer = label(search, "0:00", {
			Name = "QueueTimer",
			Position = UDim2.fromOffset(12, 34),
			Size = UDim2.new(0.5, -12, 0, 24),
			Font = Theme.Mono,
			MaxTextSize = 18,
			TextColor3 = Theme.Gold,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local window = label(search, "", {
			Name = "QueueWindow",
			Position = UDim2.new(0.5, 0, 0, 34),
			Size = UDim2.new(0.5, -12, 0, 24),
			Font = Theme.Mono,
			MaxTextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local cancel = Screen.button(search, "CANCEL QUEUE", context.cancel, {
			Name = "CancelQueue",
			Position = UDim2.fromOffset(12, 60),
			Size = UDim2.new(1, -24, 0, 44),
		})
		Screen.buttonColors(cancel, Theme.Danger, Color3.new(1, 1, 1))
		search.Size = UDim2.new(1, -4, 0, 112)
		local function tick()
			local elapsed = workspace:GetServerTimeNow() - since
			timer.Text = clock(elapsed)
			window.Text = `±{math.floor(Ranked.window(elapsed))} RP`
			status.Text = if elapsed > 30 then "WIDENING SEARCH…" else "SEARCHING FOR SIMILAR RANK…"
		end
		tick()
		table.insert(connections, RunService.Heartbeat:Connect(tick))
	else
		context.primary(body, "FIND RANKED MATCH", context.findMatch, { Name = "FindRankedMatch" })
	end
	label(body, "Win +22 to +32 RP · Loss −14 to −22 RP · Leaving mid-match = −25 RP forfeit", {
		Size = UDim2.new(1, 0, 0, 18),
		Font = Theme.Mono,
		MaxTextSize = 11,
	})

	-- Ladder: all seven tiers, the player's tier highlighted.
	local ladder = card(body, 92)
	ladder.Name = "Ladder"
	for i, def in Ranked.Tiers do
		local cell = Screen.frame(ladder, {
			Position = UDim2.fromScale((i - 1) / #Ranked.Tiers, 0),
			Size = UDim2.fromScale(1 / #Ranked.Tiers, 1),
		})
		if i == tier then
			local glow = Screen.frame(cell, {
				Position = UDim2.fromOffset(2, 4),
				Size = UDim2.new(1, -4, 1, -8),
				BackgroundTransparency = 0.7,
				BackgroundColor3 = Color3.fromHex(def.color),
			})
			Ui.corner(8).Parent = glow
		end
		local mark = RankedUi.emblem(cell, i, 40)
		mark.AnchorPoint = Vector2.new(0.5, 0)
		mark.Position = UDim2.new(0.5, 0, 0, 10)
		local name = label(cell, def.id, {
			Position = UDim2.fromOffset(2, 56),
			Size = UDim2.new(1, -4, 0, 28),
			MaxTextSize = 11,
			TextColor3 = if i == tier then Color3.fromHex(def.color) else Color3.new(1, 1, 1),
		})
		-- TextScaled wraps once it hits the minimum size; let long names (STRATOSPHERE) shrink instead.
		local constraint = name:FindFirstChildOfClass("UITextSizeConstraint")
		if constraint then
			constraint.MinTextSize = 5
		end
	end

	-- SEASON REWARDS: countdown to the end of the UTC month and every tier's prize.
	local rewardsButton = Screen.button(
		body,
		if context.showRewards then "▲ SEASON REWARDS" else "▼ SEASON REWARDS",
		context.toggleRewards,
		{ Name = "SeasonRewards", BackgroundColor3 = Theme.LobbyNavy }
	)
	Screen.accent(rewardsButton, Theme.Gold)
	if context.showRewards then
		local header = card(body, 30)
		header.Name = "SeasonCountdown"
		local ends = label(header, "", {
			Size = UDim2.new(1, -16, 1, 0),
			Position = UDim2.fromOffset(8, 0),
			Font = Theme.Mono,
			MaxTextSize = 13,
			TextColor3 = Theme.Gold,
		})
		local function tickSeason()
			ends.Text =
				`SEASON {Ranked.seasonKey(os.time())} ENDS IN {countdown(Ranked.secondsLeft(os.time()))}`
		end
		tickSeason()
		local nextTick = 0
		table.insert(
			connections,
			RunService.Heartbeat:Connect(function(dt)
				nextTick -= dt
				if nextTick <= 0 then
					nextTick = 1
					tickSeason()
				end
			end)
		)
		for i, def in Ranked.Tiers do
			local reward = Ranked.Rewards[i]
			local row = card(body, 52)
			row.Name = "Reward" .. i
			RankedUi.emblem(row, i, 40).Position = UDim2.fromOffset(6, 6)
			label(row, `{def.id} · {Screen.format(reward.feathers)} FEATHERS`, {
				Position = UDim2.fromOffset(54, 4),
				Size = UDim2.new(1, -60, 0, 22),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Color3.fromHex(def.color),
				MaxTextSize = 14,
			})
			label(row, table.concat(reward.items, " + "), {
				Position = UDim2.fromOffset(54, 26),
				Size = UDim2.new(1, -60, 0, 20),
				TextXAlignment = Enum.TextXAlignment.Left,
				Font = Theme.Mono,
				MaxTextSize = 11,
			})
		end
		label(
			body,
			`{Ranked.WINS_FOR_REWARD} wins at a rank (or higher) lock that rank's rewards. Paid when the month ends.`,
			{
				Size = UDim2.new(1, 0, 0, 32),
				Font = Theme.Mono,
				MaxTextSize = 11,
				TextWrapped = true,
			}
		)
	end

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end

-- VS face-off shown during the ranked gather phase.
function RankedUi.vs(parent: Instance, payload: { [string]: any }): () -> ()
	local root = Screen.frame(parent, {
		Name = "RankedVs",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.62),
		Size = UDim2.new(1, -24, 0, 236),
	})
	Ui.make("UISizeConstraint", { MaxSize = Vector2.new(560, 236), Parent = root })
	local title = label(root, "RANKED MATCH FOUND", {
		Size = UDim2.new(1, 0, 0, 30),
		Font = Theme.Title,
		MaxTextSize = 24,
		TextColor3 = Theme.Gold,
	})
	title.TextStrokeTransparency = 0.3
	for i, entry in payload.ranked or {} do
		local top = 38 + (i - 1) * 104
		local plate = Banner.create(root, entry.mascot, entry.name, {
			Name = "VsPlate" .. i,
			Position = UDim2.fromOffset(0, top),
			Size = UDim2.new(1, -64, 0, 54),
		})
		plate.ZIndex = 2
		local mark = RankedUi.emblem(root, Ranked.tierIndex(entry.rp), 54)
		mark.Position = UDim2.new(1, -56, 0, top)
		label(root, `{entry.label} · {Screen.format(entry.rp)} RP`, {
			Position = UDim2.fromOffset(0, top + 56),
			Size = UDim2.new(1, -64, 0, 20),
			Font = Theme.Mono,
			MaxTextSize = 13,
			TextColor3 = Color3.fromHex(Ranked.Tiers[Ranked.tierIndex(entry.rp)].color),
		})
	end
	local versus = label(root, "VS", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, -32, 0, 112),
		Size = UDim2.fromOffset(60, 30),
		Font = Theme.Title,
		MaxTextSize = 26,
		TextColor3 = Theme.LobbyCoral,
	})
	versus.TextStrokeTransparency = 0.2
	local countdownLabel = label(root, "", {
		Position = UDim2.fromOffset(0, 212),
		Size = UDim2.new(1, 0, 0, 22),
		Font = Theme.Mono,
		MaxTextSize = 13,
	})
	return function()
		local seconds = math.max(0, math.ceil((payload.endsAt or 0) - workspace:GetServerTimeNow()))
		countdownLabel.Text = `7 PROMPTS · 25s CLOCK · STARTS IN {seconds}s · LEAVING = FORFEIT`
	end
end

-- Post-match RP block: result, exact RP delta, animated bar and RANK UP! on promotion.
function RankedUi.result(parent: Instance, view: { [string]: any }): Frame
	local block = Screen.frame(parent, { Name = "RankedResult", Size = UDim2.new(1, 0, 0, 92) })
	local positive = (view.delta or 0) >= 0
	local headline = if view.result == "win"
		then (if view.forfeit then "VICTORY · OPPONENT FORFEITED" else "VICTORY")
		elseif view.result == "draw" then "DRAW"
		else "DEFEAT"
	label(block, headline, {
		Size = UDim2.new(0.6, 0, 0, 28),
		Font = Theme.Title,
		MaxTextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if view.result == "win" then Theme.Gold else Color3.new(1, 1, 1),
	})
	label(block, `{if positive then "+" else "−"}{math.abs(view.delta or 0)} RP`, {
		Name = "RpDelta",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.4, 0, 0, 28),
		Font = Theme.Mono,
		MaxTextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = if positive then Color3.fromHex("#4ADE80") else Theme.Danger,
	})
	local track = RankedUi.bar(block, view.before or view.rp or 0, {
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 0, 26),
	})
	label(
		block,
		`{view.label or Ranked.label(view.rp or 0)}{if view.placement
			then ` · PLACEMENT ({view.placementsLeft or 0} LEFT)`
			else ""}{if view.shieldUsed then " · DEMOTION SHIELD USED" else ""}`,
		{
			Position = UDim2.fromOffset(0, 64),
			Size = UDim2.new(1, 0, 0, 22),
			Font = Theme.Mono,
			MaxTextSize = 13,
		}
	)
	-- Count the bar from the old RP to the new one, then celebrate a promotion.
	local from, to = view.before or 0, view.rp or 0
	if Screen.reduceMotion or from == to then
		track:SetAttribute("Rp", to)
	else
		task.spawn(function()
			local elapsed = 0
			while elapsed < 1.2 and track.Parent do
				elapsed += task.wait()
				local t = math.min(elapsed / 1.2, 1)
				track:SetAttribute("Rp", math.round(from + (to - from) * (1 - (1 - t) ^ 3)))
			end
		end)
	end
	if view.promoted then
		local up = label(block, "RANK UP!", {
			Name = "RankUp",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 14),
			Size = UDim2.fromOffset(160, 30),
			Font = Theme.Title,
			MaxTextSize = 24,
			TextColor3 = Theme.Gold,
			ZIndex = 4,
		})
		up.TextStrokeTransparency = 0.1
	end
	return block
end

-- SEASON REWARDS CLAIMED! modal for last month's payout.
function RankedUi.claim(parent: Instance, claim: { [string]: any }, close: () -> ()): Frame
	local shade, body = Screen.modal(parent, "SEASON REWARDS CLAIMED!", close, Vector2.new(460, 420))
	Screen.stack(body, 2, 8)
	local tier = math.clamp(claim.tier or 1, 1, #Ranked.Tiers)
	local mark = RankedUi.emblem(body, tier, 77)
	mark.LayoutOrder = 1
	label(body, `SEASON {claim.season} · {Ranked.Tiers[tier].id}`, {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 28),
		Font = Theme.Title,
		MaxTextSize = 20,
		TextColor3 = Color3.fromHex(Ranked.Tiers[tier].color),
	})
	local feathers = Screen.frame(body, { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 30) })
	Toolbar.symbol(feathers, "Feather", Theme.Gold, UDim2.new(0.5, -90, 0.5, 0))
	label(feathers, `+{Screen.format(claim.feathers or 0)} FEATHERS`, {
		Size = UDim2.fromScale(1, 1),
		Font = Theme.Mono,
		MaxTextSize = 20,
		TextColor3 = Theme.Gold,
	})
	for i, item in claim.items or {} do
		label(body, `★ {item}`, { LayoutOrder = 3 + i, Size = UDim2.new(1, 0, 0, 24), MaxTextSize = 15 })
	end
	label(body, `New season RP: {Screen.format(claim.rp or 0)} ({Ranked.label(claim.rp or 0)})`, {
		LayoutOrder = 20,
		Size = UDim2.new(1, 0, 0, 22),
		Font = Theme.Mono,
		MaxTextSize = 13,
	})
	return shade
end

return RankedUi
