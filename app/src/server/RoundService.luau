--!strict
-- Noillirk runs are started by the first opt-in and scoped to their room.

local BadgeService = game:GetService("BadgeService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Prompts = require(game:GetService("ServerStorage").Prompts)
local Scoring = require(Shared.Scoring)
local AltitudeCurve = require(Shared.AltitudeCurve)
local Landmarks = require(Shared.Landmarks)
local Scenic = require(Shared.Scenic)
local Percentile = require(Shared.Percentile)
local PrimeClimb = require(Shared.PrimeClimb)
local RunSettings = require(Shared.RunSettings)
local Daily = require(Shared.Daily)
local DataService = require(script.Parent.DataService)
local PromptDeck = require(script.Parent.PromptDeck)
local Perks = require(Shared.Perks)
local Ranked = require(Shared.Ranked)
local Topics = require(Shared.Topics)
local RankedService = require(script.Parent.RankedService)

type State = {
	perk: Perks.Perk?,
	score: number,
	altitude: number,
	best: number,
	bestBeforeRun: number,
	balloons: number,
	reserveBalloon: boolean,
	feathers: number,
	rank: number?,
	tier: Scoring.Tier?,
	offBoard: string?, -- canonical text of a valid answer that is not on the ranked board (scores Kite)
	lastTier: string?,
	tierHistory: { string },
	rounds: { { n: number, prompt: string, tier: string?, answer: string?, points: number } },
	milestones: { number },
	-- Ruler milestones (Landmarks) whose Feather bonus this run has already credited.
	landmarkBonus: { [number]: boolean },
	summit: boolean,
	guess: string?,
	lastSubmit: number,
	submittedAt: number?,
	answerDuration: number,
	answerEndsAt: number,
	action: string?,
	hinted: boolean,
	reported: boolean,
	shieldUsed: boolean,
	cushionUsed: boolean,
	outcomes: { [string]: number },
	tierCounts: { [string]: number },
	view: { [string]: any }?,
}
type Standing =
	{ rank: number, userId: number, name: string, score: number, altitude: number, mascot: string }
type Room = {
	id: number,
	kind: "Party" | "Solo",
	code: string?,
	host: string,
	daily: { day: number, prompts: { Prompts.Prompt } }?,
	settings: RunSettings.Settings,
	members: { [Player]: boolean },
	states: { [Player]: State },
	departed: { { name: string, rank: number? } },
	deck: PromptDeck.Deck,
	phase: string,
	endsAt: number,
	round: number,
	prompt: Prompts.Prompt?,
	promptId: string,
	advance: boolean,
	finish: boolean,
	closed: boolean,
	standings: { Standing },
	worker: thread?,
	-- Ranked 1v1 only: both climbers as shown on the VS face-off, the forfeiting player, and players
	-- whose RP was already settled (left during the final reveal).
	ranked: {
		{
			userId: number,
			name: string,
			display: string,
			mascot: string,
			skin: string,
			rp: number,
			badge: number,
		}
	}?,
	forfeit: Player?,
	rankedSettled: { [Player]: boolean }?,
}

local RoundService = {}
-- Valid answers that miss the ranked board confirm at this tier (16 pts), never higher.
local OFF_BOARD_TIER: Scoring.Tier = (function()
	for _, tier in Scoring.Tiers do
		if tier.name == "Kite" then
			return tier
		end
	end
	error("Scoring has no Kite tier")
end)()
local rooms: { [Player]: Room } = {}
local party: Room?
local privateRooms: { [string]: Room } = {}
local publicRooms: { [number]: Room } = {}
local codeRooms: { [string]: Room } = {}
local pendingTeleportCodes: { [Player]: string } = {}
local roomMap: MemoryStoreHashMap? = nil
do
	local ok, map = pcall(function()
		return MemoryStoreService:GetHashMap("NoillirkRooms_v1")
	end)
	if ok then
		roomMap = map
	end
end

local function memberCount(room: Room): number
	local count = 0
	for _ in room.members do
		count += 1
	end
	return count
end

local function syncRoomDirectory(room: Room)
	local map = roomMap
	local code = room.code
	if not map or not code or room.closed then
		return
	end
	local payload = {
		jobId = game.JobId,
		placeId = game.PlaceId,
		code = code,
		host = room.host,
		settings = room.settings,
		players = memberCount(room),
		private = privateRooms[code] ~= nil,
	}
	task.spawn(function()
		pcall(function()
			map:SetAsync(code, payload, 1800)
		end)
	end)
end

local function removeRoomDirectory(room: Room)
	local map = roomMap
	local code = room.code
	if not map or not code then
		return
	end
	task.spawn(function()
		pcall(function()
			map:RemoveAsync(code)
		end)
	end)
end
local nextRoomId = 0
local reports: { [string]: { [number]: boolean } } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function petOf(player: Player): string
	local data = DataService.get(player)
	return if data then DataService.pet(data) else Config.Mascots[1].id
end

local function newState(room: Room, player: Player): State
	local data = DataService.get(player)
	local perk: Perks.Perk? = nil
	if data and Perks.enabled(if room.ranked then "Ranked" else room.kind) then
		local mascot = if room.daily then data.daily.perkMascot else data.equippedMascot
		local tier = if room.daily then data.daily.perkTier else nil
		perk = if tier then Perks.forTier(tier) else Perks.forMascot(mascot)
	end
	local counts = {}
	for _, tier in Scoring.Tiers do
		counts[tier.name] = 0
	end
	return {
		perk = perk,
		score = 0,
		altitude = 0,
		best = 0,
		bestBeforeRun = if data then data.bestAltitude else 0,
		balloons = Config.StartBalloons,
		reserveBalloon = not room.ranked and DataService.hasPass(player, "ExtraBalloon"),
		feathers = 0,
		rank = nil,
		tier = nil,
		offBoard = nil,
		lastTier = nil,
		tierHistory = {},
		rounds = {},
		milestones = {},
		landmarkBonus = {},
		summit = false,
		guess = nil,
		lastSubmit = -math.huge,
		answerDuration = (room.settings.seconds or Config.RoundSeconds)
			+ (if perk then perk.seconds or 0 else 0),
		answerEndsAt = 0,
		action = nil,
		hinted = false,
		reported = false,
		shieldUsed = false,
		cushionUsed = false,
		outcomes = { board = 0, top = 0, offboard = 0, passed = 0, timeout = 0, missed = 0 },
		tierCounts = counts,
		view = nil,
	}
end

local function publicRoom(room: Room): { [string]: any }
	-- The matchmaking rating remains server-only, including during placements.
	local roster
	if room.ranked then
		roster = {}
		for _, entry in room.ranked do
			local member = Players:GetPlayerByUserId(entry.userId)
			local state = if member then room.states[member] else nil
			table.insert(roster, {
				userId = entry.userId,
				name = entry.name,
				display = entry.display,
				mascot = entry.mascot,
				skin = entry.skin,
				badge = entry.badge,
				score = if state then state.score else nil,
				altitude = if state then state.altitude else nil,
				balloons = if state then state.balloons else nil,
			})
		end
	end
	return {
		room = room.id,
		kind = room.kind,
		settings = room.settings,
		round = room.round,
		total = room.settings.length,
		endsAt = room.endsAt,
		promptId = room.promptId,
		code = room.code,
		ranked = if room.phase ~= "Results" then roster else nil,
		duelRoster = if room.phase == "Results" then roster else nil,
	}
end

local function homeInfo(excluding: Player?): { [string]: any }
	local standings = {}
	local climbing = 0
	for _, player in Players:GetPlayers() do
		if player == excluding then
			continue
		end
		local data = DataService.get(player)
		if rooms[player] then
			climbing += 1
		end
		table.insert(standings, {
			name = player.DisplayName,
			userId = player.UserId,
			altitude = if data then data.bestAltitude else 0,
		})
	end
	table.sort(standings, function(a, b)
		return if a.altitude == b.altitude then a.userId < b.userId else a.altitude > b.altitude
	end)
	local online = #standings
	while #standings > 10 do
		table.remove(standings)
	end
	-- Open public rooms, busiest first.
	local list = {}
	for id, room in publicRooms do
		local count = 0
		-- Who is inside, so a new player's list can show only the rooms their friends are in.
		local members = {}
		for member in room.members do
			count += 1
			table.insert(members, member.UserId)
		end
		table.insert(list, {
			id = id,
			host = room.host,
			players = count,
			members = members,
			capacity = Config.PartyCapacity,
			length = room.settings.length,
			seconds = room.settings.seconds or Config.RoundSeconds,
			phase = room.phase,
		})
	end
	table.sort(list, function(a, b)
		return if a.players == b.players then a.id < b.id else a.players > b.players
	end)
	return {
		online = online,
		climbing = climbing,
		standings = standings,
		boards = RankedService.leaderboards(),
		party = party ~= nil,
		rooms = list,
	}
end

function RoundService.refreshHome(excluding: Player?)
	local info = homeInfo(excluding)
	for _, player in Players:GetPlayers() do
		if player ~= excluding and not rooms[player] then
			Remotes.State:FireClient(player, "HomeInfo", info)
		end
	end
end

local function send(room: Room, player: Player)
	local payload = publicRoom(room)
	local state = room.states[player]
	if room.phase == "Gather" then
		local count = 0
		for _ in room.members do
			count += 1
		end
		payload.count = count
		Remotes.State:FireClient(player, "Gather", payload)
	elseif not state then
		Remotes.State:FireClient(player, "Queued", payload)
	elseif room.phase == "Round" and room.prompt then
		payload.endsAt = state.answerEndsAt
		payload.answerDuration = state.answerDuration
		payload.text = room.prompt.text
		payload.category = Prompts.Labels[room.prompt.topic]
		payload.answered = state.action ~= nil
		payload.lastTier = state.lastTier
		payload.tierHistory = table.clone(state.tierHistory)
		payload.altitude, payload.score, payload.balloons = state.altitude, state.score, state.balloons
		Remotes.State:FireClient(player, "Round", payload)
	elseif state.view then
		for key, value in state.view do
			payload[key] = value
		end
		Remotes.State:FireClient(player, room.phase, payload)
	end
end

local function broadcast(room: Room)
	for player in room.members do
		send(room, player)
	end
end

local function altitude(room: Room, only: Player?)
	local list = {}
	for player, state in room.states do
		local data = DataService.get(player)
		table.insert(list, {
			userId = player.UserId,
			name = player.DisplayName,
			mascot = if data then DataService.pet(data) else Config.Mascots[1].id,
			altitude = state.altitude,
			balloons = state.balloons,
			score = state.score,
		})
	end
	if only then
		Remotes.Altitude:FireClient(only, room.id, list, room.promptId, room.phase)
	else
		for player in room.members do
			Remotes.Altitude:FireClient(player, room.id, list, room.promptId, room.phase)
		end
	end
end

-- Merged prompt history of everyone in `members`, read live at each draw so late joiners count too.
local function recallFor(members: { [Player]: boolean }): () -> PromptDeck.Ages
	return function()
		local histories = {}
		for player in members do
			local data = DataService.get(player)
			if data then
				table.insert(histories, data.recentPrompts)
			end
		end
		return PromptDeck.ages(histories)
	end
end

-- Saves the dealt prompt into every member's history (persisted with their profile).
local function remember(members: { [Player]: boolean }, id: number)
	for player in members do
		local data = DataService.get(player)
		if data then
			PromptDeck.record(data.recentPrompts, id)
		end
	end
end

-- One non-repeating deck per Solo player for the whole server session (cleared when they leave); their
-- saved history carries freshness across sessions.
local soloDecks: { [Player]: PromptDeck.Deck } = {}
local function soloDeck(player: Player): PromptDeck.Deck
	local deck = soloDecks[player]
	if not deck then
		deck = PromptDeck.new(Prompts, nil, recallFor({ [player] = true }))
		soloDecks[player] = deck
	end
	return deck
end

local dailyCache: { day: number, prompts: { Prompts.Prompt } }? = nil
local function dailyPrompts(day: number): { Prompts.Prompt }
	if not dailyCache or dailyCache.day ~= day then
		local all = {}
		for _, category in Prompts.Categories do
			for _, prompt in Prompts.ByCategory[category] do
				table.insert(all, prompt)
			end
		end
		dailyCache = { day = day, prompts = Daily.pick(all, day) }
	end
	return (dailyCache :: any).prompts
end

local function nextPrompt(room: Room): Prompts.Prompt
	if room.daily then
		return room.daily.prompts[room.round]
	end
	return room.deck:draw(room.settings.topic) :: Prompts.Prompt
end

local function close(room: Room)
	room.closed = true
	local worker = room.worker
	room.worker = nil
	if worker and coroutine.status(worker) == "suspended" then
		task.cancel(worker)
	end
	if party == room then
		party = nil
	end
	if room.code then
		privateRooms[room.code] = nil
		codeRooms[room.code] = nil
		removeRoomDirectory(room)
	end
	publicRooms[room.id] = nil
	for player in room.members do
		rooms[player] = nil
	end
	table.clear(room.members)
	table.clear(room.states)
end

local function active(player: Player, promptId: any, phase: string): (Room?, State?)
	local room = rooms[player]
	if
		not room
		or room.phase ~= phase
		or type(promptId) ~= "string"
		or #promptId > 80
		or promptId ~= room.promptId
	then
		return nil, nil
	end
	return room, room.states[player]
end

function RoundService.submit(player: Player, promptId: any, text: any)
	local room, state = active(player, promptId, "Round")
	local submittedAt = now()
	if
		not room
		or not state
		or state.action
		or submittedAt >= state.answerEndsAt
		or submittedAt - state.lastSubmit < Config.SubmitDebounce
		or type(text) ~= "string"
		or #text > Config.MaxAnswerLength
		or not text:find("%S")
		or not room.prompt
	then
		return
	end
	state.lastSubmit = submittedAt
	local answers = room.prompt.answers
	-- Ranked board first; a valid answer that missed the board confirms at Kite; anything else bounces
	-- back with no penalty so the player can keep guessing.
	local rank, answer, offBoard = Prompts.resolve(room.prompt, text)
	if rank and answer then
		state.rank = rank
		state.tier = Scoring.tier(room.settings.scoring, answer.share, rank, #answers)
	elseif offBoard then
		state.offBoard = offBoard
		state.tier = OFF_BOARD_TIER
	else
		Remotes.Bounce:FireClient(
			player,
			room.promptId,
			"Not recognized — bounce back and try another answer!"
		)
		return
	end
	state.guess = text
	state.submittedAt = submittedAt
	state.action = "submit"
	Remotes.State:FireClient(
		player,
		"Locked",
		{ room = room.id, promptId = room.promptId, text = "Locked in" }
	)
end

function RoundService.pass(player: Player, promptId: any)
	local room, state = active(player, promptId, "Round")
	if room and state and not state.action and now() < state.answerEndsAt then
		state.action = "pass"
		Remotes.State:FireClient(
			player,
			"Locked",
			{ room = room.id, promptId = room.promptId, text = "Passed" }
		)
	end
end

function RoundService.next(player: Player, promptId: any)
	local room, state = active(player, promptId, "Reveal")
	if room and state and room.kind == "Solo" and now() >= room.endsAt - 0.25 then
		room.advance = true
	end
end

function RoundService.finish(player: Player, promptId: any)
	local room, state = active(player, promptId, "Reveal")
	if room and state and room.kind == "Solo" and room.settings.length == 0 then
		room.finish, room.advance = true, true
	end
end

function RoundService.report(player: Player, promptId: any)
	local room, state = active(player, promptId, "Round")
	if not room or not state then
		room, state = active(player, promptId, "Reveal")
	end
	if not room or not state or not room.prompt or state.reported then
		return
	end
	state.reported = true
	local id = room.prompt.id
	local reporters = reports[id] or {}
	reports[id] = reporters
	if not reporters[player.UserId] then
		reporters[player.UserId] = true
		print("[Noillirk] Prompt flagged:", id)
	end
	Remotes.Notice:FireClient(player, "Prompt flagged. Thanks for letting us know.")
end

function RoundService.redeem(player: Player, name: any, roomId: any, promptId: any)
	if name ~= "HintPeek" and name ~= "SkipPrompt" then
		return
	end
	local room, state = active(player, promptId, "Round")
	local data = DataService.get(player)
	if
		not room
		or room.ranked ~= nil
		or roomId ~= room.id
		or not room.prompt
		or not state
		or now() >= state.answerEndsAt
		or state.action
		or not data
		or (data.tokens[name] or 0) <= 0
		or (name == "HintPeek" and state.hinted)
	then
		return
	end
	data.tokens[name] -= 1
	if name == "HintPeek" then
		state.hinted = true
		local top = {}
		for i = 1, math.min(5, #room.prompt.answers) do
			table.insert(top, room.prompt.answers[i].text)
		end
		Remotes.Hint:FireClient(player, room.promptId, top)
	else
		state.action = "skip"
		Remotes.State:FireClient(
			player,
			"Locked",
			{ room = room.id, promptId = room.promptId, text = "Prompt skipped" }
		)
	end
	DataService.sendProfile(player)
end

local function waitFor(room: Room, done: () -> boolean)
	while not room.closed and not done() do
		task.wait(0.1)
	end
end

local function awardSummitBadge(player: Player)
	local id = Config.Badges.EndlessSummit25k
	if id == 0 or RunService:IsStudio() then
		return
	end
	task.spawn(function()
		local ok, err = pcall(BadgeService.AwardBadge, BadgeService, player.UserId, id)
		if not ok then
			warn("[Noillirk] Summit badge award failed:", err)
		end
	end)
end

local function groupedNumber(value: number): string
	return (tostring(value):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function grantMilestones(player: Player, state: State, previousAltitude: number)
	local labels: { string } = {}
	local totalGranted = 0
	for _, milestone in Config.EndlessMilestones do
		if previousAltitude < milestone.metres and state.altitude >= milestone.metres then
			local granted = DataService.addFeathers(player, milestone.feathers)
			state.feathers += granted
			table.insert(state.milestones, milestone.metres)
			local label = `{groupedNumber(milestone.metres)} m milestone`
			if milestone.summit then
				state.summit = true
				DataService.grantSummitMascot(player)
				awardSummitBadge(player)
				label = "KARMAN SUMMIT cleared"
			end
			table.insert(labels, label)
			totalGranted += granted
		end
	end
	if #labels > 0 then
		Remotes.Notice:FireClient(
			player,
			`{table.concat(labels, " + ")}: +{groupedNumber(totalGranted)} Feathers`
		)
	end
end

-- Session clock of each player's first climb, for the new-player scenic window (weak keys: no cleanup).
local firstClimb: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function settleRound(room: Room, prompt: Prompts.Prompt, player: Player, state: State): boolean
	local scoring: Scoring.Mode = room.settings.scoring
	local rank, count = state.rank, #prompt.answers
	local tier = state.tier
	local points = if tier then tier.points else 0
	local perk = state.perk
	local perkNote: string? = nil
	-- Cloud Cushion (Classic/Daily): the first answer that scores nothing still earns a safety net.
	if not tier and perk and perk.cushion and room.settings.length > 0 and not state.cushionUsed then
		state.cushionUsed, points = true, Perks.CUSHION_POINTS
		perkNote = `Cloud Cushion: +{points} pts safety net`
	end
	-- Surge (True Noillirk) and the perk's altitude boost multiply the metres gained.
	local surge = (if tier then tier.surge else 1)
		* (
			if perk
					and perk.boost
					and tier
					and tier.points >= (perk.boostFrom or 0)
				then 1 + perk.boost
				else 1
		)
	-- Progressive curve: effective points (tier points x consensus weight) move the climber along
	-- AltitudeCurve from the effective points their current altitude already represents.
	local weight = if tier and rank
		then Scoring.weight(scoring, prompt.answers[rank].share, rank, count)
		else 1
	local lift = if points > 0
		then math.min(
			math.floor(AltitudeCurve.gain(state.altitude, points * weight) * surge + 0.5),
			math.max(0, Config.MaxAltitude - state.altitude)
		)
		else 0
	-- Scenic landing: lift the resting altitude off biome seams (and, in a new player's first 15
	-- minutes, into a nearby showcase view). Upward only; Ranked and Daily stay untouched for fairness.
	if lift > 0 and not room.ranked and not room.daily then
		local profile = DataService.get(player)
		firstClimb[player] = firstClimb[player] or os.clock()
		local newPlayer = profile ~= nil
			and profile.daysPlayed <= 1
			and os.clock() - firstClimb[player] < Scenic.NEW_PLAYER_SECONDS
		local rest = Scenic.rest(state.altitude, state.altitude + lift, newPlayer)
		lift = math.min(rest - state.altitude, math.max(0, Config.MaxAltitude - state.altitude))
	end
	local passed = state.action == "pass" or state.action == "skip"
	local top = rank ~= nil and rank == (if scoring == "Crowd" then 1 else count)
	local outcome = if top
		then "top"
		elseif rank then "board"
		elseif state.offBoard then "offboard"
		elseif passed then "passed"
		else "timeout"
	state.outcomes[outcome] += 1
	if tier then
		state.tierCounts[tier.name] += 1
		state.lastTier = tier.name
		if tier.name == "True Noillirk" then
			DataService.trueNoillirk(player)
		end
	end
	table.insert(state.tierHistory, if tier then tier.name else "Miss")
	local canonical = if rank then prompt.answers[rank].text else state.offBoard
	table.insert(state.rounds, {
		n = room.round,
		prompt = prompt.text,
		tier = if tier then tier.name else nil,
		answer = canonical,
		points = points,
	})
	local previousAltitude = state.altitude
	state.altitude += lift
	state.score += points
	state.best = math.max(state.best, state.altitude)
	local data = DataService.get(player)
	local leaderboardChanged = data ~= nil and state.best > data.bestAltitude
	if data then
		data.bestAltitude = math.max(data.bestAltitude, state.best)
	end
	local popped = room.settings.length == 0 and (not state.action or state.action == "pass")
	local saved, usedReserve = false, false
	if popped and perk and perk.cushion and state.action == "pass" and not state.cushionUsed then
		state.cushionUsed, popped = true, false
		perkNote = "Cloud Cushion: free pass, no balloon lost"
	elseif popped and perk and perk.shield and not state.shieldUsed then
		state.shieldUsed, popped = true, false
		perkNote = `{perk.name}: shield absorbed the miss`
	end
	if popped then
		if state.balloons == 1 and state.reserveBalloon then
			state.reserveBalloon, usedReserve = false, true
		elseif state.balloons == 1 and data and (data.tokens.ReInflateRevive or 0) > 0 then
			data.tokens.ReInflateRevive -= 1
			saved = true
		else
			state.balloons -= 1
		end
	end
	-- Endless: a Sky High (or True Noillirk) answer gives back one lost balloon.
	local restored = room.settings.length == 0
		and tier ~= nil
		and tier.points >= 100
		and state.balloons < Config.StartBalloons
	if restored then
		state.balloons += 1
	end
	local endless = room.kind == "Solo" and room.settings.length == 0
	local feathersGained = DataService.addFeathers(
		player,
		if endless then math.floor(lift * Config.EndlessFeathersPerMetre) else lift
	)
	state.feathers += feathersGained
	if endless then
		grantMilestones(player, state, previousAltitude)
	end
	-- Ruler milestones: the first climb past each one in a run credits its small Feather bonus to the run. The
	-- client flashes the milestone and floats the credited amount the moment its climb passes that height.
	local landmarkBonus: { { height: number, feathers: number } } = {}
	for _, landmark in Landmarks do
		local height = landmark.height
		if previousAltitude < height and state.altitude >= height and not state.landmarkBonus[height] then
			state.landmarkBonus[height] = true
			local granted = DataService.addFeathers(player, landmark.bonus)
			state.feathers += granted
			table.insert(landmarkBonus, { height = height, feathers = granted })
		end
	end
	if data and room.daily and data.daily.day == room.daily.day then
		data.daily.score, data.daily.altitude = state.score, state.altitude
		data.daily.tierCounts = table.clone(state.tierCounts)
		data.daily.cushionUsed = state.cushionUsed
		data.daily.feathers = state.feathers
	end
	local reduceMotion = data ~= nil and data.settings ~= nil and data.settings.reduceMotion == true
	-- Glide length follows the tier, not the metres, so a high-altitude Sky High is no slower to watch.
	local ascentSeconds = if lift > 0 and not reduceMotion
		then (if points >= 150 then 4.6 elseif points >= 64 then 4.0 elseif points >= 16 then 2.5 else 1.8)
		else 0
	-- Noillirk Prime swims from cloud to cloud, more often for a better answer. Duels keep the short climb: two pets
	-- share that sky.
	local climb: number? = nil
	if ascentSeconds > 0 and not room.ranked and petOf(player) == PrimeClimb.MASCOT then
		climb = PrimeClimb.trips(points)
		ascentSeconds = PrimeClimb.SECONDS[climb]
	end
	state.view = {
		text = prompt.text,
		category = Prompts.Labels[prompt.topic],
		rank = rank,
		tier = if tier then tier.name else nil,
		band = if tier then tier.name else nil,
		lastTier = state.lastTier,
		tierHistory = table.clone(state.tierHistory),
		guess = state.guess,
		submittedAt = state.submittedAt,
		canonical = canonical,
		offBoard = state.offBoard ~= nil,
		lift = lift,
		ascentSeconds = ascentSeconds,
		climb = climb,
		gained = points,
		feathersGained = feathersGained,
		landmarkBonus = if #landmarkBonus > 0 then landmarkBonus else nil,
		altitude = state.altitude,
		score = state.score,
		balloons = state.balloons,
		popped = popped,
		restored = restored,
		usedReserve = usedReserve,
		saved = saved,
		perkNote = perkNote,
		outcome = outcome,
	}
	return leaderboardChanged
end

local function finalRound(room: Room): boolean
	return room.finish or (room.settings.length > 0 and room.round == room.settings.length)
end

local function partyStandings(room: Room): { Standing }
	local standings: { Standing } = {}
	for player, state in room.states do
		table.insert(standings, {
			rank = 0,
			name = player.DisplayName,
			userId = player.UserId,
			score = state.score,
			altitude = state.altitude,
			mascot = petOf(player),
		})
	end
	table.sort(standings, function(a, b)
		return if a.score == b.score then a.userId < b.userId else a.score > b.score
	end)
	for i, row in standings do
		local previous = standings[i - 1]
		row.rank = if previous and previous.score == row.score then previous.rank else i
	end
	return standings
end

-- What a room gets to read the table after the longest climb has landed.
local READ_SECONDS = 4

local function reveal(room: Room, prompt: Prompts.Prompt)
	room.phase = "Reveal"
	room.advance = false
	local board = {}
	for rank, answer in prompt.answers do
		board[rank] = { rank = rank, text = answer.text, share = answer.share, names = {} :: { string } }
	end
	local count = #room.departed
	for _, entry in room.departed do
		if entry.rank then
			table.insert(board[entry.rank].names, entry.name)
		end
	end
	for player, state in room.states do
		count += 1
		if state.rank then
			table.insert(board[state.rank].names, player.DisplayName)
		end
	end
	local leaderboardChanged = false
	local maxAscent, celebration = 0, 0
	for player, state in room.states do
		leaderboardChanged = settleRound(room, prompt, player, state) or leaderboardChanged
		local view = state.view :: { [string]: any }
		maxAscent = math.max(maxAscent, view.ascentSeconds or 0)
		view.board, view.participants = board, count
		if state.balloons == 0 then
			room.finish = true
		end
		view.finished = finalRound(room)
		if view.finished and view.climb and room.kind == "Solo" then
			celebration = PrimeClimb.celebration(view.gained)
		end
		DataService.sendProfile(player)
	end
	local soloWait = if maxAscent > 0 then Config.CenterGlideSeconds + maxAscent else 0.4
	local ascentAt = now() + Config.CenterGlideSeconds
	room.endsAt = ascentAt
		- Config.CenterGlideSeconds
		+ (
			if room.kind == "Party"
				then math.max(Config.RevealSeconds, soloWait + READ_SECONDS)
				else soloWait + celebration
		)
	for _, state in room.states do
		if state.view then
			state.view.ascentAt = ascentAt
		end
	end
	if room.kind == "Party" then
		-- Reveal table: every climber's answer, tier and points for this prompt, best first.
		local table_ = {}
		for player, state in room.states do
			local data = DataService.get(player)
			table.insert(table_, {
				userId = player.UserId,
				username = player.Name,
				name = player.DisplayName,
				mascot = if data then DataService.pet(data) else Config.Mascots[1].id,
				lift = (state.view :: { [string]: any }).lift,
				ascentSeconds = (state.view :: { [string]: any }).ascentSeconds,
				answer = if state.rank
					then prompt.answers[state.rank].text
					elseif state.offBoard then `{state.offBoard} (off the board)`
					elseif state.action == "pass" or state.action == "skip" then "Passed"
					else "No answer",
				tier = if state.tier then state.tier.name else nil,
				points = (state.view :: { [string]: any }).gained,
				submittedAt = state.submittedAt,
			})
		end
		table.sort(table_, function(a, b)
			return if a.points == b.points then a.name < b.name else a.points > b.points
		end)
		for _, state in room.states do
			if state.view then
				state.view.players = table_
			end
		end
	end
	if room.kind == "Party" and finalRound(room) then
		-- A disconnect during the final reveal cannot change placements or winners.
		room.standings = partyStandings(room)
	end
	broadcast(room)
	altitude(room)
	if leaderboardChanged then
		RoundService.refreshHome()
	end
	waitFor(room, function()
		return room.advance
			or room.forfeit ~= nil
			or ((room.kind == "Party" or finalRound(room)) and now() >= room.endsAt)
	end)
end

local function playRound(room: Room)
	room.round += 1
	table.clear(room.departed)
	room.phase = "Round"
	local startedAt = now()
	room.endsAt = startedAt
	local prompt = nextPrompt(room)
	room.prompt = prompt
	room.promptId = tostring(room.id) .. "/" .. tostring(room.round) .. "/" .. prompt.id
	-- Everyone here has now been dealt this prompt: it stays out of their next runs until the topic
	-- (or the whole bank, for All Topics) has been played through.
	remember(room.members, prompt.id)
	if room.daily then
		-- Record the prompt as shown before anyone sees it, and save, so leaving cannot reroll it.
		for player in room.members do
			local data = DataService.get(player)
			if data and data.daily.day == room.daily.day then
				data.daily.round = math.max(data.daily.round, room.round)
				task.defer(DataService.save, player)
			end
		end
	end
	for player in room.members do
		local state = room.states[player] or newState(room, player)
		state.answerEndsAt = startedAt + state.answerDuration
		room.endsAt = math.max(room.endsAt, state.answerEndsAt)
		room.states[player] = state
		state.rank, state.action, state.hinted, state.reported = nil, nil, false, false
		state.offBoard = nil
		state.tier, state.guess, state.submittedAt = nil, nil, nil
	end
	broadcast(room)
	altitude(room)
	-- Send the first-letter hint once, when HINT_SECONDS remain on the wearer's clock.
	local promptId, letter = room.promptId, string.upper(string.sub(prompt.answers[1].text, 1, 1))
	for player, state in room.states do
		local perk = state.perk
		if perk and perk.hint then
			task.delay(math.max(0, state.answerEndsAt - Perks.HINT_SECONDS - now()), function()
				if
					room.promptId == promptId
					and room.phase == "Round"
					and room.states[player] == state
					and not state.action
					and now() < state.answerEndsAt
				then
					Remotes.Notice:FireClient(player, `{perk.name}: the #1 answer starts with "{letter}"`)
				end
			end)
		end
	end
	waitFor(room, function()
		if room.forfeit then
			return true
		end
		local time = now()
		for _, state in room.states do
			if not state.action and time < state.answerEndsAt then
				return false
			end
		end
		return true
	end)
	if not room.closed and not room.forfeit then
		reveal(room, prompt)
	end
end

local function finishRun(room: Room, player: Player, state: State): (number, boolean)
	local first = room.standings[1]
	local won = room.kind == "Party" and first ~= nil and state.score == first.score
	local data = DataService.get(player)
	if data and room.daily and data.daily.day == room.daily.day then
		data.daily.done = true
	end
	local feathers = state.feathers + DataService.addFeathers(player, Config.RunFinishFeathers)
	-- Feather perks pay a share of the run's climb and finish Feathers at the end.
	local perk = state.perk
	if perk and perk.feathers then
		-- `feathers` already includes the 2x pass and the friend boost, and addFeathers counts them again.
		local share = feathers * perk.feathers / DataService.featherRate(player)
		feathers += DataService.addFeathers(player, math.floor(share))
	end
	DataService.finishRun(player, room.settings.scoring, state.score, state.best, won)
	return feathers, won
end

-- Ranked outcome for one climber: a forfeit decides it, otherwise the higher score wins.
local function rankedOutcome(room: Room, player: Player): (string, number, string)
	local opponent = { userId = 0, rp = Ranked.START_RP, name = "Opponent" }
	for _, entry in room.ranked or {} do
		if entry.userId ~= player.UserId then
			opponent = { userId = entry.userId, rp = entry.rp, name = entry.name }
		end
	end
	if room.forfeit then
		return if room.forfeit == player then "loss" else "win", opponent.rp, opponent.name
	end
	local mine, theirs = 0, 0
	for _, row in room.standings do
		if row.userId == player.UserId then
			mine = row.score
		elseif row.userId == opponent.userId then
			theirs = row.score
		end
	end
	return if mine > theirs then "win" elseif mine < theirs then "loss" else "draw",
		opponent.rp,
		opponent.name
end

local joinRun: (Player, any, any) -> ()
local function results(room: Room)
	room.phase = "Results"
	local mode: "DAILY" | "ENDLESS" | "PARTY" | "CLASSIC" | "RANKED" = if room.ranked
		then "RANKED"
		elseif room.daily then "DAILY"
		elseif room.settings.length == 0 then "ENDLESS"
		elseif room.kind == "Party" then "PARTY"
		else "CLASSIC"
	for player in room.members do
		local state = room.states[player]
		if not state and room.ranked then
			-- The opponent forfeited before the first prompt: still a ranked win.
			state = newState(room, player)
			room.states[player] = state
		end
		if not state then
			continue
		end
		local rankedView: { [string]: any }? = nil
		if room.ranked and not (room.rankedSettled or {})[player] then
			local result, opponentRp, opponentName = rankedOutcome(room, player)
			rankedView = RankedService.settle(player, opponentRp, result)
			if rankedView then
				rankedView.opponent = opponentName
				rankedView.forfeit = room.forfeit ~= nil
			end
		end
		local feathers, won = finishRun(room, player, state)
		if rankedView then
			won = rankedView.result == "win"
			feathers += rankedView.feathers
		end
		local profile = DataService.get(player)
		local prompts = if room.daily then Daily.Count else #state.rounds
		local percentile, z = Percentile.calculate(state.score, prompts)
		state.view = {
			mode = mode,
			prompts = prompts,
			maxScore = if mode == "ENDLESS" then nil else prompts * 100,
			newBest = state.altitude > state.bestBeforeRun,
			percentile = percentile,
			percentileZ = z,
			rounds = state.rounds,
			milestones = state.milestones,
			summit = state.summit,
			spoilerSafe = room.daily == nil or room.daily.day ~= Daily.today(),
			title = Scoring.titleFromCounts(room.settings.scoring, state.tierCounts),
			score = state.score,
			altitude = state.altitude,
			bestAltitude = if profile then profile.bestAltitude else state.best,
			tierCounts = state.tierCounts,
			standings = if room.kind == "Party" then room.standings else nil,
			outcomes = state.outcomes,
			feathers = feathers,
			won = won,
			daily = room.daily ~= nil,
			ranked = rankedView,
		}
		RankedService.publish(player)
		send(room, player)
		DataService.sendProfile(player)
		task.defer(DataService.save, player)
	end
	local queued = {}
	for player in room.members do
		if not room.states[player] and not room.ranked then
			table.insert(queued, player)
		end
	end
	close(room)
	for _, player in queued do
		joinRun(player, "Party", room.settings) -- a new player who came for a friend stays with the room
	end
	RoundService.refreshHome()
end

local function play(room: Room)
	if room.kind == "Party" then
		waitFor(room, function()
			return now() >= room.endsAt or room.forfeit ~= nil
		end)
	end
	while
		not room.closed
		and not room.forfeit
		and (room.settings.length == 0 or room.round < room.settings.length)
	do
		playRound(room)
		if room.finish then
			break
		end
	end
	if not room.closed then
		results(room)
	end
end

-- Until the egg is opened a new player climbs solo or joins a friend's room (joinCode, joinRoom).
function RoundService.join(player: Player, kind: any, rawSettings: any)
	if kind ~= "Solo" and DataService.get(player) and not DataService.hatched(player) then
		Remotes.Notice:FireClient(
			player,
			if kind == "Daily"
				then "Hatch your egg to open the Daily."
				else "Hatch your egg to open multiplayer. You can still join a friend."
		)
		return
	end
	joinRun(player, kind, rawSettings)
end

joinRun = function(player: Player, kind: any, rawSettings: any)
	RankedService.cancel(player)
	local settings = RunSettings.read(rawSettings)
	if
		not settings
		or (kind ~= "Party" and kind ~= "Solo" and kind ~= "Private" and kind ~= "Public" and kind ~= "Daily")
	then
		return
	end
	-- Private and Public are custom rooms (their own prompt count and timer); Party is quick-join.
	local isPrivate = kind == "Private"
	local isCustom = isPrivate or kind == "Public"
	if isCustom then
		if not table.find(RunSettings.RoomLengths, settings.length) then
			return
		end
		kind = "Party"
	end
	if not DataService.get(player) then
		Remotes.Notice:FireClient(player, "Your profile is still loading. Try again in a moment.")
		return
	end
	if rooms[player] then
		return
	end
	if kind == "Daily" then
		RoundService.joinDaily(player)
		return
	end
	-- Quick-join: pick the highest-population open public room (under capacity), or create one.
	local existing: Room? = nil
	if kind == "Party" and not isCustom then
		local bestCount = -1
		for _, candidate in publicRooms do
			if not candidate.closed then
				local count = memberCount(candidate)
				if count < Config.PartyCapacity and count > bestCount then
					bestCount = count
					existing = candidate
				end
			end
		end
	end
	if existing then
		rooms[player], existing.members[player] = existing, true
		syncRoomDirectory(existing)
		if existing.phase == "Gather" then
			broadcast(existing)
		else
			send(existing, player)
		end
		altitude(existing, player)
		RoundService.refreshHome()
		return
	end
	if kind == "Party" and not isCustom then
		settings.length = Config.SkyClimbRounds
		settings.seconds = nil
	end
	if kind == "Solo" then
		settings.seconds = nil
	end
	nextRoomId += 1
	local code: string? = nil
	if kind == "Party" then
		-- Six digits, unique among open rooms; registered in MemoryStoreService for cross-server joins.
		repeat
			code = string.format("%06d", math.random(0, 999999))
		until not codeRooms[code :: string]
	end
	local members = { [player] = true }
	local room: Room = {
		id = nextRoomId,
		kind = kind,
		code = code,
		host = player.DisplayName,
		settings = settings,
		members = members,
		states = {},
		departed = {},
		-- Solo players keep their deck across runs this session; Party rooms get a fresh one that
		-- remembers every member's saved history.
		deck = if kind == "Solo" then soloDeck(player) else PromptDeck.new(Prompts, nil, recallFor(members)),
		phase = if kind == "Party" then "Gather" else "Starting",
		endsAt = now() + (if isPrivate
			then Config.PrivateGatherSeconds
			elseif isCustom then Config.RoomGatherSeconds
			else Config.GatherSeconds),
		round = 0,
		prompt = nil,
		promptId = "",
		advance = false,
		finish = false,
		closed = false,
		standings = {},
		worker = nil,
	}
	rooms[player] = room
	if code then
		codeRooms[code] = room
		if isPrivate then
			privateRooms[code] = room
		elseif kind == "Party" then
			publicRooms[room.id] = room
			if not isCustom then
				party = room
			end
		end
		syncRoomDirectory(room)
	elseif kind == "Party" then
		publicRooms[room.id] = room
		if not isCustom then
			party = room
		end
	end
	if kind == "Party" then
		broadcast(room)
	end
	RoundService.refreshHome()
	local worker = coroutine.create(play)
	room.worker = worker
	task.spawn(worker, room)
end

-- Daily: fixed seven prompts for the UTC day, one attempt, resumable after leaving.
function RoundService.joinDaily(player: Player)
	local data = DataService.get(player)
	if not data or rooms[player] then
		return
	end
	local day = Daily.today()
	if data.daily.day ~= day then
		data.daily = {
			day = day,
			round = 0,
			score = 0,
			altitude = 0,
			feathers = 0,
			cushionUsed = false,
			done = false,
			tierCounts = {},
		}
	end
	local progress = data.daily
	if progress.done then
		Remotes.Notice:FireClient(player, "You've climbed today's Daily. A new one starts at 00:00 UTC.")
		return
	end
	if not progress.perkTier then
		progress.perkMascot = progress.perkMascot or data.equippedMascot
	end
	local bestBeforeRun: number = progress.bestBeforeRun or data.bestAltitude
	progress.bestBeforeRun = bestBeforeRun
	nextRoomId += 1
	local room: Room = {
		id = nextRoomId,
		kind = "Solo",
		code = nil,
		host = player.DisplayName,
		daily = { day = day, prompts = dailyPrompts(day) },
		settings = { scoring = "Crowd", length = Daily.Count, topic = "All" },
		members = { [player] = true },
		states = {},
		departed = {},
		deck = soloDeck(player), -- Daily prompts are fixed; the deck stays shared with the player's runs
		phase = "Starting",
		endsAt = now(),
		round = progress.round,
		prompt = nil,
		promptId = "",
		advance = false,
		finish = false,
		closed = false,
		standings = {},
		worker = nil,
	}
	if progress.round > 0 then
		local state = newState(room, player)
		state.bestBeforeRun = bestBeforeRun
		state.score, state.altitude, state.best = progress.score, progress.altitude, progress.altitude
		state.cushionUsed, state.feathers = progress.cushionUsed, progress.feathers
		for name, count in progress.tierCounts do
			if state.tierCounts[name] then
				state.tierCounts[name] = count
			end
		end
		room.states[player] = state
	end
	rooms[player] = room
	RoundService.refreshHome()
	local worker = coroutine.create(play)
	room.worker = worker
	task.spawn(worker, room)
end

-- True when someone in the room is this player's friend. Yields.
local function friendInside(player: Player, room: Room): boolean
	for member in table.clone(room.members) do
		local ok, friends = pcall(player.IsFriendsWithAsync, player, member.UserId)
		if ok and friends then
			return true
		end
	end
	return false
end

-- Joins an open public room picked from the room list.
function RoundService.joinRoom(player: Player, id: any)
	RankedService.cancel(player)
	if type(id) ~= "number" or not DataService.get(player) or rooms[player] then
		return
	end
	local room = publicRooms[id]
	if room and not room.closed and not DataService.hatched(player) and not friendInside(player, room) then
		Remotes.Notice:FireClient(player, "Hatch your egg first, or join a room with a friend in it.")
		return
	end
	-- The friend check yields, so look again.
	if rooms[player] or player.Parent ~= Players then
		return
	end
	if not room or room.closed then
		Remotes.Notice:FireClient(player, "That room has closed.")
		return
	end
	local count = 0
	for _ in room.members do
		count += 1
	end
	if count >= Config.PartyCapacity then
		Remotes.Notice:FireClient(player, "That room is full.")
		return
	end
	rooms[player], room.members[player] = room, true
	syncRoomDirectory(room)
	if room.phase == "Gather" then
		broadcast(room)
	else
		send(room, player)
	end
	altitude(room, player)
	RoundService.refreshHome()
end

function RoundService.joinCode(player: Player, rawCode: any)
	RankedService.cancel(player)
	if type(rawCode) ~= "string" then
		Remotes.Notice:FireClient(player, "Party codes have six digits.")
		return
	end
	local code = rawCode:gsub("%s+", "")
	if not code:match("^%d%d%d%d%d%d$") then
		Remotes.Notice:FireClient(player, "Party codes have six digits.")
		return
	end
	if not DataService.get(player) then
		Remotes.Notice:FireClient(player, "Your profile is still loading. Try again in a moment.")
		return
	end
	if rooms[player] then
		return
	end
	local room = codeRooms[code] or privateRooms[code]
	if room and not room.closed then
		if memberCount(room) >= Config.PartyCapacity then
			Remotes.Notice:FireClient(player, "That party is full.")
			return
		end
		rooms[player], room.members[player] = room, true
		syncRoomDirectory(room)
		if room.phase == "Gather" then
			broadcast(room)
		else
			send(room, player)
		end
		altitude(room, player)
		RoundService.refreshHome()
		return
	end

	-- Not on this server: check MemoryStoreService for another server instance hosting this code.
	local map = roomMap
	if map then
		local ok, entry = pcall(function()
			return map:GetAsync(code)
		end)
		if ok and type(entry) == "table" and type(entry.jobId) == "string" and entry.jobId ~= "" then
			if entry.jobId == game.JobId then
				Remotes.Notice:FireClient(player, "That room has closed.")
				return
			end
			if (entry.players or 0) >= Config.PartyCapacity then
				Remotes.Notice:FireClient(player, "That party is full.")
				return
			end
			if RunService:IsStudio() then
				Remotes.Notice:FireClient(
					player,
					"Room found on another server; cross-server teleport is disabled in Studio."
				)
				return
			end
			local options = Instance.new("TeleportOptions")
			options.ServerInstanceId = entry.jobId
			options:SetTeleportData({ joinRoomCode = code })
			local tpOk, tpErr = pcall(function()
				TeleportService:TeleportAsync(entry.placeId or game.PlaceId, { player }, options)
			end)
			if not tpOk then
				warn("[Noillirk] Cross-server join teleport failed:", tpErr)
				Remotes.Notice:FireClient(player, "Could not teleport to that room. Try again.")
			end
			return
		end
	end
	Remotes.Notice:FireClient(player, "No open party has that code.")
end

local function leave(player: Player): boolean
	local room = rooms[player]
	if not room then
		return false
	end
	local settled = false
	local state = room.states[player]
	local prompt = room.prompt
	local decided = room.phase == "Reveal" and finalRound(room)
	if room.ranked and not room.closed and room.phase ~= "Results" and not room.forfeit then
		if decided and state then
			-- The final reveal already fixed the result: settle it now instead of forfeiting.
			local result, opponentRp = rankedOutcome(room, player)
			RankedService.settle(player, opponentRp, result)
			finishRun(room, player, state)
			local settledSet = room.rankedSettled or {}
			settledSet[player] = true
			room.rankedSettled = settledSet
		else
			-- Leaving mid-match is a forfeit loss; the opponent is awarded the win.
			room.forfeit = player
			room.finish = true
			RankedService.forfeit(player)
		end
		settled = true
	elseif state then
		if room.phase == "Round" and prompt and state.action then
			settleRound(room, prompt, player, state)
			table.insert(room.departed, { name = player.DisplayName, rank = state.rank })
			settled = true
		elseif room.phase == "Reveal" and finalRound(room) then
			finishRun(room, player, state)
			settled = true
		end
	end
	rooms[player] = nil
	room.members[player], room.states[player] = nil, nil
	if next(room.members) == nil then
		close(room)
	else
		syncRoomDirectory(room)
		if room.phase == "Gather" then
			broadcast(room)
		else
			altitude(room)
		end
	end
	return settled
end

function RoundService.leave(player: Player)
	if leave(player) then
		task.defer(DataService.save, player)
	end
	DataService.sendProfile(player) -- also refreshes the lobby's Daily resume status
	Remotes.State:FireClient(player, "Home", homeInfo())
	RoundService.refreshHome()
end

function RoundService.busy(player: Player): boolean
	return rooms[player] ~= nil
end

-- Ranked 1v1: seven shared prompts from one random topic, a fixed 25 s clock, cosmetic-only perks,
-- and a VS face-off during the short gather phase.
function RoundService.startRanked(a: Player, b: Player)
	local dataA, dataB = DataService.get(a), DataService.get(b)
	if rooms[a] or rooms[b] or not dataA or not dataB then
		return
	end
	local topics = {}
	for id in Topics.Labels do
		if id ~= "All" then
			table.insert(topics, id)
		end
	end
	table.sort(topics)
	local vs = {}
	for _, pair in { { a, dataA }, { b, dataB } } do
		local player, data = pair[1] :: Player, pair[2] :: any
		table.insert(vs, {
			userId = player.UserId,
			name = player.Name,
			display = player.DisplayName,
			mascot = DataService.pet(data),
			skin = data.equippedSkin,
			rp = data.ranked.rp,
			badge = if data.ranked.placements < Ranked.PLACEMENTS
				then 1
				else Ranked.tierIndex(data.ranked.rp) + 1,
		})
	end
	nextRoomId += 1
	local members = { [a] = true, [b] = true }
	local room: Room = {
		id = nextRoomId,
		kind = "Party",
		code = nil,
		host = a.DisplayName,
		settings = {
			scoring = "Crowd",
			length = Ranked.ROUNDS,
			topic = topics[math.random(#topics)],
			seconds = Ranked.SECONDS,
		},
		members = members,
		states = {},
		departed = {},
		deck = PromptDeck.new(Prompts, nil, recallFor(members)),
		phase = "Gather",
		endsAt = now() + Config.RankedVsSeconds,
		round = 0,
		prompt = nil,
		promptId = "",
		advance = false,
		finish = false,
		closed = false,
		standings = {},
		worker = nil,
		ranked = vs,
	}
	rooms[a], rooms[b] = room, room
	broadcast(room)
	altitude(room)
	RoundService.refreshHome()
	local worker = coroutine.create(play)
	room.worker = worker
	task.spawn(worker, room)
end

function RoundService.playerRemoving(player: Player)
	leave(player)
	RoundService.refreshHome(player)
end

-- Who sees this player's emotes: everyone in their room, or just themselves in the lobby.
function RoundService.audience(player: Player): { Player }
	local room = rooms[player]
	if not room then
		return { player }
	end
	local list = {}
	for member in room.members do
		table.insert(list, member)
	end
	return list
end

function RoundService.sync(player: Player)
	RankedService.sync(player)
	DataService.sendProfile(player)
	local pendingCode = pendingTeleportCodes[player]
	if pendingCode and not rooms[player] and DataService.get(player) then
		pendingTeleportCodes[player] = nil
		RoundService.joinCode(player, pendingCode)
		if rooms[player] then
			return
		end
	end
	local room = rooms[player]
	if room then
		send(room, player)
		altitude(room, player)
	else
		Remotes.State:FireClient(player, "Home", homeInfo())
	end
end

function RoundService.start()
	Players.PlayerAdded:Connect(function(player)
		local joinData = player:GetJoinData()
		local tpData = if joinData then joinData.TeleportData else nil
		if type(tpData) == "table" and type(tpData.joinRoomCode) == "string" then
			pendingTeleportCodes[player] = tpData.joinRoomCode
		end
		task.defer(RoundService.refreshHome)
	end)
	Players.PlayerRemoving:Connect(function(player)
		pendingTeleportCodes[player] = nil
		soloDecks[player] = nil
	end)
end

return RoundService
