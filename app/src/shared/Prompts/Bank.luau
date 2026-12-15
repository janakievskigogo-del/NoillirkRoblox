--!strict
-- Noillirk survey bank core. Pure Luau (no Roblox APIs), so the Lune specs run the exact server logic.
-- Packs store compact rows; Bank.new expands them into prompt records, indexes them by id, topic and
-- board type, and resolves a guess: a ranked board answer first, then a valid off-board answer (the
-- prompt's own extras plus its rule's lexicon pools), which confirms at Kite. Anything else bounces.
--
-- Pack row: { id, question, "U" | "C", answers, extras, rule }
--   answers: { { text, pct, "alias, alias, ..." }, ... } in rank order; pcts sum to exactly 100.0
--   extras:  "entry/alias/alias|entry|..." valid answers that did not make the ranked board
--   rule:    "free", or space-separated clauses the specs verify on every answer and extra:
--              in:<pool>[,<pool>]  each answer belongs to these lexicons, and any lexicon entry is a
--                                  valid off-board answer
--              is:<pool>[,<pool>]  each answer belongs to these lexicons; only extras confirm
--                                  off-board (the prompt is narrower than the lexicon)
--              starts:<letters>    each answer starts with one of these letters; lexicon entries
--                                  confirm off-board only if they do too

export type BoardType = "UniversalConsensus" | "CompetitiveSpread"
export type Entry = { text: string, share: number, aliases: { string }, rank: number? }
export type Answer = { text: string, share: number, pct: number, rank: number, aliases: { string } }
export type Prompt = {
	id: number,
	question: string,
	text: string, -- same as question; kept for the round/reveal code that reads `text`
	category: string, -- topic label, e.g. "TikTok / Gen Z"
	topic: string, -- Topics key used by settings, decks and labels
	boardType: BoardType,
	answers: { Answer },
	rule: string,
	pools: { string }, -- lexicons that confirm off-board answers
	starts: string?, -- first letters every answer (and every off-board lexicon entry) must start with
	extras: { Entry }, -- valid answers that are not on the ranked board
}
export type Matcher = {
	normalize: (string) -> string,
	match: (string, { any }) -> (number?, any, number?), -- rank, entry, score (lower is better)
}
export type TopicInfo = {
	Categories: { string },
	Labels: { [string]: string },
	Weights: { [string]: number }?,
}
export type Bank = {
	Categories: { string },
	Labels: { [string]: string },
	Weights: { [string]: number }?,
	ByCategory: { [string]: { Prompt } },
	ById: { [number]: Prompt },
	ByBoardType: { [BoardType]: { Prompt } },
	Pools: { [string]: string },
	get: (id: number) -> Prompt?,
	pool: (name: string) -> { Entry },
	offBoardList: (prompt: Prompt) -> { Entry },
	resolve: (prompt: Prompt, guess: string) -> (number?, Answer?, string?),
}

local Bank = {}

local function trim(s: string): string
	return s:match("^%s*(.-)%s*$") or ""
end

-- "alias, alias, ..." -> { "alias", "alias" }
function Bank.splitAliases(list: string?): { string }
	local aliases = {}
	if list then
		for alias in (list .. ","):gmatch("%s*(.-)%s*,") do
			if alias ~= "" then
				table.insert(aliases, alias)
			end
		end
	end
	return aliases
end

-- "entry/alias/alias|entry|..." -> entries (lexicon pools and per-prompt extras).
function Bank.parseEntries(list: string?): { Entry }
	local entries: { Entry } = {}
	if list then
		for item in list:gmatch("[^|]+") do
			local parts = string.split(item, "/")
			local text = trim(parts[1])
			if text ~= "" then
				local aliases = {}
				for i = 2, #parts do
					local alias = trim(parts[i])
					if alias ~= "" then
						table.insert(aliases, alias)
					end
				end
				table.insert(entries, { text = text, share = 0, aliases = aliases })
			end
		end
	end
	return entries
end

-- Names listed by one clause kind: ("in:animals,birds is:foods", "in") -> { "animals", "birds" }.
function Bank.ruleList(rule: string, kind: string): { string }
	local names = {}
	for clause in rule:gmatch("%S+") do
		local list = clause:match("^" .. kind .. ":(.+)$")
		if list then
			for name in list:gmatch("[^,]+") do
				table.insert(names, name)
			end
		end
	end
	return names
end

-- Lexicons whose entries confirm off-board answers: the rule's in: clauses. "free" -> {}.
function Bank.rulePools(rule: string): { string }
	return Bank.ruleList(rule, "in")
end

-- First letters from a starts: clause ("starts:bp" -> "bp"), or nil.
function Bank.ruleStarts(rule: string): string?
	local letters = Bank.ruleList(rule, "starts")[1]
	return if letters then letters:lower() else nil
end

function Bank.new(
	matcher: Matcher,
	topics: TopicInfo,
	packs: { [string]: { { any } } },
	pools: { [string]: string }
): Bank
	local byCategory: { [string]: { Prompt } } = {}
	local byId: { [number]: Prompt } = {}
	local byBoardType: { [BoardType]: { Prompt } } = { UniversalConsensus = {}, CompetitiveSpread = {} }
	local poolCache: { [string]: { Entry } } = {}
	local offCache: { [number]: { Entry } } = {}

	for _, topic in topics.Categories do
		local list: { Prompt } = {}
		for _, row in packs[topic] or {} do
			local answers: { Answer } = {}
			for rank, entry in row[4] do
				answers[rank] = {
					rank = rank,
					text = entry[1],
					pct = entry[2],
					share = entry[2],
					aliases = Bank.splitAliases(entry[3]),
				}
			end
			local rule = if type(row[6]) == "string" then row[6] else "free"
			local prompt: Prompt = {
				id = row[1],
				question = row[2],
				text = row[2],
				category = topics.Labels[topic],
				topic = topic,
				boardType = if row[3] == "U" then "UniversalConsensus" else "CompetitiveSpread",
				answers = answers,
				rule = rule,
				pools = Bank.rulePools(rule),
				starts = Bank.ruleStarts(rule),
				extras = Bank.parseEntries(row[5]),
			}
			assert(not byId[prompt.id], `duplicate prompt id {prompt.id}`)
			byId[prompt.id] = prompt
			table.insert(list, prompt)
			table.insert(byBoardType[prompt.boardType], prompt)
		end
		byCategory[topic] = list
	end

	local function pool(name: string): { Entry }
		local cached = poolCache[name]
		if not cached then
			cached = Bank.parseEntries(pools[name])
			poolCache[name] = cached
		end
		return cached
	end

	-- Off-board candidates: the prompt's extras, then its pools' entries. An entry that is a board
	-- answer under another spelling keeps that answer's rank, so it scores as the board answer.
	local function offBoardList(prompt: Prompt): { Entry }
		local cached = offCache[prompt.id]
		if cached then
			return cached
		end
		local boardIndex: { [string]: number } = {}
		for rank, answer in prompt.answers do
			local key = matcher.normalize(answer.text)
			boardIndex[key] = boardIndex[key] or rank
			for _, alias in answer.aliases do
				key = matcher.normalize(alias)
				boardIndex[key] = boardIndex[key] or rank
			end
		end
		local list: { Entry } = {}
		local seen: { [string]: boolean } = {}
		local function add(entry: Entry)
			local key = matcher.normalize(entry.text)
			if key == "" or seen[key] then
				return
			end
			seen[key] = true
			local rank = boardIndex[key]
			if not rank then
				for _, alias in entry.aliases do
					rank = boardIndex[matcher.normalize(alias)]
					if rank then
						break
					end
				end
			end
			table.insert(list, { text = entry.text, share = 0, aliases = entry.aliases, rank = rank })
		end
		for _, entry in prompt.extras do
			add(entry)
		end
		local starts = prompt.starts
		for _, name in prompt.pools do
			for _, entry in pool(name) do
				local first = matcher.normalize(entry.text):sub(1, 1)
				if not starts or (first ~= "" and starts:find(first, 1, true)) then
					add(entry)
				end
			end
		end
		offCache[prompt.id] = list
		return list
	end

	-- (rank, answer) for a board answer, (nil, nil, text) for a valid off-board answer, or nothing.
	-- The best-scoring candidate wins across the board and the off-board list, ties going to the
	-- board, so an exact off-board "Spider-Woman" is not taken by a two-edit board "Spider-Man".
	local function resolve(prompt: Prompt, guess: string): (number?, Answer?, string?)
		local rank, answer, score = matcher.match(guess, prompt.answers)
		local boardScore = if rank and answer then score or 0 else math.huge
		if boardScore <= 0 then
			return rank, answer, nil
		end
		local list = offBoardList(prompt)
		if #list > 0 then
			local _, found, offScore = matcher.match(guess, list)
			if found and (offScore or math.huge) < boardScore then
				local entry = found :: Entry
				if entry.rank then
					return entry.rank, prompt.answers[entry.rank], nil
				end
				return nil, nil, entry.text
			end
		end
		if rank and answer then
			return rank, answer, nil
		end
		return nil, nil, nil
	end

	return {
		Categories = topics.Categories,
		Labels = topics.Labels,
		Weights = topics.Weights,
		ByCategory = byCategory,
		ById = byId,
		ByBoardType = byBoardType,
		Pools = pools,
		get = function(id: number): Prompt?
			return byId[id]
		end,
		pool = pool,
		offBoardList = offBoardList,
		resolve = resolve,
	}
end

return Bank
