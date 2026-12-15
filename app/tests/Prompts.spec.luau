--!strict
-- lune run tests/Prompts.spec
-- The Noillirk survey bank exactly as the server loads it (Bank.new over the generated topic packs and
-- lexicons): 9 topics x 40 boards with 8 Universal Consensus boards each, share shapes per tier,
-- 8-12 collision-free aliases per answer, rule compliance, a ToS word scan, no near-duplicate titles or
-- recycled boards, the resolver on every board answer and every valid off-board answer, matcher edge
-- cases on real boards, and PromptDeck memory across runs and lobbies.

local FuzzyMatcher = require("../src/shared/FuzzyMatcher")
local Topics = require("../src/shared/Topics")
local Scoring = require("../src/shared/Scoring")
local Daily = require("../src/shared/Daily")
local Bank = require("../src/shared/Prompts/Bank")
local Pools = require("../src/shared/Prompts/Pools")
local PromptDeck = require("../src/server/PromptDeck")

local started = os.clock()
local bad = 0
local function fail(message: string)
	bad += 1
	if bad <= 80 then
		print("  FAIL " .. message)
	end
end

local packs: { [string]: { { any } } } = {}
for _, topic in Topics.Categories do
	packs[topic] = require(`../src/shared/Prompts/{topic}`) :: any
end
local bank = Bank.new(FuzzyMatcher :: any, Topics :: any, packs, Pools :: any)
local normalize = FuzzyMatcher.normalize
type Prompt = Bank.Prompt

-- (1) Topics, ids and board types --------------------------------------------------------------
local PER_TOPIC, CONSENSUS_PER_TOPIC = 40, 8
if #Topics.Categories ~= 9 then
	fail(`{#Topics.Categories} topics, expected 9`)
end
if Topics.Categories[1] ~= "TikTokGenZ" or Topics.Labels.TikTokGenZ ~= "TikTok / Gen Z" then
	fail("TikTok / Gen Z must be the first topic pill")
end
if Topics.Labels.All ~= "All Topics" then
	fail('the "All" pill must read "All Topics"')
end
local all: { Prompt } = {}
for index, topic in Topics.Categories do
	if not Topics.Labels[topic] or #topic > 24 then
		fail(`{topic}: missing label or key longer than 24 chars`)
	end
	local list = bank.ByCategory[topic]
	if #list ~= PER_TOPIC then
		fail(`{topic}: {#list} prompts, expected {PER_TOPIC}`)
	end
	local consensus = 0
	for _, prompt in list do
		table.insert(all, prompt)
		if prompt.id // 1000 ~= index or prompt.id % 1000 == 0 then
			fail(`#{prompt.id} sits outside {topic}'s id block {index}001-{index}999`)
		end
		if bank.get(prompt.id) ~= prompt then
			fail(`#{prompt.id} is not indexed by id`)
		end
		if prompt.topic ~= topic or prompt.category ~= Topics.Labels[topic] then
			fail(`#{prompt.id}: topic {prompt.topic} / {prompt.category} does not match {topic}`)
		end
		if prompt.question == "" or prompt.text ~= prompt.question then
			fail(`#{prompt.id}: missing question text`)
		end
		if prompt.boardType == "UniversalConsensus" then
			consensus += 1
		end
	end
	if consensus ~= CONSENSUS_PER_TOPIC then
		fail(`{topic}: {consensus} Universal Consensus boards, expected {CONSENSUS_PER_TOPIC}`)
	end
end
if #all ~= 360 then
	fail(`{#all} prompts, expected 360`)
end
if #bank.ByBoardType.UniversalConsensus ~= 72 or #bank.ByBoardType.CompetitiveSpread ~= 288 then
	fail(
		`board types {#bank.ByBoardType.UniversalConsensus} U / {#bank.ByBoardType.CompetitiveSpread} C, expected 72 / 288`
	)
end

-- (2) Board shapes: 35-40 answers in rank order, shares in tenths summing to exactly 100%, each rank's
-- share inside its tier's band, and True Noillirk only on a consensus board's #1.
local BANDS: { [string]: { [string]: { number } } } = {
	UniversalConsensus = {
		["True Noillirk"] = { 600, 700 },
		["Jet Stream"] = { 30, 60 },
		["Cloud Nine"] = { 10, 25 },
		Kite = { 2, 8 },
		Treetop = { 2, 8 },
		Grounded = { 2, 8 },
	},
	CompetitiveSpread = {
		["Sky High"] = { 160, 240 },
		["Jet Stream"] = { 70, 120 },
		["Cloud Nine"] = { 30, 60 },
		Kite = { 12, 25 },
		Treetop = { 6, 11 },
		Grounded = { 2, 5 },
	},
}
local U_TAIL = { 120, 150 } -- ranks 10+ together on a consensus board
local answerCount, aliasCount = 0, 0
for _, prompt in all do
	local tag = `#{prompt.id}`
	local n = #prompt.answers
	if n < 35 or n > 40 then
		fail(`{tag}: {n} answers, need 35-40`)
	end
	answerCount += n
	local total, tail, last = 0, 0, math.huge
	for rank, answer in prompt.answers do
		if answer.rank ~= rank or answer.share ~= answer.pct then
			fail(`{tag} rank {rank}: record out of order`)
		end
		local tenths = math.round(answer.pct * 10)
		if math.abs(answer.pct * 10 - tenths) > 1e-6 or tenths <= 0 then
			fail(`{tag} rank {rank}: share {answer.pct} is not a positive tenth of a percent`)
		end
		if tenths > last then
			fail(`{tag} rank {rank}: share {answer.pct}% is above the rank before it`)
		end
		last = tenths
		total += tenths
		if rank >= 10 then
			tail += tenths
		end
		local tier = Scoring.tier("Crowd", answer.pct, rank, n)
		local band = BANDS[prompt.boardType][tier.name]
		if not band then
			fail(`{tag} rank {rank}: a {prompt.boardType} board scores {tier.name} here`)
		elseif tenths < band[1] or tenths > band[2] then
			fail(
				`{tag} rank {rank} ({tier.name}): share {answer.pct}% is outside {band[1] / 10}-{band[2] / 10}%`
			)
		end
	end
	if total ~= 1000 then
		fail(`{tag}: shares sum to {total / 10}%, expected exactly 100%`)
	end
	if prompt.boardType == "UniversalConsensus" and (tail < U_TAIL[1] or tail > U_TAIL[2]) then
		fail(`{tag}: ranks 10+ hold {tail / 10}%, expected {U_TAIL[1] / 10}-{U_TAIL[2] / 10}%`)
	end
end

-- (3) Aliases: 8-12 per answer, every form readable, distinct within its answer and owned by exactly one
-- answer on the board. With no shared form the matcher's first exact hit is always the form's own
-- answer, so this proves every text and alias resolves to its own rank; the resolver confirms it on
-- every answer text and one alias per answer.
for _, prompt in all do
	local tag = `#{prompt.id}`
	local owner: { [string]: number } = {}
	for rank, answer in prompt.answers do
		local own = normalize(answer.text)
		if own == "" then
			fail(`{tag}: answer "{answer.text}" reads as nothing`)
		end
		local count = #answer.aliases
		aliasCount += count
		if count < 8 or count > 12 then
			fail(`{tag}: "{answer.text}" has {count} aliases, need 8-12`)
		end
		local forms: { [string]: boolean } = { [own] = true }
		for _, alias in answer.aliases do
			local key = normalize(alias)
			if key == "" then
				fail(`{tag}: alias "{alias}" of "{answer.text}" reads as nothing`)
			elseif forms[key] then
				fail(`{tag}: alias "{alias}" repeats another form of "{answer.text}"`)
			end
			forms[key] = true
		end
		for key in forms do
			local other = owner[key]
			if other and other ~= rank then
				fail(`{tag}: "{key}" is a form of both #{other} and #{rank}`)
			end
			owner[key] = other or rank
		end
	end
	for rank, answer in prompt.answers do
		local alias = answer.aliases[(prompt.id + rank) % #answer.aliases + 1]
		for _, form in { answer.text, alias } do
			local got, _, offBoard = bank.resolve(prompt, form)
			if got ~= rank then
				fail(`{tag}: "{form}" resolves to {got or offBoard or "nothing"}, expected #{rank}`)
			end
		end
	end
end

-- (4) Rules: every ranked answer and listed extra belongs to the prompt's lexicons and starts with its
-- letters; rules only use known clauses and pools.
local poolForms: { [string]: { [string]: boolean } } = {}
for name in Pools :: any do
	local set = {}
	for _, entry in bank.pool(name) do
		set[normalize(entry.text)] = true
		for _, alias in entry.aliases do
			set[normalize(alias)] = true
		end
	end
	poolForms[name] = set
end
local ruleChecked = 0
for _, prompt in all do
	local tag = `#{prompt.id}`
	for clause in prompt.rule:gmatch("%S+") do
		if
			clause ~= "free"
			and not (clause:match("^in:.+") or clause:match("^is:.+") or clause:match("^starts:%a+$"))
		then
			fail(`{tag}: unknown rule clause "{clause}"`)
		end
	end
	local named = Bank.ruleList(prompt.rule, "in")
	for _, name in Bank.ruleList(prompt.rule, "is") do
		table.insert(named, name)
	end
	for _, name in named do
		if not poolForms[name] then
			fail(`{tag}: unknown pool "{name}"`)
		end
	end
	if #named > 0 or prompt.starts then
		ruleChecked += 1
	end
	local function check(kind: string, text: string, aliases: { string })
		if #named > 0 then
			local found = false
			for _, name in named do
				local set = poolForms[name] or {}
				if set[normalize(text)] then
					found = true
				end
				for _, alias in aliases do
					found = found or set[normalize(alias)] == true
				end
			end
			if not found then
				fail(`{tag}: {kind} "{text}" is not in {table.concat(named, "/")}`)
			end
		end
		local first = normalize(text):sub(1, 1)
		if prompt.starts and (first == "" or not prompt.starts:find(first, 1, true)) then
			fail(`{tag}: {kind} "{text}" does not start with {prompt.starts}`)
		end
	end
	for _, answer in prompt.answers do
		check("answer", answer.text, answer.aliases)
	end
	for _, entry in prompt.extras do
		check("extra", entry.text, entry.aliases)
	end
end

-- (5) ToS scan: the builder's lists (whole words, phrases, squashed substrings) plus the retired names,
-- stored reversed so a repo-wide brand scan stays at zero.
local BANNED_WORDS = (
	"damn hell crap shit shitty fuck fucking bitch bastard dick piss pissed cock pussy slut whore ass asshole "
	.. "fag faggot retard retarded tranny nigga nigger chink spic kike sex sexy seggs porn porno nude naked nudes "
	.. "onlyfans horny boobs boob butt gyat gyatt gooning gooner goon edging jelqing jelq thirst kiss kissing "
	.. "boyfriend girlfriend dating hookup beer wine vodka alcohol drunk booze whiskey tequila weed marijuana "
	.. "vape vaping juul zyn cigarette cigarettes smoking stoned cocaine meth molly tweaking lean unalive kys kms "
	.. "suicide suicidal selfharm diddy epstein bbl zesty chud clanker sybau huzz pmo "
	.. "trump biden kamala obama hitler nazi isis terrorist gaza israel palestine ukraine casino gambling "
	.. "playa pimp hoe hoes thot lmao lmfao wtf stfu omfg istg damnit dammit stupid idiot dumb moron"
):split(" ")
local BANNED_PHRASES = {
	"hawk tuah",
	"talk tuah",
	"smash or pass",
	"thirst trap",
	"baby oil",
	"self harm",
	"make out",
	"son of a",
	"oh my god",
	"what the hell",
	"pervert",
	"rizz up your",
}
for _, reversed in { "peed gid", "noillirk", "tcidworc", "lacinor" } do
	table.insert(BANNED_PHRASES, reversed:reverse())
end
local BANNED_SUBSTRINGS = { "fuck", "shit", "bitch", "nigg", "faggot", "porn", "cunt", "whore", "slut" }
local function unsafe(text: string): string?
	local low = text:lower()
	local words = " " .. (low:gsub("[^a-z0-9]+", " ")) .. " "
	for _, word in BANNED_WORDS do
		if word ~= "" and words:find(" " .. word .. " ", 1, true) then
			return word
		end
	end
	for _, phrase in BANNED_PHRASES do
		if words:find(" " .. phrase .. " ", 1, true) then
			return phrase
		end
	end
	local squashed = low:gsub("[^a-z]", "")
	for _, part in BANNED_SUBSTRINGS do
		if squashed:find(part, 1, true) then
			return part
		end
	end
	return nil
end
local scanned = 0
local function scan(where: string, text: string)
	scanned += 1
	local word = unsafe(text)
	if word then
		fail(`{where}: unsafe "{word}" in "{text}"`)
	end
end
for _, prompt in all do
	local tag = `#{prompt.id}`
	scan(tag, prompt.question)
	for _, answer in prompt.answers do
		scan(tag, answer.text)
		for _, alias in answer.aliases do
			scan(tag, alias)
		end
	end
	for _, entry in prompt.extras do
		scan(tag .. " extra", entry.text .. " " .. table.concat(entry.aliases, " "))
	end
end
for name in Pools :: any do
	for _, entry in bank.pool(name) do
		scan(`pool {name}`, entry.text .. " " .. table.concat(entry.aliases, " "))
	end
end

-- (6) No duplicate or near-duplicate titles, no copy-pasted / recycled answer boards, bank-wide.
local TITLE_STOP: { [string]: boolean } = {}
for _, word in
	("name a an the or of in to that something from with you people your what who which is are do does"):split(
		" "
	)
do
	TITLE_STOP[word] = true
end
local titles: { { [string]: boolean } } = {}
local boards: { { set: { [string]: boolean }, size: number } } = {}
for i, prompt in all do
	local title: { [string]: boolean } = {}
	for word in normalize(prompt.question):gmatch("%S+") do
		if not TITLE_STOP[word] then
			title[word] = true
		end
	end
	titles[i] = title
	local set, size = {}, 0
	for _, answer in prompt.answers do
		local key = normalize(answer.text)
		if not set[key] then
			set[key] = true
			size += 1
		end
	end
	boards[i] = { set = set, size = size }
end
local function jaccard(a: { [string]: boolean }, b: { [string]: boolean }): number
	local inter, union = 0, 0
	for key in a do
		union += 1
		if b[key] then
			inter += 1
		end
	end
	for key in b do
		if not a[key] then
			union += 1
		end
	end
	return if union == 0 then 0 else inter / union
end
for i = 1, #all do
	for j = i + 1, #all do
		local p, q = all[i], all[j]
		if normalize(p.question) == normalize(q.question) or jaccard(titles[i], titles[j]) >= 0.75 then
			fail(`near-duplicate titles #{p.id} "{p.question}" / #{q.id} "{q.question}"`)
		end
		local shared = 0
		for key in boards[i].set do
			if boards[j].set[key] then
				shared += 1
			end
		end
		if shared / math.min(boards[i].size, boards[j].size) >= 0.6 then
			fail(`recycled board #{p.id} / #{q.id} ({shared} shared answers)`)
		end
	end
end

-- (7) Off-board answers: every listed extra (and alias) confirms. One that is a board answer under
-- another spelling scores as that answer; the rest confirm off the board (Kite), and an exact extra is
-- never taken by a merely similar board answer. Lexicon entries of in: rules confirm too.
local kite = Scoring.Tiers[3]
if kite.name ~= "Kite" or kite.points ~= 16 then
	fail("off-board answers confirm at Kite (16 pts); Scoring.Tiers[3] changed")
end
local offChecked, inherited = 0, 0
for _, prompt in all do
	local tag = `#{prompt.id}`
	local byKey: { [string]: Bank.Entry } = {}
	for _, entry in bank.offBoardList(prompt) do
		byKey[normalize(entry.text)] = entry
	end
	local function confirm(form: string, entry: Bank.Entry)
		offChecked += 1
		local rank, _, offBoard = bank.resolve(prompt, form)
		if entry.rank then
			if rank ~= entry.rank then
				fail(
					`{tag}: "{form}" resolves to {rank or offBoard or "nothing"}, expected board #{entry.rank}`
				)
			end
		elseif rank or not offBoard then
			fail(`{tag}: off-board "{form}" resolves to {rank and ("#" .. rank) or "nothing"}`)
		end
	end
	for _, extra in prompt.extras do
		local entry = byKey[normalize(extra.text)]
		if not entry then
			fail(`{tag}: extra "{extra.text}" is missing from the off-board list`)
		else
			if entry.rank then
				inherited += 1
			end
			confirm(extra.text, entry)
			for _, alias in extra.aliases do
				confirm(alias, entry)
			end
		end
	end
	if #prompt.pools > 0 then
		for _, entry in bank.offBoardList(prompt) do
			confirm(entry.text, entry)
		end
	end
end

-- (8) Matcher edge cases on real boards: number words, emoji, natural phrasing, typos, extras vs similar
-- board answers, same-answer variants landing on the board, first-letter rules and gibberish.
local function expect(id: number, guess: string, want: string)
	local prompt = bank.get(id)
	if not prompt then
		fail(`#{id} missing`)
		return
	end
	local _, answer, offBoard = bank.resolve(prompt, guess)
	local got = if answer then "board " .. answer.text elseif offBoard then "off " .. offBoard else "bounce"
	if got ~= want then
		fail(`#{id} "{guess}" -> {got}, expected {want}`)
	end
end
for _, guess in { "six seven", "6-7", "67", "6/7" } do
	expect(2001, guess, "board 6 7")
end
expect(1003, "💀", "board Skull")
expect(1003, "😭", "board Loudly crying")
expect(1003, "🥶", "off Cold face")
expect(1003, "skull emoji", "board Skull")
expect(9029, "i would stretch", "board Stretch")
expect(9029, "stretching out", "board Stretch")
expect(9029, "listening to music", "board Listen to music")
expect(9001, "playing football", "board Football")
expect(9030, "i think basketball", "board Basketball")
expect(9035, "hamilton", "board Lewis Hamilton")
expect(9035, "lewis hamiltn", "board Lewis Hamilton")
expect(1001, "youtube", "board YouTube")
expect(8010, "spiderman", "board Spider-Man")
expect(9032, "superbowl", "board Super Bowl")
expect(9029, "foam roller", "off Foam roller")
expect(9035, "Damon Hill", "off Damon Hill")
expect(1001, "Google Maps", "off Google Maps")
expect(1001, "YouTube Kids", "off YouTube Kids")
expect(1001, "Stumble Guys", "off Stumble Guys")
expect(8010, "Spider-Woman", "off Spider-Woman")
expect(9032, "Sugar Bowl", "off Sugar Bowl")
expect(7033, "guinea pig", "off Guinea pig")
expect(7024, "polar bear", "board Bear")
expect(8029, "kung fu panda 2", "board Kung Fu Panda")
expect(8009, "princess moana", "board Moana")
expect(1019, "yessss", "board Yes")
expect(3025, "fly all", "board Fly")
expect(6019, "fettuccini", "board Fettuccine")
expect(9040, "soccer", "board Soccer")
expect(9040, "snorkeling", "off Snorkeling")
expect(9040, "tennis", "bounce")
local bounced = 0
-- Board by board, so each board's forms are normalized once (the matcher's caches hold ~100k forms,
-- fewer than the whole bank).
for _, prompt in all do
	for _, junk in { "", "   ", "?!?!", "asdfgh", "zzzz", "jkjkjk", "xqzvbn" } do
		local rank, _, offBoard = bank.resolve(prompt, junk)
		if rank or offBoard then
			fail(`#{prompt.id}: gibberish "{junk}" confirmed as {rank or offBoard}`)
		end
		bounced += 1
	end
end

-- (9) PromptDeck memory. A seeded roll (pure LCG) keeps the simulations reproducible.
local function seeded(seed: number): () -> number
	local state = seed
	return function()
		state = (1103515245 * state + 12345) % 2147483648
		return state / 2147483648
	end
end
local RUN = 7
local function theme(prompt: any): string
	return (prompt.answers[1].text:lower():gsub("[^%w]", ""))
end
local sameTheme = 0
-- Back-to-back runs for one player (or a lobby of `histories`), recording plays like RoundService.
-- Checks: no repeat inside a run, and a prompt anyone at the table has played is only dealt once the
-- topic (or the whole bank, for All) has nothing unplayed left. Returns the play order.
local function playRuns(topic: string, runs: number, seed: number, histories: { { number } }): { number }
	local pool: { Prompt } = if topic == "All" then all else bank.ByCategory[topic]
	local order = {}
	for run = 1, runs do
		local deck = PromptDeck.new(bank :: any, seeded(seed * 1000 + run), function()
			return PromptDeck.ages(histories)
		end)
		local inRun: { [number]: boolean } = {}
		local lastTheme: string? = nil
		for _ = 1, RUN do
			local played: { [number]: boolean } = {}
			for _, history in histories do
				for _, id in history do
					played[id] = true
				end
			end
			local freshLeft = false
			for _, prompt in pool do
				if not played[prompt.id] then
					freshLeft = true
					break
				end
			end
			local prompt = deck:draw(topic)
			if inRun[prompt.id] then
				fail(`{topic} seed {seed} run {run}: #{prompt.id} repeated inside a run`)
			end
			if freshLeft and played[prompt.id] then
				fail(`{topic} seed {seed} run {run}: replayed #{prompt.id} while unplayed prompts remained`)
			end
			if theme(prompt) == lastTheme then
				sameTheme += 1
			end
			lastTheme = theme(prompt)
			inRun[prompt.id] = true
			for _, history in histories do
				PromptDeck.record(history, prompt.id)
			end
			table.insert(order, prompt.id)
		end
	end
	return order
end
local function distinct(list: { number }, from: number, to: number): number
	local seen, n = {}, 0
	for i = from, math.min(to, #list) do
		if not seen[list[i]] then
			seen[list[i]] = true
			n += 1
		end
	end
	return n
end
if PromptDeck.HISTORY < #all then
	fail(`PromptDeck.HISTORY {PromptDeck.HISTORY} cannot remember the whole bank ({#all})`)
end
local freshRuns = math.floor(PER_TOPIC / RUN)
for seed = 1, 3 do
	for _, topic in Topics.Categories do
		-- Six runs: the first 40 prompts are all different, then replays come from the oldest plays.
		local order = playRuns(topic, freshRuns + 1, seed, { {} })
		if distinct(order, 1, PER_TOPIC) ~= PER_TOPIC then
			fail(`{topic} seed {seed}: the first {PER_TOPIC} plays are not all different`)
		end
		local firstPlay: { [number]: number } = {}
		for index, id in order do
			if firstPlay[id] then
				if firstPlay[id] > 2 * RUN then
					fail(
						`{topic} seed {seed}: replayed #{id} from play {firstPlay[id]}, not the oldest quarter`
					)
				end
			else
				firstPlay[id] = index
			end
		end
	end
	-- All Topics: 51 full runs without a single repeat.
	local runs = math.floor(#all / RUN)
	local order = playRuns("All", runs, seed, { {} })
	if distinct(order, 1, #order) ~= runs * RUN then
		fail(`All Topics seed {seed}: {runs} runs repeat a prompt`)
	end
	-- A lobby: A has played 35 Sports prompts, B none. The table gets the 5 A has not seen first.
	local a, b = {}, {}
	playRuns("Sports", freshRuns, seed, { a })
	local seenByA: { [number]: boolean } = {}
	for _, id in a do
		seenByA[id] = true
	end
	local lobby = playRuns("Sports", 1, seed + 7, { a, b })
	for i = 1, PER_TOPIC - freshRuns * RUN do
		if seenByA[lobby[i]] then
			fail(
				`lobby seed {seed}: dealt #{lobby[i]} that player A already played while new prompts remained`
			)
		end
	end
end
if sameTheme > 0 then
	fail(`{sameTheme} back-to-back prompts shared the same #1 answer inside a run`)
end
-- Without any saved history a deck still never repeats before the topic is used up.
local solo = PromptDeck.new(bank :: any, seeded(99))
local cycle: { number } = {}
for _ = 1, PER_TOPIC do
	table.insert(cycle, solo:draw("TikTokGenZ").id)
end
if distinct(cycle, 1, PER_TOPIC) ~= PER_TOPIC then
	fail("a fresh deck repeated a TikTok / Gen Z prompt before using all 40")
end

-- (10) Daily: seven different prompts from the bank for a day.
local daily = Daily.pick(all, Daily.today(1796947200))
local dailyIds: { number } = {}
for _, prompt in daily do
	table.insert(dailyIds, prompt.id)
end
if #daily ~= Daily.Count or distinct(dailyIds, 1, #dailyIds) ~= Daily.Count then
	fail("Daily did not pick seven different prompts")
end

print(
	string.format(
		"%d prompts | %d answers | %d aliases | %d rule-checked | %d texts scanned | %d off-board forms (%d board spellings) | %d gibberish bounces | %.1fs",
		#all,
		answerCount,
		aliasCount,
		ruleChecked,
		scanned,
		offChecked,
		inherited,
		bounced,
		os.clock() - started
	)
)
if bad > 0 then
	error(`{bad} problem(s)`)
end
print(
	"Survey bank OK: shapes, aliases, rules, ToS scan, no near-duplicates or recycled boards, resolver, deck memory"
)
