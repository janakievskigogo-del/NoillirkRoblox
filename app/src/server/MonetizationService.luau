--!strict
-- The sole Noillirk MarketplaceService.ProcessReceipt handler.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)

local MonetizationService = {}
local mascotPass = "TungTungSahur"
local mascotProduct = "TungTungSahurMascot"

local productNames: { [number]: string } = {}
for name, id in Config.Products do
	if id ~= 0 then
		productNames[id] = name
	end
end

local function processReceipt(
	info: { PlayerId: number, ProductId: number, PurchaseId: string, CurrencySpent: number }
): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local product = productNames[info.ProductId]
	if not player or not product or not DataService.waitForSaveableProfile(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not DataService.receipt(player, info.PurchaseId, product, info.CurrencySpent) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- What a pass cost goes on the ROBUX SPENT board, once. Owning it is asked of Roblox: the purchase event alone can be
-- faked, and whoever made the passes owns them without paying.
local function countPass(player: Player, name: string, id: number)
	if player.UserId == game.CreatorId or not DataService.waitForSaveableProfile(player) then
		return
	end
	local record = DataService.tops(player)
	if not record or record.passes[name] then
		return
	end
	local ok, info = pcall(function()
		local owns = MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
		return if owns then MarketplaceService:GetProductInfoAsync(id, Enum.InfoType.GamePass) else nil
	end)
	local price = if ok and type(info) == "table" then info.PriceInRobux else nil
	if type(price) == "number" then
		DataService.passSpent(player, name, price)
	end
end

local function checkPasses(player: Player)
	for name, id in Config.GamePasses do
		if id ~= 0 then
			local ok, owns =
				pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
			if ok and owns then
				DataService.setPass(player, name)
				task.spawn(countPass, player, name, id)
			end
		end
	end
end

function MonetizationService.request(player: Player, name: any)
	if type(name) ~= "string" or #name > 32 then
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end
	local isMascot = name == mascotPass or name == mascotProduct
	if isMascot and (DataService.pendingMascot(player) or table.find(data.ownedMascots, mascotPass)) then
		return
	end
	local productId = Config.Products[name]
	local passId = Config.GamePasses[name]
	local studioTest = RunService:IsStudio() and Config.StudioFreePurchases
	if ((productId and productId ~= 0) or (passId and passId ~= 0)) and not DataService.canSave(player) then
		return
	end
	if productId then
		if (data.tokens[name] or 0) > 0 then
			local message = if name == "ReInflateRevive"
				then "Re-Inflate is ready for your last balloon"
				else "Use this boost before submitting a guess"
			Remotes.Notice:FireClient(player, message)
		elseif productId ~= 0 then
			if isMascot then
				DataService.setPendingMascot(player, name)
				local id = Config.GamePasses.TungTungSahur
				local ok, owns = false, false
				if id ~= 0 then
					ok, owns =
						pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
				end
				if DataService.pendingMascot(player) ~= name then
					return
				end
				if not ok or not DataService.canSave(player) then
					DataService.setPendingMascot(player, nil)
					Remotes.Notice:FireClient(
						player,
						"Could not verify the mascot purchase. Please try again later."
					)
					return
				end
				if owns then
					DataService.setPass(player, mascotPass)
					return
				end
			end
			local ok = pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, productId)
			if not ok and isMascot then
				DataService.setPendingMascot(player, nil)
			end
		elseif studioTest then
			DataService.grantProduct(data, name)
			DataService.sendProfile(player)
			Remotes.Notice:FireClient(player, "Studio test purchase granted")
		else
			Remotes.Notice:FireClient(player, "Not on sale yet")
		end
	elseif passId and not DataService.hasPass(player, name) then
		if passId ~= 0 then
			if isMascot then
				DataService.setPendingMascot(player, name)
			end
			local ok = pcall(MarketplaceService.PromptGamePassPurchase, MarketplaceService, player, passId)
			if not ok and isMascot then
				DataService.setPendingMascot(player, nil)
			end
		elseif studioTest then
			DataService.setPass(player, name)
			Remotes.Notice:FireClient(player, "Studio test purchase granted")
		else
			Remotes.Notice:FireClient(player, "Not on sale yet")
		end
	end
end

function MonetizationService.start()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, bought)
		if not bought and productNames[productId] == mascotProduct then
			local player = Players:GetPlayerByUserId(userId)
			if player and DataService.pendingMascot(player) == mascotProduct then
				DataService.setPendingMascot(player, nil)
			end
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		if
			not bought
			and passId == Config.GamePasses.TungTungSahur
			and DataService.pendingMascot(player) == mascotPass
		then
			DataService.setPendingMascot(player, nil)
		end
		if not bought or passId == 0 then
			return
		end
		for name, id in Config.GamePasses do
			if id == passId then
				DataService.setPass(player, name)
				task.spawn(countPass, player, name, id)
			end
		end
	end)
	Players.PlayerAdded:Connect(checkPasses)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPasses, player)
	end
end

return MonetizationService
