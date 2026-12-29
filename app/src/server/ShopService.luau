--!strict

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)

type Item = { id: string, price: number, vip: boolean?, forSale: boolean? }
local catalog: { [string]: { Item } } = {
	Skin = Config.Skins :: any,
	Mascot = Config.Mascots :: any,
	Emote = Config.Emotes :: any,
}
local ShopService = {}

local function find(kind: any, id: any): Item?
	if type(kind) ~= "string" or #kind > 10 or type(id) ~= "string" or #id > 40 then
		return nil
	end
	local list = catalog[kind]
	if not list then
		return nil
	end
	for _, item in list do
		if item.id == id then
			return item
		end
	end
	return nil
end

local function owned(data: DataService.Data, kind: string): { string }
	return if kind == "Skin"
		then data.ownedSkins
		elseif kind == "Mascot" then data.ownedMascots
		else data.ownedEmotes
end

function ShopService.equip(player: Player, kind: any, id: any)
	local data, item = DataService.get(player), find(kind, id)
	if
		not data
		or not item
		or not DataService.hatched(player)
		or not table.find(owned(data, kind), item.id)
	then
		return
	end
	if kind == "Emote" then
		-- Emotes toggle in and out of the quick bar instead of being worn.
		local slot = table.find(data.emoteBar, item.id)
		if slot then
			table.remove(data.emoteBar, slot)
		elseif #data.emoteBar < Config.EmoteBarSize then
			table.insert(data.emoteBar, item.id)
		else
			Remotes.Notice:FireClient(
				player,
				`Your bar holds {Config.EmoteBarSize} emotes. Remove one first.`
			)
		end
	elseif kind == "Skin" then
		data.equippedSkin = item.id
	else
		data.equippedMascot = item.id
	end
	DataService.sendProfile(player)
end

function ShopService.buy(player: Player, kind: any, id: any)
	local data, item = DataService.get(player), find(kind, id)
	if not data or not item or item.vip then
		return
	end
	if not DataService.hatched(player) then
		Remotes.Notice:FireClient(player, "Hatch your egg to open the shop.")
		return
	end
	if data.pendingTrade then
		Remotes.Notice:FireClient(player, "Your trade is still being saved. Try again in a moment.")
		return
	end
	if item.forSale == false then
		Remotes.Notice:FireClient(player, "That one isn't for sale yet.")
		return
	end
	local inventory = owned(data, kind)
	if table.find(inventory, item.id) then
		return
	end
	if data.feathers < item.price then
		Remotes.Notice:FireClient(player, "Not enough Feathers yet")
		return
	end
	data.feathers -= item.price
	table.insert(inventory, item.id)
	ShopService.equip(player, kind, id)
end

return ShopService
