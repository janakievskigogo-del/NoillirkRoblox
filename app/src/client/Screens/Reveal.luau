--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Theme = require(Shared.Theme)
local Remotes = require(Shared.Remotes)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

local Reveal = {}

function Reveal.create(parent: Instance, payload: { [string]: any })
	local root = Screen.panel(
		parent,
		{ Name = "Reveal", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(1, -110, 0, 430) },
		Theme.GoldEdge
	)
	Ui.make("UISizeConstraint", { MaxSize = Vector2.new(675, 490), Parent = root })
	local scroll = Screen.scroll(root, UDim2.new(1, -12, 1, -62), UDim2.fromOffset(6, 7))
	Screen.stack(scroll, 5, 7)
	local picked = payload.rank and payload.board[payload.rank]
	local title = if payload.outcome == "top"
		then (if payload.settings.scoring == "Rare" then "Rare Find!" else "Top Answer!")
		elseif picked then "On the Board"
		elseif payload.outcome == "passed" then "Passed"
		elseif payload.outcome == "timeout" then "Time’s Up"
		else "Not Listed"
	Screen.label(scroll, payload.tier or title, {
		Font = Theme.Title,
		TextColor3 = if picked then Theme.Gold else Theme.InkOnDark,
		Size = UDim2.new(1, 0, 0, 34),
		MaxTextSize = 29,
	})
	Screen.label(
		scroll,
		payload.text,
		{ TextWrapped = true, Size = UDim2.new(1, 0, 0, 39), MaxTextSize = 17 }
	)
	local delta = Screen.row(scroll, 28)
	Screen.columns(delta, {
		Screen.label(
			delta,
			"+" .. Screen.format(payload.lift) .. "m",
			{ Font = Theme.Mono, TextColor3 = Theme.Gold }
		),
		Screen.label(
			delta,
			"Now at " .. Screen.format(payload.altitude) .. "m",
			{ Font = Theme.Mono, TextColor3 = Theme.Mint }
		),
	})
	local rankBar =
		Screen.panel(scroll, { Size = UDim2.new(1, -6, 0, 27), ClipsDescendants = true }, Theme.PanelDeep)
	rankBar.BackgroundColor3 = Theme.PanelDeep
	Screen.frame(rankBar, {
		Size = UDim2.fromScale(if picked then 1 - (payload.rank - 1) / #payload.board else 0, 1),
		BackgroundTransparency = 0.73,
		BackgroundColor3 = Theme.Mint,
	})
	Screen.label(
		rankBar,
		if picked
			then `Rank {payload.rank}/{#payload.board} · +{Screen.format(payload.gained)} pts`
			else (if payload.saved
				then "Re-Inflate saved your climb"
				elseif payload.usedReserve then "Reserve balloon saved your climb"
				elseif payload.fell then "Back to Fernhollow"
				else "0 pts"),
		{ Size = UDim2.fromScale(1, 1), MaxTextSize = 15 }
	)

	if picked then
		local names = picked.names :: { string }
		Screen.label(
			scroll,
			`{#names} of {payload.participants} players said {picked.text}`,
			{ MaxTextSize = 16, TextColor3 = Theme.Mint }
		)
		if #names > 0 then
			local row = Screen.row(scroll, 23)
			local chips: { GuiObject } = {}
			for i = 1, math.min(4, #names) do
				local chip = Screen.panel(row, {}, Theme.PanelDeep)
				chip.BackgroundColor3 = Theme.PanelDeep
				Screen.label(chip, names[i], { MaxTextSize = 12, Size = UDim2.fromScale(1, 1) })
				table.insert(chips, chip)
			end
			if #names > 4 then
				table.insert(chips, Screen.label(row, "+" .. tostring(#names - 4), { MaxTextSize = 12 }))
			end
			Screen.columns(row, chips, 4)
		end
	end
	for _, answer in payload.board :: { any } do
		local match = answer.rank == payload.rank
		local row = Screen.panel(
			scroll,
			{ Size = UDim2.new(1, -6, 0, 26) },
			if match then Theme.GoldEdge else Theme.PanelDeep
		)
		row.BackgroundColor3 = Theme.PanelDeep
		local bar = Screen.frame(row, {
			Size = UDim2.fromScale(answer.share / math.max(1, payload.board[1].share), 1),
			BackgroundTransparency = if match then 0.65 else 0.87,
			BackgroundColor3 = if match then Theme.Gold else Theme.PanelEdge,
		})
		Ui.corner(5).Parent = bar
		Screen.label(row, `{if match then "◆" else " "}  {answer.rank}. {answer.text}`, {
			Position = UDim2.fromOffset(6, 0),
			Size = UDim2.new(1, -70, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if match then Theme.Gold else Theme.InkOnDark,
			MaxTextSize = 15,
		})
		Screen.label(row, tostring(answer.share) .. "%", {
			Font = Theme.Mono,
			MaxTextSize = 13,
			Position = UDim2.new(1, -51, 0, 0),
			Size = UDim2.fromOffset(44, 26),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
	end

	local nextButton: TextButton? = nil
	local countdown: TextLabel? = nil
	if payload.kind == "Solo" and not payload.finished then
		local advance = Screen.button(root, "Next", function()
			if workspace:GetServerTimeNow() >= payload.endsAt then
				Remotes.Next:FireServer(payload.promptId)
			end
		end, { Position = UDim2.new(0, 9, 1, -51), Size = UDim2.new(1, -18, 0, 44), Visible = false })
		nextButton = advance
		Screen.accent(advance, Theme.Gold)
		if payload.total == 0 then
			advance.Size = UDim2.new(0.5, -13, 0, 44)
			Screen.button(root, "Finish run", function()
				Remotes.Finish:FireServer(payload.promptId)
			end, { Position = UDim2.new(0.5, 4, 1, -51), Size = UDim2.new(0.5, -13, 0, 44) })
		end
	else
		countdown = Screen.label(root, "", {
			Position = UDim2.new(0, 8, 1, -49),
			Size = UDim2.new(1, -16, 0, 44),
			Font = Theme.Mono,
			TextColor3 = Theme.MutedOnDark,
		})
	end

	return {
		root = root,
		update = function()
			local remaining = math.max(0, payload.endsAt - workspace:GetServerTimeNow())
			if nextButton then
				nextButton.Visible = remaining <= 0
			elseif countdown then
				local label = if payload.finished then "Results" else "Next prompt"
				countdown.Text = `{label} in {math.ceil(remaining)}s`
			end
		end,
		layout = function(width: number, height: number, top: number, bottom: number)
			local narrow = width < 640
			local y = top + (if narrow then 128 else 92)
			root.Size = UDim2.new(
				1,
				if narrow then -93 else -230,
				0,
				math.max(110, height - y - math.max(15, bottom))
			)
			root.Position = UDim2.new(0.5, if narrow then -32 else -45, 0, y)
		end,
	}
end

return Reveal
