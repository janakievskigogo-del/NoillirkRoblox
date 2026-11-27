--!strict
-- Noillirk shop pop-up: balloon skins, card themes and boosts.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Remotes = require(Shared.Remotes)
local Preview = require(script.Parent.Preview)
local Screen = require(script.Parent.Screen)
local redeem = (Remotes.Product.Parent :: Folder):WaitForChild("Redeem") :: RemoteEvent

local Shop = {}

local holder: Frame
local body: Frame
local list: ScrollingFrame
local pages: { [string]: { list: ScrollingFrame, refreshers: { () -> () } } } = {}
local tab = "Mascots"
local profile: { [string]: any }? = nil
local round: { roomId: number, promptId: string }?

local BOOSTS = {
	{
		id = "ExtraBalloon",
		name = "Extra Balloon",
		blurb = "Endless: a reserve balloon saves your last one, once per climb",
		pass = true,
	},
	{ id = "DoubleCoins", name = "2x Coins", blurb = "Double every coin you earn", pass = true },
	{
		id = "ReInflateRevive",
		name = "Re-Inflate",
		blurb = "Get back in the air once after you fall",
		pass = false,
	},
	{ id = "HintPeek", name = "Hint Peek", blurb = "See the top 5 answers for one round", pass = false },
	{
		id = "SkipPrompt",
		name = "Skip Prompt",
		blurb = "Skip your current guess without losing a balloon",
		pass = false,
	},
}

type Action = () -> ()
local refreshers: { () -> () } = {}
local tabButtons: { [string]: TextButton } = {}

local function row(
	kind: string,
	id: string,
	name: string,
	blurb: string,
	status: () -> (string, boolean),
	onClick: Action
)
	local card =
		Screen.panel(list, { Size = UDim2.new(1, -8, 0, if blurb == "" then 64 else 84) }, Theme.PromptEdge)
	Preview.add(card, list, kind, id, UDim2.fromOffset(32, 28))
	Screen.label(card, name, {
		Position = UDim2.fromOffset(65, 5),
		Size = UDim2.new(1, -169, 0, 44),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 18,
	})
	if blurb ~= "" then
		Screen.label(card, blurb, {
			Position = UDim2.fromOffset(9, 52),
			Size = UDim2.new(1, -18, 0, 28),
			TextWrapped = true,
			TextColor3 = Theme.MutedOnDark,
			MaxTextSize = 14,
		})
	end
	local button = Screen.button(card, "", onClick, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 6),
		Size = UDim2.fromOffset(88, 44),
	})
	local function refresh()
		local action, enabled = status()
		button.Text = action
		button.Interactable = enabled
		Screen.buttonColors(
			button,
			if enabled then Theme.Gold else Theme.PanelDeep,
			if enabled then Theme.Ink else Theme.InkOnDark
		)
		local edge = card:FindFirstChildOfClass("UIStroke")
		if edge then
			edge.Color = if action == "Equipped" then Theme.Gold else Theme.PromptEdge
		end
	end
	table.insert(refreshers, refresh)
	refresh()
end

local function render()
	for _, page in pages do
		page.list.Visible = false
	end
	for name, button in tabButtons do
		Screen.buttonColors(
			button,
			if name == tab then Theme.Gold else Theme.PanelDeep,
			if name == tab then Theme.Ink else Theme.InkOnDark
		)
	end
	local page = pages[tab]
	if page then
		list, refreshers = page.list, page.refreshers
		list.Visible = true
		for _, refresh in refreshers do
			refresh()
		end
		return
	end
	list = Screen.scroll(body, UDim2.new(1, 0, 1, -52), UDim2.fromOffset(0, 52))
	Screen.stack(list, 4, 8)
	refreshers = {}
	pages[tab] = { list = list, refreshers = refreshers }
	if tab == "Boosts" then
		for _, boost in BOOSTS do
			local function tokens(): number
				return if profile then (profile.tokens or {})[boost.id] or 0 else 0
			end
			local function use(): boolean
				return round ~= nil and tokens() > 0 and boost.id ~= "ReInflateRevive"
			end
			row("Boost", boost.id, boost.name, boost.blurb, function()
				if profile and (profile.passes or {})[boost.id] then
					return "Owned", false
				end
				if use() then
					return string.format("Use (%d)", tokens()), true
				end
				if tokens() > 0 then
					return string.format("Have %d", tokens()), false
				end
				return "Get", profile ~= nil
			end, function()
				local context = round
				if use() and context then
					redeem:FireServer(boost.id, context.roomId, context.promptId)
				else
					Remotes.Product:FireServer(boost.id)
				end
			end)
		end
	else
		local kind = if tab == "Mascots" then "Mascot" elseif tab == "Skins" then "Skin" else "Theme"
		local catalog = (
			if kind == "Mascot" then Config.Mascots elseif kind == "Skin" then Config.Skins else Config.Themes
		) :: { any }
		for _, item in catalog do
			local ownedKey = "owned" .. tab
			local function owns(): boolean
				return profile ~= nil and table.find(profile[ownedKey] or {}, item.id) ~= nil
			end
			row(kind, item.id, item.name or item.id, "", function()
				if item.vip and profile and profile.pendingMascot then
					return "Pending...", false
				end
				if profile and profile["equipped" .. kind] == item.id then
					return "Equipped", false
				end
				return if owns()
					then "Equip"
					elseif item.vip then "Robux"
					else tostring(item.price) .. " coins",
					profile ~= nil
			end, function()
				if owns() then
					Remotes.Equip:FireServer(kind, item.id)
				elseif item.vip then
					Remotes.Product:FireServer(item.id)
				else
					Remotes.Buy:FireServer(kind, item.id)
				end
			end)
		end
	end
end

function Shop.build(parent: Frame, onClose: () -> ())
	holder, body = Screen.modal(parent, "Shop", function()
		Shop.close()
		onClose()
	end, Vector2.new(540, 600))
	holder.Name = "Shop"
	holder.Visible = false

	local tabs = Screen.row(body, 44)
	local buttons: { GuiObject } = {}
	for _, name in { "Mascots", "Skins", "Themes", "Boosts" } do
		local button = Screen.button(tabs, name, function()
			if tab ~= name then
				tab = name
				render()
			end
		end)
		tabButtons[name] = button
		table.insert(buttons, button)
	end
	Screen.columns(tabs, buttons)
end

function Shop.open(section: string?, context: { roomId: number, promptId: string }?)
	tab = section or "Mascots"
	round = context
	holder.Visible = true
	render()
end

function Shop.isOpen(): boolean
	return holder.Visible
end

function Shop.close()
	if pages[tab] then
		pages[tab].list.Visible = false
	end
	holder.Visible = false
	round = nil
end

function Shop.refresh(p: { [string]: any })
	profile = p
	if holder.Visible then
		for _, refresh in refreshers do
			refresh()
		end
	end
end

return Shop
