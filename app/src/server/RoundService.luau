--!strict
-- Noillirk runs are started by the first opt-in and scoped to their room.

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Prompts = require(game:GetService("ServerStorage").Prompts)
local Scoring = require(Shared.Scoring)
local FuzzyMatcher = require(Shared.FuzzyMatcher)
local RunSettings = require(Shared.RunSettings)
local DataService = require(script.Parent.DataService)

type State = {
	score: number,
	altitude: number,
	best: number,
	balloons: number,
	reserveBalloon: boolean,
	coins: number,
	rank: number?,
	tier: Scoring.Tier?,
	lastTier: string?,
	lastSubmit: number,
	action: string?,
	hinted: boolean,
	reported: boolean,
	outcomes: { [string]: number },
	tierCounts: { [string]: number },
	view: { [string]: any }?,
}
type Standing = { rank: number, userId: number, name: string, score: number, altitude: number }
type Room = {
	id: number,
	kind: "Party" | "Solo",
	settings: RunSettings.Settings,
	members: { [Player]: boolean },
	states: { [Player]: State },
	departed: { { name: string, rank: number? } },
	decks: { [string]: { Prompts.Prompt } },
	categoryTurn: number,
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
}

local RoundService = {}
local rooms: { [Player]: Room } = {}
local party: Room?
local nextRoomId = 0
local reports: { [string]: { [number]: boolean } } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function newState(player: Player): State
	local counts = {}
	for _, tier in Scoring.Tiers do
		counts[tier.name] = 0
	end
	return {
		score = 0,
		altitude = 0,
		best = 0,
		balloons = Config.StartBalloons,
		reserveBalloon = DataService.hasPass(player, "ExtraBalloon"),
		coins = 0,
		rank = nil,
		tier = nil,
		lastTier = nil,
		lastSubmit = -math.huge,
		action = nil,
		hinted = false,
		reported = false,
		outcomes = { board = 0, top = 0, passed = 0, timeout = 0, missed = 0 },
		tierCounts = counts,
		view = nil,
	}
end

local function publicRoom(room: Room): { [string]: any }
	return {
		room = room.id,
		kind = room.kind,
		settings = room.settings,
		round = room.round,
		total = room.settings.length,
		endsAt = room.endsAt,
		promptId = room.promptId,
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
	return { online = online, climbing = climbing, standings = standings, party = party ~= nil }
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
		payload.text = room.prompt.text
		payload.category = Prompts.Labels[room.prompt.category]
		payload.answered = state.action ~= nil
		payload.lastTier = state.lastTier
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
			mascot = if data then data.equippedMascot else Config.Mascots[1].id,
			altitude = state.altitude,
			balloons = state.balloons,
			score = state.score,
		})
	end
	if only then
		Remotes.Altitude:FireClient(only, room.id, list)
	else
		for player in room.members do
			Remotes.Altitude:FireClient(player, room.id, list)
		end
	end
end

local function nextPrompt(room: Room): Prompts.Prompt
	local category = room.settings.topic
	if category == "All" then
		room.categoryTurn = room.categoryTurn % #Prompts.Categories + 1
		category = Prompts.Categories[room.categoryTurn]
	end
	local deck: { Prompts.Prompt } = room.decks[category] or {}
	if #deck == 0 then
		deck = table.clone(Prompts.ByCategory[category])
		for i = #deck, 2, -1 do
			local j = math.random(i)
			deck[i], deck[j] = deck[j], deck[i]
		end
		room.decks[category] = deck
	end
	return table.remove(deck) :: Prompts.Prompt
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
		or submittedAt >= room.endsAt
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
	local rank, answer = FuzzyMatcher.match(text, answers)
	if not rank or not answer then
		Remotes.Bounce:FireClient(
			player,
			room.promptId,
			"Not recognized — bounce back and try another answer!"
		)
		return
	end
	state.rank = rank
	state.tier = Scoring.tier(room.settings.scoring, answer.share, rank, #answers)
	state.action = "submit"
	Remotes.State:FireClient(
		player,
		"Locked",
		{ room = room.id, promptId = room.promptId, text = "Locked in" }
	)
end

function RoundService.pass(player: Player, promptId: any)
	local room, state = active(player, promptId, "Round")
	if room and state and not state.action and now() < room.endsAt then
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
	if room and state and room.kind == "Solo" and now() >= room.endsAt then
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
		or roomId ~= room.id
		or not room.prompt
		or now() >= room.endsAt
		or not state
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

local function settleRound(room: Room, prompt: Prompts.Prompt, player: Player, state: State): boolean
	local scoring: Scoring.Mode = room.settings.scoring
	local rank, count = state.rank, #prompt.answers
	local tier = state.tier
	local lift = if tier then Scoring.awardedLift(tier, state.altitude, Config.MaxAltitude) else 0
	local points = if tier then tier.points else 0
	local passed = state.action == "pass" or state.action == "skip"
	local top = rank ~= nil and rank == (if scoring == "Crowd" then 1 else count)
	local outcome = if top then "top" elseif rank then "board" elseif passed then "passed" else "timeout"
	state.outcomes[outcome] += 1
	if tier then
		state.tierCounts[tier.name] += 1
		state.lastTier = tier.name
	end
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
	state.coins += DataService.addCoins(player, math.floor(points / 10) * Config.CoinsPerTenPoints)
	state.view = {
		text = prompt.text,
		category = Prompts.Labels[prompt.category],
		rank = rank,
		tier = if tier then tier.name else nil,
		band = if tier then tier.name else nil,
		lastTier = state.lastTier,
		lift = lift,
		gained = points,
		altitude = state.altitude,
		score = state.score,
		balloons = state.balloons,
		popped = popped,
		usedReserve = usedReserve,
		saved = saved,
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

local function reveal(room: Room, prompt: Prompts.Prompt)
	room.phase = "Reveal"
	room.endsAt = now() + (if room.kind == "Party" then Config.RevealSeconds else 0.8)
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
	for player, state in room.states do
		leaderboardChanged = settleRound(room, prompt, player, state) or leaderboardChanged
		local view = state.view :: { [string]: any }
		view.board, view.participants = board, count
		if state.balloons == 0 then
			room.finish = true
		end
		view.finished = finalRound(room)
		DataService.sendProfile(player)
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
		return room.advance or ((room.kind == "Party" or finalRound(room)) and now() >= room.endsAt)
	end)
end

local function playRound(room: Room)
	room.round += 1
	table.clear(room.departed)
	room.phase = "Round"
	room.endsAt = now() + Config.RoundSeconds
	local prompt = nextPrompt(room)
	room.prompt = prompt
	room.promptId = tostring(room.id) .. "/" .. tostring(room.round) .. "/" .. prompt.id
	for player in room.members do
		local state = room.states[player] or newState(player)
		room.states[player] = state
		state.rank, state.action, state.hinted, state.reported = nil, nil, false, false
		state.tier = nil
	end
	broadcast(room)
	altitude(room)
	waitFor(room, function()
		if now() >= room.endsAt then
			return true
		end
		for _, state in room.states do
			if not state.action then
				return false
			end
		end
		return true
	end)
	if not room.closed then
		reveal(room, prompt)
	end
end

local function finishRun(room: Room, player: Player, state: State): (number, boolean)
	local first = room.standings[1]
	local won = room.kind == "Party" and first ~= nil and state.score == first.score
	local coins = state.coins + DataService.addCoins(player, Config.RunFinishCoins)
	coins += DataService.finishRun(player, room.settings.scoring, state.score, state.best, won)
	return coins, won
end

local function results(room: Room)
	room.phase = "Results"
	for player in room.members do
		local state = room.states[player]
		if not state then
			continue
		end
		local coins, won = finishRun(room, player, state)
		local profile = DataService.get(player)
		state.view = {
			title = Scoring.titleFromCounts(room.settings.scoring, state.tierCounts),
			score = state.score,
			altitude = state.altitude,
			bestAltitude = if profile then profile.bestAltitude else state.best,
			tierCounts = state.tierCounts,
			standings = if room.kind == "Party" then room.standings else nil,
			outcomes = state.outcomes,
			coins = coins,
			won = won,
		}
		send(room, player)
		DataService.sendProfile(player)
		task.defer(DataService.save, player)
	end
	local queued = {}
	for player in room.members do
		if not room.states[player] then
			table.insert(queued, player)
		end
	end
	close(room)
	for _, player in queued do
		RoundService.join(player, "Party", room.settings)
	end
	RoundService.refreshHome()
end

local function play(room: Room)
	if room.kind == "Party" then
		waitFor(room, function()
			return now() >= room.endsAt
		end)
	end
	while not room.closed and (room.settings.length == 0 or room.round < room.settings.length) do
		playRound(room)
		if room.finish then
			break
		end
	end
	if not room.closed then
		results(room)
	end
end

function RoundService.join(player: Player, kind: any, rawSettings: any)
	local settings = RunSettings.read(rawSettings)
	if not settings or (kind ~= "Party" and kind ~= "Solo") then
		return
	end
	if not DataService.get(player) then
		Remotes.Notice:FireClient(player, "Your profile is still loading. Try again in a moment.")
		return
	end
	if rooms[player] then
		return
	end
	-- A Party with other scoring/topic is left running; this player opens the new open Party instead.
	local existing = if kind == "Party"
			and party
			and party.settings.scoring == settings.scoring
			and party.settings.topic == settings.topic
		then party
		else nil
	if existing then
		rooms[player], existing.members[player] = existing, true
		if existing.phase == "Gather" then
			broadcast(existing)
		else
			send(existing, player)
		end
		altitude(existing, player)
		RoundService.refreshHome()
		return
	end
	if kind == "Party" then
		settings.length = Config.SkyClimbRounds
	end
	nextRoomId += 1
	local room: Room = {
		id = nextRoomId,
		kind = kind,
		settings = settings,
		members = { [player] = true },
		states = {},
		departed = {},
		decks = {},
		categoryTurn = math.random(#Prompts.Categories),
		phase = if kind == "Party" then "Gather" else "Starting",
		endsAt = now() + Config.GatherSeconds,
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
	if kind == "Party" then
		party = room
		broadcast(room)
	end
	RoundService.refreshHome()
	local worker = coroutine.create(play)
	room.worker = worker
	task.spawn(worker, room)
end

local function leave(player: Player): boolean
	local room = rooms[player]
	if not room then
		return false
	end
	local settled = false
	local state = room.states[player]
	local prompt = room.prompt
	if state then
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
	elseif room.phase == "Gather" then
		broadcast(room)
	else
		altitude(room)
	end
	return settled
end

function RoundService.leave(player: Player)
	if leave(player) then
		DataService.sendProfile(player)
		task.defer(DataService.save, player)
	end
	Remotes.State:FireClient(player, "Home", homeInfo())
	RoundService.refreshHome()
end

function RoundService.playerRemoving(player: Player)
	leave(player)
	RoundService.refreshHome(player)
end

function RoundService.sync(player: Player)
	local room = rooms[player]
	if room then
		send(room, player)
		altitude(room, player)
	else
		Remotes.State:FireClient(player, "Home", homeInfo())
	end
	DataService.sendProfile(player)
end

function RoundService.start()
	Players.PlayerAdded:Connect(function()
		task.defer(RoundService.refreshHome)
	end)
end

return RoundService
