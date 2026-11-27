--!strict
-- Noillirk answer matcher: forgives typos, plurals, articles and missing extra words.
-- Pure Luau (no Roblox APIs) so it runs under Lune for tests.

export type Answer = { text: string, share: number, aliases: { string }? }

local FuzzyMatcher = {}

local ACCENTS: { [string]: string } = {
	["á"] = "a",
	["Á"] = "a",
	["à"] = "a",
	["À"] = "a",
	["â"] = "a",
	["Â"] = "a",
	["ä"] = "a",
	["Ä"] = "a",
	["ã"] = "a",
	["Ã"] = "a",
	["å"] = "a",
	["Å"] = "a",
	["ā"] = "a",
	["Ā"] = "a",
	["ă"] = "a",
	["Ă"] = "a",
	["ą"] = "a",
	["Ą"] = "a",
	["ç"] = "c",
	["Ç"] = "c",
	["ć"] = "c",
	["Ć"] = "c",
	["č"] = "c",
	["Č"] = "c",
	["é"] = "e",
	["É"] = "e",
	["è"] = "e",
	["È"] = "e",
	["ê"] = "e",
	["Ê"] = "e",
	["ë"] = "e",
	["Ë"] = "e",
	["ē"] = "e",
	["Ē"] = "e",
	["ė"] = "e",
	["Ė"] = "e",
	["ę"] = "e",
	["Ę"] = "e",
	["ě"] = "e",
	["Ě"] = "e",
	["ğ"] = "g",
	["Ğ"] = "g",
	["í"] = "i",
	["Í"] = "i",
	["ì"] = "i",
	["Ì"] = "i",
	["î"] = "i",
	["Î"] = "i",
	["ï"] = "i",
	["Ï"] = "i",
	["ī"] = "i",
	["Ī"] = "i",
	["ı"] = "i",
	["I"] = "i",
	["ł"] = "l",
	["Ł"] = "l",
	["ñ"] = "n",
	["Ñ"] = "n",
	["ń"] = "n",
	["Ń"] = "n",
	["ň"] = "n",
	["Ň"] = "n",
	["ó"] = "o",
	["Ó"] = "o",
	["ò"] = "o",
	["Ò"] = "o",
	["ô"] = "o",
	["Ô"] = "o",
	["ö"] = "o",
	["Ö"] = "o",
	["õ"] = "o",
	["Õ"] = "o",
	["ø"] = "o",
	["Ø"] = "o",
	["ō"] = "o",
	["Ō"] = "o",
	["ř"] = "r",
	["Ř"] = "r",
	["ś"] = "s",
	["Ś"] = "s",
	["š"] = "s",
	["Š"] = "s",
	["ş"] = "s",
	["Ş"] = "s",
	["ú"] = "u",
	["Ú"] = "u",
	["ù"] = "u",
	["Ù"] = "u",
	["û"] = "u",
	["Û"] = "u",
	["ü"] = "u",
	["Ü"] = "u",
	["ů"] = "u",
	["Ů"] = "u",
	["ū"] = "u",
	["Ū"] = "u",
	["ý"] = "y",
	["Ý"] = "y",
	["ÿ"] = "y",
	["Ÿ"] = "y",
	["ź"] = "z",
	["Ź"] = "z",
	["ż"] = "z",
	["Ż"] = "z",
	["ž"] = "z",
	["Ž"] = "z",
	["İ"] = "i",
}

local function singular(word: string): string
	if #word > 4 and word:sub(-3) == "ies" then
		return word:sub(1, -4) .. "y"
	elseif #word > 4 and (word:sub(-4) == "ches" or word:sub(-4) == "shes" or word:sub(-3) == "xes") then
		return word:sub(1, -3)
	elseif #word > 3 and word:sub(-1) == "s" and word:sub(-2) ~= "ss" then
		return word:sub(1, -2)
	end
	return word
end

function FuzzyMatcher.normalize(input: string): string
	local s = input:lower():gsub(utf8.charpattern, function(character)
		return ACCENTS[character] or character
	end)
	s = s:gsub("&", " and "):gsub("[^%w%s]", ""):gsub("%s+", " ")
	s = s:match("^%s*(.-)%s*$") or ""
	s = s:gsub("^the ", ""):gsub("^an ", ""):gsub("^a ", "")
	local words = {}
	for w in s:gmatch("%S+") do
		table.insert(words, singular(w))
	end
	return table.concat(words, " ")
end

-- Optimal-string-alignment Damerau-Levenshtein distance.
function FuzzyMatcher.distance(a: string, b: string): number
	local la, lb = #a, #b
	if la == 0 then
		return lb
	elseif lb == 0 then
		return la
	end
	local d: { { number } } = {}
	for i = 0, la do
		d[i] = { [0] = i }
	end
	for j = 0, lb do
		d[0][j] = j
	end
	for i = 1, la do
		for j = 1, lb do
			local cost = if a:byte(i) == b:byte(j) then 0 else 1
			local v = math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost)
			if i > 1 and j > 1 and a:byte(i) == b:byte(j - 1) and a:byte(i - 1) == b:byte(j) then
				v = math.min(v, d[i - 2][j - 2] + 1)
			end
			d[i][j] = v
		end
	end
	return d[la][lb]
end

local function allowed(len: number): number
	if len <= 4 then
		return 0
	elseif len <= 7 then
		return 1
	end
	return 2
end

local function tokens(s: string): { [string]: boolean }
	local t = {}
	for w in s:gmatch("%S+") do
		t[w] = true
	end
	return t
end

-- Every word of the guess appears in the candidate and covers more than half of it
-- ("golden gate" ~ "golden gate bridge", but "gate" alone is not "golden gate").
local function subset(guess: string, candidate: string): boolean
	local cand = tokens(candidate)
	local n, total = 0, 0
	for w in guess:gmatch("%S+") do
		if not cand[w] then
			return false
		end
		n += 1
	end
	for _ in cand do
		total += 1
	end
	return n * 2 > total and #guess >= 4
end

-- Natural-phrase layer: shorthands, negation concept, filler words and light stemming, so
-- "because he didn't charge it" and "forgot his charger" both reduce to { neg, charg }.
local SHORTHAND: { [string]: string } = {
	ps = "playstation",
	ps2 = "playstation",
	ps3 = "playstation",
	ps4 = "playstation",
	ps5 = "playstation",
	pc = "computer",
	mc = "minecraft",
	gta = "grand theft auto",
	yt = "youtube",
	tt = "tiktok",
	cr7 = "cristiano ronaldo",
	mcd = "mcdonalds",
	mcds = "mcdonalds",
	maccas = "mcdonalds",
	mcdonald = "mcdonalds",
	kfc = "kentucky fried chicken",
	bball = "basketball",
	phone = "smartphone",
	cell = "smartphone",
	cellphone = "smartphone",
	mobile = "smartphone",
	tv = "television",
	telly = "television",
	fn = "fortnite",
	ig = "instagram",
	insta = "instagram",
	vid = "video",
	vids = "video",
	pizzas = "pizza",
}

local NEGATION: { [string]: boolean } = {
	no = true,
	["not"] = true,
	never = true,
	forgot = true,
	forget = true,
	forgets = true,
	forgetting = true,
	forgotten = true,
	without = true,
	didnt = true,
	dont = true,
	doesnt = true,
	cant = true,
	cannot = true,
	wont = true,
	isnt = true,
	wasnt = true,
	arent = true,
	werent = true,
	couldnt = true,
	wouldnt = true,
	shouldnt = true,
	havent = true,
	hasnt = true,
	hadnt = true,
}

local STOP: { [string]: boolean } = {}
for _, word in
	string.split(
		"because cause cuz coz he she they them it its was is are were be been being the a an to my his her their "
			.. "theirs that this these those you your youre when i im ive me we us our in on at of for with and or "
			.. "did do does doing done have has had having got get gets just like um uh so really probably maybe "
			.. "think guess very too then there some someone somebody person people thing stuff would could should "
			.. "will can hes shes theyre oh yeah yes ok okay also still all up",
		" "
	)
do
	STOP[word] = true
end

local function stem(word: string): string
	local n = #word
	if n <= 3 or word == "neg" then
		return word
	end
	local stripped = false
	if n >= 6 and word:sub(-3) == "ing" then
		word, stripped = word:sub(1, -4), true
	elseif (n >= 5 and word:sub(-2) == "ed") or (n >= 6 and word:sub(-2) == "er") then
		word, stripped = word:sub(1, -3), true
	elseif n >= 5 and word:sub(-3) == "ies" then
		word = word:sub(1, -4) .. "i"
	elseif n >= 5 and word:sub(-2) == "es" and word:sub(-3) ~= "ses" then
		word = word:sub(1, -3)
	elseif n >= 4 and word:sub(-1) == "s" and word:sub(-2) ~= "ss" and word:sub(-2) ~= "us" then
		word = word:sub(1, -2)
	end
	local last = word:sub(-1)
	if stripped and #word >= 4 and last == word:sub(-2, -2) and not last:match("[aeiousl]") then
		word = word:sub(1, -2) -- "running" -> "run", "swimming" -> "swim"
	end
	if #word >= 4 and (last == "e" or last == "y") then
		word = word:sub(1, -2) .. (if last == "y" then "i" else "")
	end
	return word
end

local canonicalCache: { [string]: { string } } = {}

-- Ordered canonical tokens. Forms whose every word is a filler word keep their words
-- so a board answer like "The Who" still exists; player input never does.
function FuzzyMatcher.canonical(input: string, keepFiller: boolean?): { string }
	local key = (if keepFiller then "1" else "0") .. input
	local cached = canonicalCache[key]
	if cached then
		return cached
	end
	local s = input:lower():gsub(utf8.charpattern, function(character)
		return ACCENTS[character] or character
	end)
	s = s:gsub("['’`]", ""):gsub("&", " and "):gsub("[^%w%s]", " ")
	s = s:gsub("mc%s+donald", "mcdonald"):gsub("xbox%s+one", "xbox"):gsub("xbox%s+series%s*[xs]?", "xbox")
	local raw: { string } = {}
	for word in s:gmatch("%S+") do
		local expanded = SHORTHAND[word] or word
		for part in expanded:gmatch("%S+") do
			table.insert(raw, part)
		end
	end
	local out: { string } = {}
	for _, word in raw do
		if NEGATION[word] then
			if out[#out] ~= "neg" then
				table.insert(out, "neg")
			end
		elseif not STOP[word] then
			table.insert(out, stem(word))
		end
	end
	if #out == 0 and keepFiller then
		for _, word in raw do
			table.insert(out, stem(word))
		end
	end
	canonicalCache[key] = out
	return out
end

local function tokenMatches(a: string, b: string): boolean
	if a == b then
		return true
	end
	local limit = allowed(math.min(#a, #b))
	return limit > 0 and math.abs(#a - #b) <= limit and FuzzyMatcher.distance(a, b) <= limit
end

-- How many of `need` are found somewhere in `have`.
local function covered(need: { string }, have: { string }): number
	local n = 0
	for _, word in need do
		for _, other in have do
			if tokenMatches(word, other) then
				n += 1
				break
			end
		end
	end
	return n
end

-- Lower is better; math.huge means no match.
local function phraseScore(guess: { string }, form: { string }): number
	if #guess == 0 or #form == 0 then
		return math.huge
	end
	local formHit = covered(form, guess)
	if formHit == #form then
		-- The whole answer appears in the guess, e.g. "playing soccer" ~ "Soccer".
		local extra = #guess - covered(guess, form)
		return if extra == 0 then 0.2 else 1 + extra * 0.05
	end
	local guessHit = covered(guess, form)
	if guessHit == #guess and guessHit * 2 > #form then
		return 0.6 -- most of a longer answer, e.g. "dead phone" ~ "Dead phone battery"
	end
	return math.huge
end

-- Returns the 1-based rank of the best matching answer and the answer, or nil when nothing matches.
function FuzzyMatcher.match(input: string, answers: { Answer }): (number?, Answer?)
	local guess = FuzzyMatcher.normalize(input)
	if guess == "" then
		return nil, nil
	end
	local phrase = FuzzyMatcher.canonical(input)
	local bestRank, bestScore = nil, math.huge
	for rank, answer in answers do
		local forms = { answer.text }
		if answer.aliases then
			for _, alias in answer.aliases do
				table.insert(forms, alias)
			end
		end
		for _, form in forms do
			local norm = FuzzyMatcher.normalize(form)
			local score: number
			if norm == guess then
				score = 0
			elseif subset(guess, norm) then
				score = 0.5
			else
				local dist = FuzzyMatcher.distance(guess, norm)
				score = if dist <= allowed(math.min(#guess, #norm)) then dist else math.huge
			end
			if score > 0 then
				score = math.min(score, phraseScore(phrase, FuzzyMatcher.canonical(form, true)))
			end
			if score < bestScore then
				bestRank, bestScore = rank, score
			end
		end
	end
	if bestRank then
		return bestRank, answers[bestRank]
	end
	return nil, nil
end

-- "Answer/alias:share|Answer:share" -> ranked answer list.
function FuzzyMatcher.parseBoard(board: string): { Answer }
	local answers = {}
	for entry in board:gmatch("[^|]+") do
		local names, share = entry:match("^%s*(.-)%s*:%s*(%d+)%s*$")
		assert(names and share, "bad board entry: " .. entry)
		local parts = string.split(names, "/")
		local text = table.remove(parts, 1) :: string
		table.insert(answers, { text = text, share = tonumber(share) :: number, aliases = parts })
	end
	return answers
end

return FuzzyMatcher
