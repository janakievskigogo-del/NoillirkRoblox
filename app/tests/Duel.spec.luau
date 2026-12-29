-- Two deterministic clients with the production queue, room worker, scoring and settlement.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local state = require("../src/client/Screens/DuelState")
local ranked = require("../src/shared/Ranked")
local function noop() end
local now = 100
local players = { PlayerRemoving = { Connect = noop } }
local function user(n)
	return {
		Name = "User" .. n,
		DisplayName = "Identical",
		UserId = n,
		Parent = players,
		client = state.new(),
	}
end
local a, b = user(1), user(2)
function players:GetPlayers()
	return { a, b }
end
function players:GetPlayerByUserId(id)
	return ({ a, b })[id]
end
local services = { Players = players, RunService = {
	IsStudio = function()
		return true
	end,
} }
local worker, matcher, room
local taskMock = { wait = coroutine.yield, cancel = coroutine.close, defer = noop, delay = noop }
function taskMock.spawn(fn, arg)
	if type(fn) == "thread" then
		worker, room = fn, arg
		assert(coroutine.resume(worker, arg))
	elseif not matcher then
		matcher = coroutine.create(fn)
		assert(coroutine.resume(matcher))
	end
end
local function tick(seconds)
	now += seconds
	local ok, msg = coroutine.resume(worker)
	assert(ok, tostring(msg) .. "\n" .. debug.traceback(worker))
end
local remote = {}
for _, key in { "State", "Ranked", "Hint", "Bounce", "Altitude", "Notice" } do
	remote[key] = {
		FireClient = function(_, u, kind, p, reason)
			if key == "Ranked" then
				assert(not p or not p.rp)
				state.status(u.client, p, reason)
			elseif key == "State" and kind ~= "HomeInfo" then
				u.phase, u.payload = kind, p
				if kind ~= "Locked" then
					local duplicate = kind == "Gather" and u.client.mode == "Gather"
					assert(state.receive(u.client, kind, p, u.UserId) ~= duplicate, kind)
				end
			elseif key == "Hint" then
				u.hint = p
			elseif key == "Bounce" then
				u.bounced = true
			end
		end,
	}
end
local data = {
	get = function(u)
		return u.data
	end,
	hatched = function()
		return true
	end,
	pet = function(d)
		return d.equippedMascot
	end,
	sendProfile = noop,
	save = noop,
	rollSeason = noop,
	hasPass = function()
		return true
	end,
	addFeathers = function(_, v)
		return v
	end,
	finishRun = function(u)
		u.finishes += 1
		return 0
	end,
}
local prompt = {
	text = "Concert",
	id = 10,
	topic = "Music",
	answers = {
		{ text = "Lights", share = 25 },
		{ text = "Stage", share = 14 },
	},
}
local mods = {
	DataService = data,
	Remotes = remote,
	Ranked = ranked,
	Topics = { Labels = { Music = "Music" } },
	Landmarks = {},
	Scenic = {},
	Daily = {},
	RunSettings = {},
	Catalog = {},
	Scoring = require("../src/shared/Scoring"),
	AltitudeCurve = require("../src/shared/AltitudeCurve"),
	Percentile = require("../src/shared/Percentile"),
	PrimeClimb = require("../src/shared/PrimeClimb"),
	PromptDeck = {
		new = function()
			return {
				draw = function()
					return prompt
				end,
			}
		end,
		record = noop,
	},
	Prompts = {
		Labels = { Music = "Music" },
		resolve = function(_, s)
			for i, row in prompt.answers do
				if s == row.text then
					return i, row
				end
			end
			if s == "drums" then
				return nil, nil, "Drums"
			end
		end,
	},
}
services.ReplicatedStorage = {
	WaitForChild = function()
		return mods
	end,
}
services.ServerStorage = mods
local function load(path)
	local env = table.clone(roblox)
	env.game = {
		GetService = function(_, name)
			return services[name] or {}
		end,
	}
	env.task = taskMock
	env.workspace = {
		GetServerTimeNow = function()
			return now
		end,
	}
	env.require = function(m)
		return assert(m)
	end
	env.script = { Parent = mods }
	return luau.load(fs.readFile("src/" .. path .. ".luau"), { debugName = path, environment = env })()
end
mods.Config = load("shared/Config")
mods.RunSettings = load("shared/RunSettings")
mods.Catalog.mascot = function()
	return { rarity = "GROUNDED" }
end
mods.Perks = load("shared/Perks")
mods.RankedService = load("server/RankedService")
local q = mods.RankedService
local r = load("server/RoundService")
q.start(r.busy, r.startRanked)
q.request(a, "queue")
assert(not q.inQueue(a))
local function reset(u)
	u.data = {
		ranked = ranked.new("2026-12"),
		bestAltitude = 0,
		recentPrompts = {},
		equippedMascot = "Capybara",
		tokens = { HintPeek = 1, SkipPrompt = 1, ReInflateRevive = 1 },
	}
	u.data.ranked.placements = 3
	u.data.ranked.rp = 1725
	u.finishes = 0
end
reset(a)
reset(b)
q.request(a, "queue")
now += 2
q.request(a, "queue")
a.client = state.new()
r.sync(a)
assert(a.client.since == 100 and a.client.mode == "Searching")
q.request(a, "cancel")
assert(a.client.mode == "Closed" and not q.inQueue(a))
local function pair()
	for _, u in { a, b } do
		if u.client.room ~= 0 then
			r.sync(u)
		end
		q.request(u, "queue")
	end
	assert(state.request(a.client, "cancel"))
	assert(not state.status(a.client, nil, nil))
	assert(coroutine.resume(matcher))
	q.request(a, "cancel")
	assert(a.phase == "Gather" and b.phase == "Gather" and a.client.mode == "Gather")
	assert(a.client.rival.userId == 2 and b.client.rival.userId == 1)
	assert(not a.client.rival.rp and a.payload.endsAt == b.payload.endsAt)
	assert(not state.receive(a.client, "Gather", a.payload, 1))
end
pair()
tick(6)
for n = 1, 7 do
	local p = a.payload
	assert(a.phase == "Round" and b.phase == "Round" and p.round == n)
	assert(p.text == b.payload.text and p.endsAt == b.payload.endsAt and p.answerDuration == 25)
	assert(not p.players and not p.board and not p.ranked[1].answer)
	assert(not state.receive(a.client, "Round", { ranked = p.ranked, room = p.room + 1, round = n }, 1))
	assert(
		not state.receive(
			a.client,
			"Reveal",
			{ ranked = p.ranked, room = p.room, round = n, promptId = "old" },
			1
		)
	)
	for _, u in { a, b } do
		r.redeem(u, "HintPeek", p.room, p.promptId)
		r.redeem(u, "SkipPrompt", p.room, p.promptId)
		assert(
			not u.hint
				and u.data.tokens.HintPeek == 1
				and u.data.tokens.SkipPrompt == 1
				and not room.states[u].action
				and not room.states[u].perk
		)
	end
	r.submit(a, "old", "Lights")
	assert(a.phase == "Round")
	if n == 1 then
		r.submit(a, p.promptId, "?")
		assert(a.bounced)
		now += 1
	end
	if n == 7 then
		room.states[a].score = 260
		room.states[b].score = 288
	end
	r.submit(a, p.promptId, if n == 2 then "drums" else "Lights")
	assert(a.phase == "Locked" and b.phase == "Round" and not b.payload.players)
	if n ~= 3 then
		r.submit(b, p.promptId, if n == 1 then "Lights" else "Stage")
	else
		tick(24)
		assert(b.phase == "Round")
		now += 1
		r.submit(b, p.promptId, "Lights")
		assert(b.phase == "Round")
	end
	tick(0.1)
	assert(a.phase == "Reveal" and b.phase == "Reveal")
	if n == 2 then
		assert(state.find(a.payload.players, 1).answer == "Drums (off the board)")
	end
	if n == 3 then
		assert(state.find(a.payload.players, 2).answer == "No answer")
	end
	if n == 7 then
		assert(a.client.highlight == "YOU TOOK THE LEAD" and b.client.highlight == "RIVAL TOOK THE LEAD")
		assert(a.payload.score == 360 and b.payload.score == 352)
		r.playerRemoving(b)
	end
	tick(10)
end
assert(a.phase == "Results" and a.payload.ranked.delta == 27 and a.data.ranked.rp == 1752)
assert(
	b.data.ranked.rp < 1725
		and b.data.ranked.matches == 1
		and a.data.ranked.matches == 1
		and a.finishes == 1
		and b.finishes == 1
)
local old = a.payload
r.leave(a)
assert(not state.receive(a.client, "Results", old, 1))
for _, start in { 0, 6 } do
	reset(a)
	reset(b)
	b.data.ranked.placements = 2
	pair()
	assert(a.client.rival.badge == 1)
	tick(start)
	r.leave(b)
	tick(1)
	assert(a.phase == "Results" and a.payload.ranked.forfeit and a.payload.ranked.result == "win")
	assert(b.data.ranked.placements == 3 and b.data.ranked.matches == 1 and a.data.ranked.matches == 1)
end
reset(a)
reset(b)
pair()
tick(6)
for n = 1, 7 do
	tick(26)
	tick(10)
end
assert(a.payload.ranked.result == "draw" and b.payload.ranked.result == "draw")
assert(a.data.tokens.ReInflateRevive == 1 and b.data.tokens.ReInflateRevive == 1)
print(
	"Both queue clients, 7 rounds, privacy, boosts, deadline, mirrored lead, disconnect, forfeits and draw passed"
)
r.leave(a)
r.join(a, "Solo", { topic = "Music", scoring = "Crowd", length = 7 })
local p = a.payload
assert(a.phase == "Round" and not p.ranked)
r.redeem(a, "HintPeek", p.room, p.promptId)
assert(a.hint[1] == "Lights" and a.data.tokens.HintPeek == 0)
r.redeem(a, "SkipPrompt", p.room, p.promptId)
assert(a.phase == "Locked" and a.data.tokens.SkipPrompt == 0)
print("Non-Ranked hints and skips still consume their tokens")
