--!strict
-- Noillirk profiles. Real receipts are acknowledged only after an atomic DataStore write.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Ranked = require(Shared.Ranked)
local Rewards = require(Shared.Rewards)
local Tops = require(Shared.Tops)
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
	keptMascots: { string }, -- of those, the ones from a daily egg: they cannot be traded
	equippedMascot: string,
	egg: number, -- finished games in the Cracked Egg (0 to Config.EggGames); one more once it has been opened
	ownedEmotes: { string },
	emoteBar: { string },
	-- welcomed: the first-visit welcome board has been answered, so it never shows again.
	-- music and sfx: 0 to 100.
	settings: {
		music: number,
		sfx: number,
		reduceMotion: boolean,
		tradeRequests: boolean,
		welcomed: boolean,
	},
	tokens: { [string]: number },
	rewards: Rewards.Record,
	processedReceipts: { [string]: boolean },
	daily: DailyProgress,
	ranked: Ranked.Record,
	tops: Tops.Record, -- what the TOP 100 boards count
	-- Prompt ids this player has been dealt, newest last (PromptDeck.HISTORY max), so prompts stay fresh
	-- across runs, rooms and sessions. Server-only: never sent to the client.
	recentPrompts: { number },
	pendingTrade: { id: string, side: string }?, -- a trade being saved right now (DataService.trade)
	lastWriteId: string?,
	lock: Lock?,
}

type Receipt = { id: string, product: string, robux: number }
type Write = { id: string, snapshot: Data, receipt: Receipt?, final: boolean }
type Profile = {
	data: Data,
	canSave: boolean,
	busy: boolean,
	closing: boolean,
	pending: Write?,
	pendingMascot: string?,
	seasonClaim: Ranked.Claim?, -- shown once in the client, kept until it acknowledges
	playedTo: number, -- os.clock() up to which the time played is in data.rewards
}

local DataService = { onLoad = function() end, onRemoving = function(_player: Player) end }
local profiles: { [Player]: Profile } = {}
local passes: { [Player]: { [string]: boolean } } = {}
local friends: { [Player]: number } = {} -- friends in this server
local loading: { [Player]: boolean } = {}
local owners: { [number]: Player } = {}
local store: DataStore? = nil
local tradeStore: DataStore? = nil
local shutdownDeadline: number?
local studioOffline = RunService:IsStudio() and not Config.StudioSaves
local jobId = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)
local lockLifetime = 30 * 60
local HATCHED = Config.EggGames + 1
local RETIRED_MASCOTS: { [string]: { price: number, rarity: string } } = {
	PaperPlane = { price = 25000, rarity = "KITE" },
	FlyingSquirrel = { price = 15000, rarity = "TREETOP" },
}
-- Prompt themes are gone too; what they cost comes back.
local RETIRED_THEMES: { [string]: number } = { ["Night Sky"] = 15000, Meadow = 15000, Candy = 25000 }
-- So are the first six balloons. Sunrise was free.
local RETIRED_BALLOONS: { [string]: number } =
	{ Mint = 7500, Grape = 12500, Ember = 20000, Polka = 30000, Starlight = 50000 }
-- And the first emotes, which only wrote a word over the pet. Hehehe was free; GG, Nice and Oops still are.
local RETIRED_EMOTES: { [string]: number } = {
	Hehehe = 0,
	LetsGo = 5000,
	SoClose = 5000,
	GoodLuck = 5000,
	Wow = 10000,
	Hmm = 10000,
	Zzz = 10000,
	SkyHigh = 20000,
	Bravo = 20000,
}

local function numberOr(value: any, fallback: number): number
	return if type(value) == "number"
			and value >= 0
			and value < math.huge
		then math.floor(value)
		else fallback
end

-- A volume, 0 to 100. Before the sliders, sound was only on or off.
local function volume(value: any, fallback: number): number
	return if value == false then 0 else math.min(100, numberOr(value, fallback))
end

-- The balloons that are still sold, the starter first, and what the retired ones cost.
local function ownedBalloons(value: any): ({ string }, number)
	local result: { string }, refund = {}, 0
	local bought = if type(value) == "table" then value else {}
	for _, item in Config.Skins do
		if item.price == 0 or table.find(bought, item.id) then
			table.insert(result, item.id)
		end
	end
	-- The saved list holds only these from now on, so it pays once.
	for id, price in RETIRED_BALLOONS do
		if table.find(bought, id) then
			refund += price
		end
	end
	return result, refund
end

local function equipped(value: any, catalog: { string }): string
	return if type(value) == "string" and table.find(catalog, value) then value else catalog[1]
end

local function migrate(raw: any): Data
	if type(raw) ~= "table" then
		raw = {}
	end
	-- Only a record that has never been written is a new player. Everyone saved before the egg existed keeps it all.
	local egg = if next(raw) == nil then 0 else math.min(numberOr(raw.egg, HATCHED), HATCHED)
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
	if type(raw.ownedThemes) == "table" then
		-- Saved records no longer hold this list, so it pays once.
		for id, price in RETIRED_THEMES do
			if table.find(raw.ownedThemes, id) then
				refund += price
			end
		end
	end
	local kept = {}
	if type(raw.keptMascots) == "table" then
		for _, id in raw.keptMascots do
			if table.find(mascots, id) and not table.find(kept, id) then
				table.insert(kept, id)
			end
		end
	end
	local skins, balloonRefund = ownedBalloons(raw.ownedSkins)
	refund += balloonRefund
	-- Emotes: free ones always owned; others only if they still exist in the catalog.
	local emotes, bar = {}, {}
	for _, emote in Config.Emotes do
		if
			emote.price == 0 or (type(raw.ownedEmotes) == "table" and table.find(raw.ownedEmotes, emote.id))
		then
			table.insert(emotes, emote.id)
		end
	end
	if type(raw.ownedEmotes) == "table" then
		-- Saved records only hold emotes that are still sold, so it pays once.
		for id, price in RETIRED_EMOTES do
			if table.find(raw.ownedEmotes, id) then
				refund += price
			end
		end
	end
	local lost = type(raw.emoteBar) ~= "table"
	if type(raw.emoteBar) == "table" then
		for _, id in raw.emoteBar do
			if RETIRED_EMOTES[id] then
				lost = true
			elseif #bar < Config.EmoteBarSize and table.find(emotes, id) and not table.find(bar, id) then
				table.insert(bar, id)
			end
		end
	end
	if lost then
		-- A first bar, or one that lost emotes: whatever is owned fills it, the free ones first.
		for _, id in emotes do
			if #bar < Config.EmoteBarSize and not table.find(bar, id) then
				table.insert(bar, id)
			end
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
	local month = Ranked.seasonKey(os.time())
	local ranked = Ranked.read(raw.ranked, month)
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
	-- Schema 3 opened the market. The switch did nothing before that, so everyone starts with requests on.
	local tradeRequests = numberOr(raw.schema, 1) < 3 or settings.tradeRequests ~= false
	local trade = if type(raw.pendingTrade) == "table" then raw.pendingTrade else {}
	local trading = type(trade.id) == "string"
		and #trade.id <= 64
		and (trade.side == "a" or trade.side == "b")
	return {
		feathers = feathers + refund,
		legacyCoins = legacyCoins,
		schema = 3,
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
		keptMascots = kept,
		equippedMascot = equipped(raw.equippedMascot, mascots),
		egg = egg,
		ownedEmotes = emotes,
		emoteBar = bar,
		settings = {
			music = volume(settings.music, 70),
			sfx = volume(settings.sfx, 100),
			reduceMotion = settings.reduceMotion == true,
			tradeRequests = tradeRequests,
			-- Anyone who played before the welcome board existed already knows the game.
			welcomed = settings.welcomed == true or lastPlayDay > 0 or numberOr(raw.bestAltitude, 0) > 0,
		},
		tokens = tokens,
		processedReceipts = receipts,
		rewards = Rewards.read(raw.rewards),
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
		ranked = ranked,
		tops = Tops.read(raw.tops, month, ranked),
		recentPrompts = PromptDeck.sanitize(raw.recentPrompts),
		pendingTrade = if trading then { id = trade.id, side = trade.side } else nil,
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

-- A pet that stays with its player.
function DataService.keepMascot(data: Data, id: string)
	grantMascot(data, id)
	if not table.find(data.keptMascots, id) then
		table.insert(data.keptMascots, id)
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

-- Brings the time played, the month and the best RP up to this moment.
local function countPlay(profile: Profile)
	local clock, data = os.clock(), profile.data
	local played = clock - profile.playedTo
	Rewards.play(data.rewards, played, os.time())
	profile.playedTo = clock
	Tops.roll(data.tops, Ranked.seasonKey(os.time()), data.ranked.matches)
	Tops.add(data.tops, "time", played)
	if data.ranked.matches > 0 then
		data.tops.rank = math.max(data.tops.rank, data.ranked.rp)
	end
end

function DataService.rewards(player: Player): Rewards.Record?
	local data = DataService.get(player)
	if data then
		countPlay(profiles[player])
		return data.rewards
	end
	return nil
end

-- What the TOP 100 boards count for this player, up to date.
function DataService.tops(player: Player): Tops.Record?
	local data = DataService.get(player)
	if data then
		countPlay(profiles[player])
		return data.tops
	end
	return nil
end

function DataService.trueNoillirk(player: Player)
	local record = DataService.tops(player)
	if record then
		Tops.add(record, "trues", 1)
	end
end

-- A game pass counts once, at its price. Developer products count in `persist`, together with what they grant.
function DataService.passSpent(player: Player, name: string, robux: number)
	local record = DataService.tops(player)
	if record and not record.passes[name] then
		record.passes[name] = true
		Tops.add(record, "robux", robux)
	end
end

function DataService.setFriends(player: Player, count: number)
	if (friends[player] or 0) ~= count then
		friends[player] = count
		DataService.sendProfile(player)
	end
end

function DataService.canSave(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.canSave and not profile.closing and not shutdownDeadline
end

-- The Cracked Egg has been opened: the shop, Daily, Ranked and multiplayer are available.
function DataService.hatched(player: Player): boolean
	local data = DataService.get(player)
	return data ~= nil and data.egg >= HATCHED
end

-- The pet everyone sees: the egg until it is opened, then the equipped mascot.
function DataService.pet(data: Data): string
	return if data.egg >= HATCHED then data.equippedMascot else Catalog.eggId(data.egg)
end

function DataService.hatch(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	if data.egg == Config.EggGames then
		data.egg = HATCHED
		task.defer(DataService.save, player)
	end
	DataService.sendProfile(player)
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
	countPlay(profile)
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
		equippedMascot = DataService.pet(data),
		egg = data.egg,
		ownedEmotes = data.ownedEmotes,
		emoteBar = data.emoteBar,
		settings = data.settings,
		tokens = data.tokens,
		rewards = data.rewards,
		friends = friends[player] or 0,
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

function DataService.setSetting(player: Player, key: any, value: any)
	if key == "music" or key == "sfx" then
		if type(value) ~= "number" or value ~= value then
			return
		end
		value = math.clamp(math.round(value), 0, 100)
	elseif
		(key ~= "reduceMotion" and key ~= "tradeRequests" and key ~= "welcomed")
		or type(value) ~= "boolean"
		or (key == "welcomed" and not value)
	then
		return
	end
	local data = DataService.get(player)
	if data and data.settings[key] ~= value then
		data.settings[key] = value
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
				nextData.tops = table.clone(snapshot.tops)
				nextData.tops.season = table.clone(snapshot.tops.season)
				Tops.add(nextData.tops, "robux", receipt.robux)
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
		-- Nothing is added when an earlier write already held this receipt.
		Tops.add(profile.data.tops, "robux", stored.tops.robux - snapshot.tops.robux)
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
		countPlay(profile)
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

function DataService.receipt(player: Player, id: string, product: string, robux: number): boolean
	return write(player, { id = id, product = product, robux = robux }, false)
end

-- TRADES. Two profiles cannot be saved in one write, so a trade is decided in one place first: a single record under its
-- own key in the trade store, where the first answer written stands ("C" it happened, "A" it did not).
--   1. Both profiles are saved with the trade's id. If either save fails, nothing has changed.
--   2. The record is written.
--   3. Both profiles swap pets and drop the id in the same write.
-- Whoever loads a profile that still carries an id (a crash, a player who left) reads the record and does the same swap,
-- so no pet can be copied or lost. The record holds pet ids only, never who traded.
local function decide(id: string, answer: any): any
	local activeStore = tradeStore or DataStoreService:GetDataStore(Config.TradeStoreName)
	tradeStore = activeStore
	local ok, record = retry(function()
		return activeStore:UpdateAsync("T_" .. id, function(saved)
			return saved or answer
		end)
	end)
	return if ok and type(record) == "table" then record else nil
end

local function applyTrade(data: Data, id: string, record: any)
	local pending = data.pendingTrade
	if not pending or pending.id ~= id then
		return
	end
	data.pendingTrade = nil
	if record.S ~= "C" then
		return
	end
	for _, pet in record[pending.side] do
		local index = table.find(data.ownedMascots, pet)
		if index then
			table.remove(data.ownedMascots, index)
		end
	end
	for _, pet in record[if pending.side == "a" then "b" else "a"] do
		grantMascot(data, pet)
	end
	data.equippedMascot = equipped(data.equippedMascot, data.ownedMascots)
end

-- Finishes a trade whose answer is not known yet. Trading stays closed for the player until it is.
local function finishTrade(player: Player, profile: Profile)
	while profiles[player] == profile and not profile.closing and profile.data.pendingTrade do
		local id = profile.data.pendingTrade.id
		local record = decide(id, { S = "A", t = os.time() })
		if record then
			applyTrade(profile.data, id, record)
			DataService.sendProfile(player)
			DataService.save(player)
			return
		end
		task.wait(5)
	end
end

-- Swaps pets between two players. "done", "failed" (nothing changed) or "later" (the answer is still on its way).
-- The caller has checked that both sides own what they give.
function DataService.trade(a: Player, b: Player, giveA: { string }, giveB: { string }): string
	local dataA, dataB = DataService.get(a), DataService.get(b)
	if not dataA or not dataB or dataA.pendingTrade or dataB.pendingTrade then
		return "failed"
	end
	local profileA, profileB = profiles[a], profiles[b]
	local id = HttpService:GenerateGUID(false)
	local record: any = { S = "C", a = table.clone(giveA), b = table.clone(giveB), t = os.time() }
	dataA.pendingTrade, dataB.pendingTrade = { id = id, side = "a" }, { id = id, side = "b" }
	local function saveBoth(): boolean
		local waiting, saved = 2, 0
		for _, player in { a, b } do
			task.spawn(function()
				if write(player, nil, false) then
					saved += 1
				end
				waiting -= 1
			end)
		end
		while waiting > 0 do
			task.wait(0.05)
		end
		return saved == 2
	end
	if not studioOffline then
		if not saveBoth() then
			dataA.pendingTrade, dataB.pendingTrade = nil, nil
			return "failed"
		end
		record = decide(id, record)
		if not record then
			task.spawn(finishTrade, a, profileA)
			task.spawn(finishTrade, b, profileB)
			return "later"
		end
	end
	applyTrade(dataA, id, record)
	applyTrade(dataB, id, record)
	DataService.sendProfile(a)
	DataService.sendProfile(b)
	if not studioOffline then
		task.spawn(function()
			-- Only when neither saved profile can still ask for it.
			if saveBoth() and tradeStore then
				local log = tradeStore
				pcall(function()
					log:RemoveAsync("T_" .. id)
				end)
			end
		end)
	end
	return if record.S == "C" then "done" else "failed"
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
	if raw == nil then
		data.egg = HATCHED -- the save did not load: never lock a returning player by mistake
	end
	if studioOffline then
		data.feathers = 1000000
		data.egg = Config.StudioEgg
		data.settings.welcomed = Config.StudioEgg >= HATCHED
	end
	profiles[player] =
		{ data = data, canSave = raw ~= nil, busy = false, closing = false, playedTo = os.clock() }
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
	if data.pendingTrade then
		task.spawn(finishTrade, player, profiles[player])
	end
	DataService.onLoad()
end

-- Moves the profile into the current UTC season. The old season's reward is paid inside the same
-- record the next UpdateAsync write stores, and lastRewardedSeason makes a second payout impossible.
function DataService.rollSeason(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	-- First, so the old season's points still count for the best ever.
	countPlay(profile)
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

-- Feathers from a prize: only the 2x pass counts for them.
function DataService.gift(player: Player, amount: number): number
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

-- Friends in the server and the timed 2x from a gift: both count for climbs only.
local function climbRate(player: Player): number
	local record = DataService.rewards(player)
	return (1 + Rewards.friendShare(friends[player] or 0)) * (if record and record.double > 0 then 2 else 1)
end

-- What a climb's Feathers are multiplied by: the above and the 2x pass.
function DataService.featherRate(player: Player): number
	return climbRate(player) * (if DataService.hasPass(player, "DoubleCoins") then 2 else 1)
end

-- Feathers from a climb.
function DataService.addFeathers(player: Player, amount: number): number
	-- The tiny extra keeps 10 x 1.1 from landing just under 11.
	return DataService.gift(player, math.floor(amount * climbRate(player) + 1e-6))
end

function DataService.finishRun(player: Player, mode: string, score: number, altitude: number, won: boolean)
	local data = DataService.get(player)
	if not data then
		return
	end
	data.bestAltitude = math.max(data.bestAltitude, altitude)
	if data.egg < Config.EggGames then
		data.egg += 1
	end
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
		return
	end
	data.streak = if data.lastPlayDay == today - 1 then data.streak + 1 else 1
	data.lastPlayDay = today
	data.daysPlayed += 1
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
		passes[player], friends[player] = nil, nil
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
