--!strict
-- Noillirk profiles. Real receipts are acknowledged only after an atomic DataStore write.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Ranked = require(Shared.Ranked)
local PromptDeck = require(script.Parent.PromptDeck)

type Lock = { jobId: string, time: number }
-- Today's Daily climb. `round` counts prompts already shown, so leaving never rerolls one.
export type DailyProgress = {
	day: number,
	round: number,
	score: number,
	altitude: number,
	bestBeforeRun: number?,
	perkMascot: string?,
	perkTier: string?,
	cushionUsed: boolean,
	feathers: number,
	done: boolean,
	tierCounts: { [string]: number },
}

export type Data = {
	feathers: number,
	legacyCoins: number, -- the pre-Feathers balance, kept so the migration can be audited or reversed
	schema: number,
	bestAltitude: number,
	bestCrowd: number,
	bestRare: number,
	totalWins: number,
	daysPlayed: number,
	streak: number,
	lastPlayDay: number,
	ownedSkins: { string },
	equippedSkin: string,
	ownedMascots: { string },
	equippedMascot: string,
	ownedThemes: { string },
	equippedTheme: string,
	ownedEmotes: { string },
	emoteBar: { string },
	settings: { sfx: boolean, reduceMotion: boolean, tradeRequests: boolean },
	tokens: { [string]: number },
	processedReceipts: { [string]: boolean },
	daily: DailyProgress,
	ranked: Ranked.Record,
	-- Prompt ids this player has been dealt, newest last (PromptDeck.HISTORY max), so prompts stay fresh
	-- across runs, rooms and sessions. Server-only: never sent to the client.
	recentPrompts: { number },
	lastWriteId: string?,
	lock: Lock?,
}

type Receipt = { id: string, product: string }
type Write = { id: string, snapshot: Data, receipt: Receipt?, final: boolean }
type Profile = {
	data: Data,
	canSave: boolean,
	busy: boolean,
	closing: boolean,
	pending: Write?,
	pendingMascot: string?,
	seasonClaim: Ranked.Claim?, -- shown once in the client, kept until it acknowledges
}

local DataService = { onLoad = function() end, onRemoving = function(_player: Player) end }
local profiles: { [Player]: Profile } = {}
local passes: { [Player]: { [string]: boolean } } = {}
local loading: { [Player]: boolean } = {}
local owners: { [number]: Player } = {}
local store: DataStore? = nil
local shutdownDeadline: number?
local studioOffline = RunService:IsStudio() and not Config.StudioSaves
local jobId = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)
local lockLifetime = 30 * 60
local RETIRED_MASCOTS: { [string]: { price: number, rarity: string } } = {
	PaperPlane = { price = 25000, rarity = "KITE" },
	FlyingSquirrel = { price = 15000, rarity = "TREETOP" },
}

local function numberOr(value: any, fallback: number): number
	return if type(value) == "number"
			and value >= 0
			and value < math.huge
		then math.floor(value)
		else fallback
end

local function owned(value: any, free: string): { string }
	local result = { free }
	if type(value) == "table" then
		for _, id in value do
			if type(id) == "string" and #id <= 40 and not table.find(result, id) then
				table.insert(result, id)
			end
		end
	end
	return result
end

local function equipped(value: any, catalog: { string }): string
	return if type(value) == "string" and table.find(catalog, value) then value else catalog[1]
end

local function migrate(raw: any): Data
	if type(raw) ~= "table" then
		raw = {}
	end
	local mascots = { Config.Mascots[1].id }
	local refund = 0
	if type(raw.ownedMascots) == "table" then
		for index, item in Config.Mascots do
			if index > 1 and table.find(raw.ownedMascots, item.id) then
				table.insert(mascots, item.id)
			end
		end
		-- The persisted list excludes retired IDs, so a saved refund cannot be applied again.
		for id, retired in RETIRED_MASCOTS do
			if table.find(raw.ownedMascots, id) then
				refund += retired.price
			end
		end
	end
	local skins, themes = owned(raw.ownedSkins, "Sunrise"), owned(raw.ownedThemes, "Parchment")
	-- Emotes: free ones always owned; others only if they still exist in the catalog.
	local emotes, bar = {}, {}
	for _, emote in Config.Emotes do
		if
			emote.price == 0 or (type(raw.ownedEmotes) == "table" and table.find(raw.ownedEmotes, emote.id))
		then
			table.insert(emotes, emote.id)
		end
	end
	if type(raw.emoteBar) == "table" then
		for _, id in raw.emoteBar do
			if #bar < Config.EmoteBarSize and table.find(emotes, id) and not table.find(bar, id) then
				table.insert(bar, id)
			end
		end
	else
		for i = 1, math.min(Config.EmoteBarSize, #emotes) do
			bar[i] = emotes[i]
		end
	end
	local tokens, receipts = {}, {}
	for product in Config.Products do
		tokens[product] = if type(raw.tokens) == "table" then numberOr(raw.tokens[product], 0) else 0
	end
	if type(raw.processedReceipts) == "table" then
		for key, value in raw.processedReceipts do
			if type(key) == "string" and value == true then
				receipts[key] = true
			elseif type(key) == "number" and type(value) == "string" then
				receipts[value] = true
			end
		end
	end
	local lastPlayDay = numberOr(raw.lastPlayDay, 0)
	local streak = numberOr(raw.streak, 0)
	local settings = if type(raw.settings) == "table" then raw.settings else {}
	local rawDaily = if type(raw.daily) == "table" then raw.daily else {}
	local perkMascot = if type(rawDaily.perkMascot) == "string" then rawDaily.perkMascot else nil
	local retired = perkMascot and RETIRED_MASCOTS[perkMascot]
	local perkTier = if type(rawDaily.perkTier) == "string" then rawDaily.perkTier else nil
	if retired then
		perkMascot = nil
		if rawDaily.done ~= true then
			perkTier = retired.rarity
		end
	end
	local dailyCounts = {}
	if type(rawDaily.tierCounts) == "table" then
		for name, count in rawDaily.tierCounts do
			if type(name) == "string" and #name <= 20 then
				dailyCounts[name] = numberOr(count, 0)
			end
		end
	end
	-- Schema 2 replaced Sky Coins with Feathers. A pre-2 balance converts once, then stays in legacyCoins.
	local legacyCoins, feathers
	if numberOr(raw.schema, 1) >= 2 then
		legacyCoins, feathers = numberOr(raw.legacyCoins, 0), numberOr(raw.feathers, 0)
	else
		legacyCoins = numberOr(raw.coins, 0)
		feathers = legacyCoins * Config.FeathersPerCoin
	end
	return {
		feathers = feathers + refund,
		legacyCoins = legacyCoins,
		schema = 2,
		bestAltitude = numberOr(raw.bestAltitude, 0),
		bestCrowd = numberOr(raw.bestCrowd, 0),
		bestRare = numberOr(raw.bestRare, 0),
		totalWins = numberOr(raw.totalWins, 0),
		daysPlayed = numberOr(raw.daysPlayed, if lastPlayDay > 0 then math.max(1, streak) else 0),
		streak = streak,
		lastPlayDay = lastPlayDay,
		ownedSkins = skins,
		equippedSkin = equipped(raw.equippedSkin, skins),
		ownedMascots = mascots,
		equippedMascot = equipped(raw.equippedMascot, mascots),
		ownedThemes = themes,
		equippedTheme = equipped(raw.equippedTheme, themes),
		ownedEmotes = emotes,
		emoteBar = bar,
		settings = {
			sfx = settings.sfx ~= false,
			reduceMotion = settings.reduceMotion == true,
			tradeRequests = settings.tradeRequests == true,
		},
		tokens = tokens,
		processedReceipts = receipts,
		daily = {
			day = numberOr(rawDaily.day, 0),
			round = math.min(numberOr(rawDaily.round, 0), 100),
			score = numberOr(rawDaily.score, 0),
			altitude = numberOr(rawDaily.altitude, 0),
			bestBeforeRun = if type(rawDaily.bestBeforeRun) == "number"
				then numberOr(rawDaily.bestBeforeRun, 0)
				else nil,
			perkMascot = perkMascot,
			perkTier = perkTier,
			cushionUsed = rawDaily.cushionUsed == true,
			feathers = numberOr(rawDaily.feathers, numberOr(rawDaily.altitude, 0)),
			done = rawDaily.done == true,
			tierCounts = dailyCounts,
		},
		ranked = Ranked.read(raw.ranked, Ranked.seasonKey(os.time())),
		recentPrompts = PromptDeck.sanitize(raw.recentPrompts),
	}
end

DataService.migrate = migrate

local function retry(fn: () -> any): (boolean, any)
	local ok, result
	for attempt = 1, 3 do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		if attempt < 3 then
			task.wait(attempt)
		end
	end
	return false, result
end

local function grantMascot(data: Data, id: string)
	if not table.find(data.ownedMascots, id) then
		table.insert(data.ownedMascots, id)
	end
end

function DataService.grantProduct(data: Data, product: string)
	if product == "TungTungSahurMascot" then
		grantMascot(data, "TungTungSahur")
	else
		data.tokens[product] += 1
	end
end

function DataService.get(player: Player): Data?
	local profile = profiles[player]
	if profile and not profile.closing and (profile.canSave or studioOffline) then
		return profile.data
	end
	return nil
end

function DataService.canSave(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.canSave and not profile.closing and not shutdownDeadline
end

function DataService.grantSummitMascot(player: Player)
	local data = DataService.get(player)
	if data then
		grantMascot(data, "AstralSovereign")
	end
end

function DataService.waitForSaveableProfile(player: Player): boolean
	local deadline = os.clock() + 10
	while
		not studioOffline
		and not shutdownDeadline
		and not profiles[player]
		and loading[player] ~= false
		and player.Parent == Players
	do
		if os.clock() >= deadline then
			break
		end
		task.wait(0.1)
	end
	return DataService.canSave(player)
end

function DataService.hasPass(player: Player, name: string): boolean
	local ownedPasses = passes[player]
	return ownedPasses ~= nil and ownedPasses[name] == true
end

function DataService.sendProfile(player: Player)
	local profile = profiles[player]
	if not profile or player.Parent ~= Players then
		return
	end
	local data = profile.data
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		local feathers = stats:FindFirstChild("Feathers") :: IntValue
		local best = stats:FindFirstChild("Best") :: IntValue
		feathers.Value, best.Value = data.feathers, data.bestAltitude
	end
	local today = math.floor(os.time() / 86400)
	Remotes.Profile:FireClient(player, {
		feathers = data.feathers,
		streak = if data.lastPlayDay >= today - 1 then data.streak else 0,
		bestAltitude = data.bestAltitude,
		totalWins = data.totalWins,
		daysPlayed = data.daysPlayed,
		ownedSkins = data.ownedSkins,
		equippedSkin = data.equippedSkin,
		ownedMascots = data.ownedMascots,
		equippedMascot = data.equippedMascot,
		ownedThemes = data.ownedThemes,
		equippedTheme = data.equippedTheme,
		ownedEmotes = data.ownedEmotes,
		emoteBar = data.emoteBar,
		settings = data.settings,
		tokens = data.tokens,
		-- Status only: never the prompts or answers, so nothing leaks before the day closes.
		daily = {
			round = if data.daily.day == today then data.daily.round else 0,
			done = data.daily.day == today and data.daily.done,
		},
		passes = passes[player] or {},
		pendingMascot = profile.pendingMascot ~= nil,
		saving = profile.canSave,
		ranked = data.ranked,
		seasonClaim = profile.seasonClaim,
	})
end

function DataService.setSetting(player: Player, key: any, enabled: any)
	if (key ~= "sfx" and key ~= "reduceMotion" and key ~= "tradeRequests") or type(enabled) ~= "boolean" then
		return
	end
	local data = DataService.get(player)
	if data and data.settings[key] ~= enabled then
		data.settings[key] = enabled
		DataService.sendProfile(player)
	end
end

function DataService.pendingMascot(player: Player): string?
	local profile = profiles[player]
	return if profile then profile.pendingMascot else nil
end

function DataService.setPendingMascot(player: Player, name: string?)
	local profile = profiles[player]
	if profile and profile.pendingMascot ~= name then
		profile.pendingMascot = name
		DataService.sendProfile(player)
	end
end

function DataService.setPass(player: Player, name: string)
	if player.Parent ~= Players then
		return
	end
	local ownedPasses = passes[player] or {}
	passes[player] = ownedPasses
	ownedPasses[name] = true
	local data = DataService.get(player)
	if data and name == "TungTungSahur" then
		grantMascot(data, "TungTungSahur")
		profiles[player].pendingMascot = nil
	end
	DataService.sendProfile(player)
end

local function persist(player: Player, profile: Profile, activeStore: DataStore, operation: Write): boolean
	local snapshot, receipt = operation.snapshot, operation.receipt
	local confirmed: Data?
	local ok, result = retry(function()
		return activeStore:UpdateAsync(Config.DataKeyPrefix .. player.UserId, function(raw)
			confirmed = nil
			local lock = if type(raw) == "table" then raw.lock else nil
			local ownsLock = type(lock) == "table" and lock.jobId == jobId
			-- A final write may already have released the lock before its response failed.
			if type(raw) == "table" and raw.lastWriteId == operation.id and (ownsLock or operation.final) then
				confirmed = raw
				return nil
			end
			if not ownsLock then
				return nil
			end

			local nextData = table.clone(snapshot)
			nextData.lastWriteId = operation.id
			nextData.lock = if operation.final then nil else { jobId = jobId, time = os.time() }
			if receipt and not snapshot.processedReceipts[receipt.id] then
				nextData.processedReceipts = table.clone(snapshot.processedReceipts)
				nextData.tokens = table.clone(snapshot.tokens)
				nextData.processedReceipts[receipt.id] = true
				nextData.ownedMascots = table.clone(snapshot.ownedMascots)
				DataService.grantProduct(nextData, receipt.product)
			end
			return nextData
		end)
	end)
	if not ok then
		warn("[Noillirk] Profile write will retry:", player.UserId, result)
		return false
	end
	local saved = result or confirmed
	if not saved then
		profile.canSave = false
		warn("[Noillirk] Profile write could not verify session lock:", player.UserId)
		if not profile.closing and player.Parent == Players then
			player:Kick("Your Noillirk profile was opened in another server. Please rejoin.")
		end
		return false
	end
	if receipt then
		local stored = migrate(saved)
		if receipt.product == "TungTungSahurMascot" and table.find(stored.ownedMascots, "TungTungSahur") then
			grantMascot(profile.data, "TungTungSahur")
			profile.pendingMascot = nil
		end
		for name, amount in stored.tokens do
			profile.data.tokens[name] += amount - snapshot.tokens[name]
		end
		profile.data.processedReceipts = stored.processedReceipts
		DataService.sendProfile(player)
	end
	profile.pending = nil
	return true
end

local function write(player: Player, receipt: Receipt?, final: boolean): boolean
	local profile, activeStore = profiles[player], store
	if not profile or not activeStore then
		return false
	end
	while profile.busy and (final or not profile.closing) do
		task.wait(0.05)
	end
	if not profile.canSave or profiles[player] ~= profile or (profile.closing and not final) then
		return false
	end
	profile.busy = true

	-- Keep the same snapshot and operation ID until a response confirms the write.
	local pending = profile.pending
	local saved = not pending or persist(player, profile, activeStore, pending)
	if profile.closing and not final then
		saved = false
	end
	if saved and not (pending and pending.final) then
		local operation: Write = {
			id = HttpService:GenerateGUID(false),
			snapshot = migrate(profile.data),
			receipt = receipt,
			final = final,
		}
		profile.pending = operation
		saved = persist(player, profile, activeStore, operation)
	end
	profile.busy = false
	return saved
end

function DataService.save(player: Player)
	write(player, nil, false)
end

function DataService.receipt(player: Player, id: string, product: string): boolean
	return write(player, { id = id, product = product }, false)
end

local function closeProfile(player: Player)
	local profile = profiles[player]
	if not profile or profile.closing then
		return
	end
	profile.closing = true
	task.spawn(function()
		while profile.canSave and not write(player, nil, true) do
			local deadline = shutdownDeadline
			if deadline and os.clock() >= deadline then
				return
			end
			task.wait(5)
		end
		profiles[player], owners[player.UserId] = nil, nil
	end)
end

local function acquire(player: Player): any
	local activeStore = store or DataStoreService:GetDataStore(Config.DataStoreName)
	store = activeStore
	return activeStore:UpdateAsync(Config.DataKeyPrefix .. player.UserId, function(raw: any): any
		local lock = if type(raw) == "table" then raw.lock else nil
		local time = os.time()
		if
			type(lock) == "table"
			and lock.jobId ~= jobId
			and type(lock.time) == "number"
			and time - lock.time <= lockLifetime
		then
			return nil
		end
		local record: any = if type(raw) == "table" then table.clone(raw) else migrate(nil)
		record.lock = { jobId = jobId, time = time }
		return record
	end)
end

local function load(player: Player)
	if shutdownDeadline or profiles[player] or loading[player] ~= nil then
		return
	end
	loading[player] = true
	local raw: any
	local userId = player.UserId
	local unconfirmed = false
	while not studioOffline and not shutdownDeadline and loading[player] and player.Parent == Players do
		if not owners[userId] or owners[userId] == player then
			owners[userId] = player
			local ok, result = pcall(acquire, player)
			unconfirmed = not ok
			if ok and result then
				raw = result
				break
			elseif not ok then
				warn("[Noillirk] Profile load will retry:", userId, result)
			end
		end
		task.wait(5)
	end
	local ready = loading[player] and player.Parent == Players and not shutdownDeadline
	if not raw and (not studioOffline or not ready) then
		-- An acquisition error may have occurred after the lock was written.
		local activeStore = store
		if unconfirmed and activeStore then
			local ok, result = retry(function()
				return activeStore:UpdateAsync(Config.DataKeyPrefix .. userId, function(record)
					local lock = if type(record) == "table" then record.lock else nil
					if type(lock) == "table" and lock.jobId == jobId then
						local unlocked = table.clone(record)
						unlocked.lock = nil
						return unlocked
					end
					return nil
				end)
			end)
			if not ok then
				warn("[Noillirk] Profile lock release unconfirmed:", userId, result)
			end
		end
		if owners[userId] == player then
			owners[userId] = nil
		end
		loading[player] = nil
		return
	end
	loading[player] = nil
	local data = migrate(raw)
	if studioOffline then
		data.feathers = 1000000
	end
	profiles[player] = { data = data, canSave = raw ~= nil, busy = false, closing = false }
	if not ready then
		closeProfile(player)
		return
	end
	if DataService.hasPass(player, "TungTungSahur") then
		grantMascot(data, "TungTungSahur")
	end
	DataService.rollSeason(player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, name in { "Feathers", "Best" } do
		local stat = Instance.new("IntValue")
		stat.Name, stat.Parent = name, folder
	end
	folder.Parent = player
	DataService.sendProfile(player)
	DataService.onLoad()
end

-- Moves the profile into the current UTC season. The old season's reward is paid inside the same
-- record the next UpdateAsync write stores, and lastRewardedSeason makes a second payout impossible.
function DataService.rollSeason(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local claim = Ranked.rollSeason(profile.data.ranked, Ranked.seasonKey(os.time()))
	if claim then
		profile.data.feathers += claim.feathers
		profile.seasonClaim = claim
		task.defer(DataService.save, player)
	end
end

function DataService.ackSeasonClaim(player: Player)
	local profile = profiles[player]
	if profile and profile.seasonClaim then
		profile.seasonClaim = nil
		DataService.sendProfile(player)
	end
end

function DataService.addFeathers(player: Player, amount: number): number
	local data = DataService.get(player)
	if not data or amount <= 0 then
		return 0
	end
	if DataService.hasPass(player, "DoubleCoins") then
		amount *= 2
	end
	data.feathers += amount
	return amount
end

function DataService.finishRun(
	player: Player,
	mode: string,
	score: number,
	altitude: number,
	won: boolean
): number
	local data = DataService.get(player)
	if not data then
		return 0
	end
	data.bestAltitude = math.max(data.bestAltitude, altitude)
	if mode == "Crowd" then
		data.bestCrowd = math.max(data.bestCrowd, score)
	else
		data.bestRare = math.max(data.bestRare, score)
	end
	if won then
		data.totalWins += 1
	end
	local today = math.floor(os.time() / 86400)
	if data.lastPlayDay == today then
		return 0
	end
	data.streak = if data.lastPlayDay == today - 1 then data.streak + 1 else 1
	data.lastPlayDay = today
	data.daysPlayed += 1
	return DataService.addFeathers(player, Config.StreakFeathers * math.min(data.streak, Config.StreakCap))
end

function DataService.start()
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		if loading[player] then
			loading[player] = false
		end
		DataService.onRemoving(player)
		closeProfile(player)
		passes[player] = nil
	end)
	game:BindToClose(function()
		local deadline = os.clock() + 25
		shutdownDeadline = deadline
		for player, profile in table.clone(profiles) do
			if not profile.closing then
				DataService.onRemoving(player)
				closeProfile(player)
			end
		end
		while (next(profiles) or next(loading)) and os.clock() < deadline do
			task.wait(0.1)
		end
		for player in profiles do
			warn("[Noillirk] Profile final save unconfirmed at shutdown:", player.UserId)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(Config.AutosaveSeconds)
			for player in profiles do
				task.spawn(DataService.save, player)
			end
		end
	end)
end

return DataService
