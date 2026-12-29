--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Scoring = require(Shared.Scoring)
local Theme = require(Shared.Theme)
local Bands = require(script.Parent.Parent.World.Bands)
local Screen = require(script.Parent.Parent.Screen)
local Sounds = require(script.Parent.Parent.Sounds)
local Ui = require(script.Parent.Parent.Ui)
local RankedUi = require(script.Parent.RankedUi)
local Toolbar = require(script.Parent.Toolbar)

type RoundResult = { n: number, prompt: string, tier: string?, answer: string?, points: number }
type Standing = { userId: number, name: string, rank: number, score: number, altitude: number }

local Results = {}
local ANSWER_BATCH_SIZE = 30
local CYAN = Theme.LobbyCyan
local PINK = Theme.LobbyCoral
local ACTIONS = 52
-- True Noillirk's prism: high-luminance electric cyan, hot magenta, violet and sunlit gold, looping
-- back to cyan so the rotating gradient never shows a seam. Sky High keeps Scoring's solid gold.
local PRISM = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("#2AF6FF")),
	ColorSequenceKeypoint.new(0.28, Color3.fromHex("#FF3DD0")),
	ColorSequenceKeypoint.new(0.52, Color3.fromHex("#B07CFF")),
	ColorSequenceKeypoint.new(0.76, Color3.fromHex("#FFE45C")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#2AF6FF")),
})
local PRISM_EDGE = Color3.fromHex("#FFF8E1")
-- Live prism animation loops (each end screen owns at most one; tests and playtests read this).
local prismLoops = 0
local TIER_LETTERS: { [string]: string } = {
	Grounded = "G",
	Treetop = "T",
	Kite = "K",
	["Cloud Nine"] = "C",
	["Jet Stream"] = "J",
	["Sky High"] = "S",
	["Over the Moon"] = "O",
	["True Noillirk"] = "N",
}

local function tierStrip(parent: Instance, rounds: { RoundResult }): { UIGradient }
	local prisms: { UIGradient } = {}
	local width = math.max(0, #rounds * 16 - 4)
	local strip = Screen.scroll(parent, UDim2.new(1, 0, 0, 22))
	strip.Name = "TierStrip"
	strip.AutomaticCanvasSize = Enum.AutomaticSize.None
	strip.CanvasSize = UDim2.fromOffset(width, 0)
	strip.ScrollingDirection = Enum.ScrollingDirection.X
	strip.ScrollBarThickness = 3
	strip.Visible = #rounds > 0
	local track = Screen.frame(strip, { Size = UDim2.new(1, 0, 1, -4) })
	Ui.make("UISizeConstraint", { Parent = track, MinSize = Vector2.new(width, 0) })
	Ui.list(Enum.FillDirection.Horizontal, 4).Parent = track
	for i, round in rounds do
		local rare = round.tier == "True Noillirk"
		local square = Screen.frame(track, {
			LayoutOrder = i,
			Size = UDim2.fromOffset(12, 12),
			BackgroundColor3 = if rare
				then Color3.new(1, 1, 1)
				else Color3.fromHex(Scoring.colorHex(round.tier)),
			BackgroundTransparency = 0,
		})
		Ui.corner(2).Parent = square
		Ui.stroke(if rare then PRISM_EDGE else Color3.fromHex("#10182B"), if rare then 1.5 else 1).Parent =
			square
		if rare then
			table.insert(prisms, Ui.make("UIGradient", { Parent = square, Color = PRISM, Rotation = 35 }))
		end
	end
	return prisms
end

local function density(z: number): number
	return math.exp(-0.5 * z * z)
end

local function bellCurve(parent: Instance, percentile: number, z: number)
	local section = Screen.row(parent, 107)
	section.Name = "Percentile"
	local plot = Screen.frame(section, {
		Position = UDim2.fromOffset(23, 26),
		Size = UDim2.new(1, -46, 1, -50),
	})
	local samples = 48
	local fill = NumberSequence.new(0.65, 0.98)
	local traces: { { line: Frame, glow: Frame } } = {}
	for i = 1, samples do
		local x = (i - 1) / samples
		local column = Screen.frame(plot, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(x, 1),
			Size = UDim2.new(1 / samples, 1, density((x + 0.5 / samples) * 6 - 3), 0),
			BackgroundColor3 = CYAN,
			BackgroundTransparency = 0,
		})
		Ui.make("UIGradient", { Parent = column, Rotation = 90, Transparency = fill })
		traces[i] = {
			glow = Screen.frame(plot, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = CYAN,
				BackgroundTransparency = 0.73,
				ZIndex = 2,
			}),
			line = Screen.frame(plot, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = CYAN,
				BackgroundTransparency = 0,
				ZIndex = 3,
			}),
		}
	end
	local function layoutTrace()
		local size = plot.AbsoluteSize
		local dx = size.X / samples
		for i, trace in traces do
			local y1 = (1 - density((i - 1) / samples * 6 - 3)) * size.Y
			local y2 = (1 - density(i / samples * 6 - 3)) * size.Y
			local dy = y2 - y1
			local position = UDim2.fromOffset((i - 0.5) * dx, (y1 + y2) / 2)
			local rotation = math.deg(math.atan2(dy, dx))
			local length = math.sqrt(dx * dx + dy * dy) + 1
			trace.line.Position, trace.glow.Position = position, position
			trace.line.Rotation, trace.glow.Rotation = rotation, rotation
			trace.line.Size, trace.glow.Size = UDim2.fromOffset(length, 2), UDim2.fromOffset(length, 5)
		end
	end
	plot:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutTrace)
	layoutTrace()

	local markerZ = math.clamp(z, -3, 3)
	local x = (markerZ + 3) / 6
	local height = density(markerZ)
	Screen.frame(plot, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(x, 1),
		Size = UDim2.new(0, 2, height, 0),
		BackgroundColor3 = PINK,
		BackgroundTransparency = 0,
		ZIndex = 4,
	})
	for _, diameter in { 17, 9 } do
		local dot = Screen.frame(plot, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, 1 - height),
			Size = UDim2.fromOffset(diameter, diameter),
			BackgroundColor3 = PINK,
			BackgroundTransparency = if diameter == 17 then 0.65 else 0,
			ZIndex = 5,
		})
		Ui.corner(diameter).Parent = dot
	end
	Screen.label(plot, "YOU", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(x, 0, 1 - height, -9),
		Size = UDim2.fromOffset(44, 16),
		TextColor3 = PINK,
		TextStrokeTransparency = 0.35,
		MaxTextSize = 13,
		ZIndex = 6,
	})
	Screen.label(section, `HIGHER THAN {percentile}% OF CLIMBERS`, {
		Position = UDim2.new(0, 0, 1, -21),
		Size = UDim2.new(1, 0, 0, 21),
		TextColor3 = CYAN,
		TextStrokeTransparency = 0.45,
		Font = Theme.Mono,
		MaxTextSize = 15,
	})
	return section
end

local function standingsList(parent: Instance, standings: { Standing }, won: boolean): Frame
	local rowHeight = 34
	local listHeight = math.min(#standings, 2) * rowHeight
	local section = Screen.row(parent, listHeight + 18)
	Screen.label(section, if won then "PARTY WIN  •  STANDINGS" else "PARTY STANDINGS", {
		Size = UDim2.new(1, 0, 0, 18),
		Font = Theme.Title,
		TextColor3 = Theme.Gold,
		MaxTextSize = 14,
	})
	local list = Screen.scroll(section, UDim2.new(1, 0, 0, listHeight), UDim2.fromOffset(0, 18))
	Screen.stack(list, nil, 0)
	local localUserId = Players.LocalPlayer.UserId
	for i, standing in standings do
		local row = Screen.row(list, rowHeight)
		row.LayoutOrder = i
		local color = if standing.userId == localUserId then Theme.Gold else Theme.InkOnDark
		Screen.label(row, `#{standing.rank}  {standing.name}`, {
			Position = UDim2.fromOffset(7, 0),
			Size = UDim2.new(0.55, -12, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = color,
			TextScaled = false,
			TextSize = 16,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		Screen.label(row, Screen.format(standing.score) .. " pts", {
			Position = UDim2.fromScale(0.55, 0),
			Size = UDim2.fromScale(0.20, 1),
			TextXAlignment = Enum.TextXAlignment.Right,
			Font = Theme.Mono,
			TextColor3 = color,
			MaxTextSize = 14,
		})
		Screen.label(row, Screen.format(standing.altitude) .. " m", {
			Position = UDim2.fromScale(0.75, 0),
			Size = UDim2.new(0.25, -9, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
			Font = Theme.Mono,
			TextColor3 = color,
			MaxTextSize = 14,
		})
	end
	return section
end

local function answerRows(
	list: ScrollingFrame,
	rounds: { RoundResult },
	first: number,
	last: number,
	prisms: { UIGradient }
)
	for i = first, last do
		local round = rounds[i]
		local row = Screen.row(list, 49)
		row.LayoutOrder = i
		row.BackgroundColor3 = Color3.fromHex("#10182B")
		row.BackgroundTransparency = 0.54
		Ui.corner(4).Parent = row
		if Screen.skin then
			row.Size = UDim2.new(1, 0, 0, 58)
			Ui.make("UIPadding", {
				PaddingLeft = UDim.new(0, 7),
				PaddingRight = UDim.new(0, 7),
				PaddingTop = UDim.new(0, 4),
				Parent = row,
			})
			Screen.dress(row, "well")
		end
		Screen.label(row, `#{round.n}`, {
			Position = UDim2.fromOffset(7, 2),
			Size = UDim2.fromOffset(45, 23),
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = Theme.Mono,
			MaxTextSize = 13,
		})
		Screen.label(row, round.prompt, {
			Position = UDim2.fromOffset(53, 2),
			Size = UDim2.new(1, -64, 0, 23),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			MaxTextSize = 16,
		})
		local rare = round.tier == "True Noillirk"
		local chip = Screen.frame(row, {
			Position = UDim2.fromOffset(8, 33),
			Size = UDim2.fromOffset(9, 9),
			BackgroundColor3 = if rare
				then Color3.new(1, 1, 1)
				else Color3.fromHex(Scoring.colorHex(round.tier)),
			BackgroundTransparency = 0,
		})
		Ui.corner(2).Parent = chip
		local tierLabel = Screen.label(row, round.tier or "Miss", {
			Position = UDim2.fromOffset(23, 26),
			Size = UDim2.fromOffset(90, 22),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 13,
		})
		if rare then
			Ui.stroke(PRISM_EDGE, 1).Parent = chip
			table.insert(prisms, Ui.make("UIGradient", { Parent = chip, Color = PRISM, Rotation = 35 }))
			tierLabel.TextColor3 = Color3.new(1, 1, 1)
			table.insert(prisms, Ui.make("UIGradient", { Parent = tierLabel, Color = PRISM, Rotation = 35 }))
		end
		Screen.label(row, round.answer or "—", {
			Position = UDim2.fromOffset(117, 26),
			Size = UDim2.new(1, -186, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			MaxTextSize = 14,
		})
		Screen.label(row, "+" .. Screen.format(round.points), {
			Position = UDim2.new(1, -67, 0, 26),
			Size = UDim2.fromOffset(57, 22),
			TextXAlignment = Enum.TextXAlignment.Right,
			Font = Theme.Mono,
			MaxTextSize = 14,
		})
	end
end

local function shareText(
	mode: string,
	altitude: string,
	percentile: number?,
	rounds: { RoundResult },
	spoilerSafe: boolean
): string
	local lines = {
		`Noillirk • {mode} • {altitude}`
			.. (if percentile then ` • Higher than {percentile}% of climbers` else ""),
	}
	local letters: { string } = {}
	local answers: { string } = {}
	for i, round in rounds do
		letters[i] = TIER_LETTERS[round.tier or ""] or "M"
		if spoilerSafe and round.answer then
			table.insert(answers, `#{round.n} {round.answer}`)
		end
	end
	if #letters > 0 then
		table.insert(lines, table.concat(letters, " "))
	end
	if #answers > 0 then
		table.insert(lines, table.concat(answers, "\n"))
	end
	return table.concat(lines, "\n\n")
end

local function showShare(parent: Frame, content: Frame, text: string)
	local previousSelection = GuiService.SelectedObject
	content.Interactable = false
	local shade = Screen.frame(parent, {
		Name = "ShareOverlay",
		Size = UDim2.fromScale(1, 1),
		Active = true,
		ZIndex = 10,
	})
	Screen.backdrop(shade, Theme.PanelDeep, 0.35)
	local owner = content.Destroying:Once(function()
		shade:Destroy()
	end)
	shade.Destroying:Once(function()
		owner:Disconnect()
	end)
	local panel = Screen.panel(shade, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -76, 1, -76),
		BackgroundColor3 = Theme.Slate,
		Active = true,
		Skin = "board",
	})
	Ui.make("UISizeConstraint", { Parent = panel, MaxSize = Vector2.new(440, 290) })
	-- Off the board's posts.
	local side = if Screen.skin then 24 else 12
	Screen.label(panel, "SHARE CLIMB", {
		Position = UDim2.fromOffset(side, 8),
		Size = UDim2.new(1, -100, 0, 44),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Title,
		MaxTextSize = 20,
	})
	Sounds.instead("ui_share")
	local close = Screen.button(panel, "CLOSE", function()
		shade:Destroy()
		content.Interactable = true
		if previousSelection then
			GuiService.SelectedObject = previousSelection
		end
	end, {
		Cue = "ui_modal_close",
		Position = UDim2.new(1, -72 - side, 0, 10),
		Size = UDim2.fromOffset(72, 44),
	})
	if previousSelection then
		GuiService.SelectedObject = close
	end
	local scroll = Screen.scroll(panel, UDim2.new(1, -2 * side, 1, -76), UDim2.fromOffset(side, 62))
	Ui.make("TextBox", {
		Parent = scroll,
		Size = UDim2.new(1, -8, 0, 28),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ClearTextOnFocus = false,
		MultiLine = true,
		Selectable = true,
		TextEditable = false,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Theme.InkOnDark,
		Font = Theme.Mono,
		TextSize = 16,
		Text = text,
	})
end

function Results.create(
	parent: Instance,
	payload: { [string]: any },
	home: () -> (),
	again: (() -> ())?,
	menus: Frame?
)
	local rounds: { RoundResult } = payload.rounds or {}
	local mode: string = payload.mode
		or (
			if payload.daily
				then "DAILY"
				elseif payload.kind == "Party" then "PARTY"
				elseif payload.settings and payload.settings.length == 0 then "RANKED"
				else "CLASSIC"
		)
	-- The server still calls the open-ended climb ENDLESS (it keys the percentile table);
	-- players see it as RANKED everywhere in the UI.
	if mode == "ENDLESS" then
		mode = "RANKED"
	end
	local altitude = Screen.format(payload.altitude) .. "m"
	local root = Screen.frame(parent, {
		Name = "Results",
		Size = UDim2.fromScale(1, 1),
	})
	local backdrop = Screen.backdrop(root, Color3.fromHex("#0B142C"), 0)
	Ui.make("UIGradient", {
		Parent = backdrop,
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.42),
			NumberSequenceKeypoint.new(0.38, 0.55),
			NumberSequenceKeypoint.new(1, 0.35),
		}),
	})
	-- One hanging board: the headline on its sign, everything inside, the buttons over the bottom beam.
	local body = Screen.frame(root, {
		Name = "Board",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Slate,
		BackgroundTransparency = 0,
	})
	Screen.dress(body, "board", {})
	Ui.make("UISizeConstraint", { Parent = body, MaxSize = Vector2.new(640, 640) })

	local content = Screen.frame(body, { Size = UDim2.fromScale(1, 1) })
	local summary = Screen.scroll(content, UDim2.fromScale(1, 1))
	local header =
		Screen.frame(summary, { Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y })
	local stack = Screen.stack(header, nil, 4)
	local prisms = tierStrip(header, rounds)
	if #prisms > 0 then
		local angle = 35
		prismLoops += 1
		local animation = RunService.RenderStepped:Connect(function(dt: number)
			if Screen.reduceMotion then
				return
			end
			angle = (angle + dt * 90) % 360
			for _, prism in prisms do
				prism.Rotation = angle
			end
		end)
		root.Destroying:Once(function()
			animation:Disconnect()
			prismLoops -= 1
		end)
	end
	local headline: string
	if payload.ranked then
		headline = `RANKED 1V1 • VS {string.upper(payload.ranked.opponent or "OPPONENT")}`
	elseif mode == "RANKED" then
		local unit = if payload.prompts == 1 then "PROMPT" else "PROMPTS"
		headline = if payload.prompts
			then `RANKED CLIMB • {Screen.format(payload.prompts)} {unit}`
			else "RANKED CLIMB"
	else
		local score = Screen.format(payload.score)
		headline = if payload.maxScore
			then `{mode} • {score} OF {Screen.format(payload.maxScore)} POINTS`
			else `{mode} • {score} POINTS`
	end
	local sign = Screen.sign(content, headline, { Name = "Headline", MaxTextSize = 21, ZIndex = 4 })
	Screen.hang(body, 56, 24)
	if payload.newBest then
		local title = Screen.row(header, 27)
		title.LayoutOrder = 1
		local tag = Screen.label(title, "NEW BEST", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 2),
			Size = UDim2.fromOffset(96, 23),
			TextColor3 = Theme.Ink,
			BackgroundColor3 = Theme.Gold,
			BackgroundTransparency = 0,
			MaxTextSize = 13,
		})
		Ui.corner(5).Parent = tag
	end
	if payload.ranked then
		RankedUi.result(header, payload.ranked).LayoutOrder = 2
	elseif mode == "PARTY" and payload.standings and #payload.standings > 0 then
		standingsList(header, payload.standings, payload.won == true).LayoutOrder = 2
	end

	local altitudeLabel = Screen.label(header, altitude, {
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 96),
		Font = Theme.Title,
		MaxTextSize = 96,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.4,
		TextScaled = true,
		TextWrapped = false,
	})
	Screen.singleLine(altitudeLabel)
	local function layoutAltitude()
		local height = math.clamp(math.floor(body.AbsoluteSize.Y * 0.14), 48, 84)
		altitudeLabel.Size = UDim2.new(1, 0, 0, height)
	end
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutAltitude)
	layoutAltitude()
	Ui.make("UIGradient", {
		Parent = altitudeLabel,
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromHex("#F4FEFF"), Color3.fromHex("#9BEFF8")),
	})
	Screen.label(
		header,
		if payload.summit
			then "KARMAN SUMMIT"
			else string.upper(Bands.list[Bands.index(payload.altitude)].name),
		{
			LayoutOrder = 4,
			Font = Theme.Title,
			TextColor3 = if payload.summit then Theme.Gold else CYAN,
			TextStrokeTransparency = 0.45,
			MaxTextSize = 20,
		}
	)
	local reward = Screen.frame(header, { LayoutOrder = 5, Size = UDim2.fromOffset(180, 26) })
	Toolbar.symbol(reward, "Feather", Theme.Gold, UDim2.new(0, 14, 0.5, 0))
	Screen.label(reward, `+{Screen.format(payload.feathers)} feathers`, {
		Position = UDim2.fromOffset(30, 0),
		Size = UDim2.new(1, -30, 1, 0),
		Font = Theme.Mono,
		TextColor3 = Theme.Gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 17,
		TextStrokeTransparency = 0.45,
	})

	if payload.percentile ~= nil and payload.percentileZ ~= nil then
		bellCurve(header, payload.percentile, payload.percentileZ).LayoutOrder = 6
	end
	if #rounds > 0 then
		local list = Screen.scroll(summary, UDim2.fromScale(1, 0))
		list.Name = "AnswerList"
		Screen.stack(list, nil, 3)
		local shown = math.min(#rounds, ANSWER_BATCH_SIZE)
		answerRows(list, rounds, 1, shown, prisms)
		if shown < #rounds then
			local more: TextButton
			more = Screen.button(list, "LOAD MORE ANSWERS", function()
				local last = math.min(#rounds, shown + ANSWER_BATCH_SIZE)
				answerRows(list, rounds, shown + 1, last, prisms)
				shown = last
				if shown == #rounds then
					more:Destroy()
				end
			end, { LayoutOrder = #rounds + 1, Size = UDim2.new(1, -8, 0, 44) })
		end
		local toggle: TextButton
		toggle = Screen.button(header, "▼ HIDE ANSWERS", function()
			list.Visible = not list.Visible
			toggle.Text = if list.Visible then "▼ HIDE ANSWERS" else "▶ SHOW ANSWERS"
		end, { LayoutOrder = 7, Size = UDim2.fromOffset(200, 44) })
		local function layoutAnswers()
			local y = stack.AbsoluteContentSize.Y + 4
			list.Position = UDim2.fromOffset(0, y)
			list.Size = UDim2.new(1, 0, 0, math.max(152, summary.AbsoluteSize.Y - y))
		end
		stack:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(layoutAnswers)
		summary:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutAnswers)
		layoutAnswers()
	end

	local actions =
		Screen.frame(content, { Name = "Actions", AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 4 })
	local buttons: { GuiObject } = {}
	if again then
		local climb = Screen.button(actions, "CLIMB AGAIN", again, { Cue = "ui_primary_btn" })
		Screen.accent(climb, PINK)
		climb.TextColor3 = Color3.new(1, 1, 1)
		Toolbar.mark(climb, "again", 2)
		table.insert(buttons, climb)
	end
	local share = Screen.button(actions, "SHARE", function()
		showShare(
			menus or body,
			content,
			shareText(mode, altitude, payload.percentile, rounds, payload.spoilerSafe == true)
		)
	end)
	Toolbar.mark(share, "share", 2)
	table.insert(buttons, share)
	local menu = Screen.button(actions, "MENU", home, { Cue = "ui_back_close" })
	Toolbar.mark(menu, "home", 2)
	table.insert(buttons, menu)
	Screen.columns(actions, buttons, 12)

	local function place()
		local size = root.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local cell = math.max(2, Screen.cell())
		local beam = 8 * cell
		local signH = if cell == 3 then 46 else 32
		local above = beam // 2 + signH // 2 + cell
		local below = beam // 2 + ACTIONS // 2 + 2 * cell
		body.Size = UDim2.new(1, -2 * beam - 20, 1, -above - below - 8)
		body.Position = UDim2.new(0.5, 0, 0.5, (above - below) // 2)
		local wide = math.min(640, size.X - 2 * beam - 20)
		sign.Size =
			UDim2.fromOffset(math.min(wide - 40, 60 + #headline * (if cell == 3 then 15 else 12)), signH)
		sign.Position = UDim2.new(0.5, 0, 0, -beam // 2)
		local head = signH // 2 - beam // 2 + cell + 2
		local foot = ACTIONS // 2 - beam // 2 + 2 * cell
		summary.Position = UDim2.fromOffset(5 * cell, head)
		summary.Size = UDim2.new(1, -10 * cell, 1, -head - foot)
		actions.Position = UDim2.new(0.5, 0, 1, beam // 2)
		actions.Size = UDim2.new(1, -8 * cell, 0, ACTIONS)
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	place()
	return root
end

function Results.activePrismLoops(): number
	return prismLoops
end

return Results
