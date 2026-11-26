--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Preview = require(script.Parent.Parent.Preview)

local Inventory = {}

function Inventory.open(parent: Instance, profile: { [string]: any }, close: () -> ())
	local modal, body = Screen.modal(parent, "Your mascot", close)
	local coins =
		Screen.label(body, "", { TextColor3 = Theme.Gold, TextXAlignment = Enum.TextXAlignment.Left })
	local scroll = Screen.scroll(body, UDim2.new(1, 0, 1, -28), UDim2.fromOffset(0, 28))
	Screen.stack(scroll, 5, 8)
	Screen.label(scroll, "Daily streak", { TextXAlignment = Enum.TextXAlignment.Left })
	local days = Screen.row(scroll, 50)
	local tiles: { GuiObject } = {}
	for day = 1, 7 do
		local tile = Screen.panel(days, {}, Theme.PanelDeep)
		Screen.label(
			tile,
			if day == 3 or day == 7 then "★" else "•",
			{ TextColor3 = Theme.Gold, Size = UDim2.fromScale(1, 0.5) }
		)
		Screen.label(tile, tostring(day), {
			Font = Theme.Mono,
			Size = UDim2.fromScale(1, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			MaxTextSize = 14,
		})
		tiles[day] = tile
	end
	Screen.columns(days, tiles, 4)

	local buttons: { { button: TextButton, label: TextLabel, id: string, kind: string, price: number, vip: boolean } } =
		{}
	for _, kind in { "Mascot", "Skin" } do
		Screen.label(
			scroll,
			if kind == "Skin" then "Balloon skins" else "Mascots",
			{ TextXAlignment = Enum.TextXAlignment.Left }
		)
		local catalog = (if kind == "Skin" then Config.Skins else Config.Mascots) :: { any }
		for i = 1, #catalog, 2 do
			local row = Screen.row(scroll, 60)
			local columns: { GuiObject } = {}
			for j = i, math.min(i + 1, #catalog) do
				local item = catalog[j]
				local button = Screen.button(row, "", function()
					if item.vip and profile.pendingMascot then
						return
					end
					local owned = profile[if kind == "Skin" then "ownedSkins" else "ownedMascots"] or {}
					if table.find(owned, item.id) then
						Remotes.Equip:FireServer(kind, item.id)
					elseif item.vip then
						Remotes.Product:FireServer("TungTungSahurMascot")
					else
						Remotes.Buy:FireServer(kind, item.id)
					end
				end)
				Preview.add(button, modal, kind, item.id, UDim2.fromOffset(27, 32))
				local props = {
					TextXAlignment = Enum.TextXAlignment.Left,
					Size = UDim2.new(1, -61, 0, 24),
					Position = UDim2.fromOffset(57, 4),
				}
				Screen.label(button, item.name or item.id, props)
				local label = Screen.label(button, "", {
					TextXAlignment = Enum.TextXAlignment.Left,
					Position = UDim2.fromOffset(57, 29),
					Size = UDim2.new(1, -61, 0, 23),
					MaxTextSize = 13,
					TextColor3 = Theme.MutedOnDark,
				})
				table.insert(buttons, {
					button = button,
					label = label,
					id = item.id,
					kind = kind,
					price = item.price,
					vip = item.vip == true,
				})
				table.insert(columns, button)
			end
			Screen.columns(row, columns)
		end
	end

	local function update(latest: { [string]: any })
		profile = latest
		coins.Text = Screen.format(profile.coins or 0) .. " coins"
		local streak = math.min(profile.streak or 0, 7)
		for day, tile in tiles do
			(tile :: Frame).BackgroundColor3 = if day <= streak then Theme.GoldEdge else Theme.PanelDeep
		end
		for _, item in buttons do
			local isSkin = item.kind == "Skin"
			local equipped = profile[if isSkin then "equippedSkin" else "equippedMascot"] == item.id
			local owned = table.find(profile[if isSkin then "ownedSkins" else "ownedMascots"] or {}, item.id)
				~= nil
			item.label.Text = if equipped
				then "Equipped"
				elseif item.vip and profile.pendingMascot then "Pending..."
				elseif owned then "Equip"
				elseif item.vip then "Robux"
				else "Locked · " .. item.price .. " coins"
			local stroke = item.button:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if equipped then Theme.Gold else Theme.Ink
			end
		end
	end
	update(profile)
	return modal, update
end

return Inventory
