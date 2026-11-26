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

-- Returns the 1-based rank of the best matching answer and the answer, or nil when nothing matches.
function FuzzyMatcher.match(input: string, answers: { Answer }): (number?, Answer?)
	local guess = FuzzyMatcher.normalize(input)
	if guess == "" then
		return nil, nil
	end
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
