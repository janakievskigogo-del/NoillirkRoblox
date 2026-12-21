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

-- Emoji kids type on phones read as their names, so "💀" matches a "Skull" answer and "🐐" matches "GOAT".
-- (tools/prompt_bank/build.js keeps an identical copy for its collision checks.)
local EMOJI: { [string]: string } = {}
for _, pair in
	string.split(
		"💀 skull|☠ skull|😭 crying|😂 laughing|🤣 rofl|❤ heart|🧡 heart|💛 heart|💚 heart|💙 heart|💜 heart|"
			.. "🖤 heart|🤍 heart|🩷 heart|🔥 fire|🙏 pray|🥺 pleading|😍 heart eyes|🥰 hearts face|👍 thumbs up|"
			.. "👎 thumbs down|✨ sparkles|💯 100|😊 smile|🙂 smile|😁 grin|😆 laughing|😅 sweat smile|"
			.. "😎 sunglasses|🤡 clown|🗿 moai|👀 eyes|🫡 salute|🤔 thinking|💅 nails|😩 weary|🥹 happy tears|"
			.. "🫶 heart hands|😤 huff|🙄 eye roll|😳 flushed|🤯 mind blown|🥶 cold face|🤑 money face|"
			.. "🫠 melting|🧢 cap|🐐 goat|👑 crown|✌ peace|🤞 fingers crossed|💔 broken heart|😏 smirk|"
			.. "😡 angry|😠 angry|😢 sad|😴 sleeping|🤓 nerd|🤪 goofy|🥳 party face|😇 angel|🤗 hug|"
			.. "🤫 shush|😬 grimace|🤷 shrug|🤦 facepalm|👏 clap|🙌 raised hands|💪 flex|👻 ghost|"
			.. "💩 poop|🍿 popcorn|🫵 pointing|👋 wave|🎉 party popper|🥲 smile tear|😱 scream|🫣 peeking|"
			.. "🤠 cowboy|👽 alien|🤖 robot|💸 money|🚀 rocket|⭐ star|🌟 star|🌈 rainbow|🐱 cat|🐶 dog|"
			.. "🙃 upside down|🤨 raised eyebrow|😿 crying cat|😹 joy cat|⚰ coffin|🪦 headstone|🤭 hand over mouth|"
			.. "😵 dizzy face|🙈 see no evil|🫢 gasp|🧍 standing person|🫥 dotted face|😉 wink|😛 tongue out|"
			.. "😜 winking tongue|🤘 rock on|🤙 shaka|✋ raised hand|👌 ok hand|🤝 handshake|🫰 finger heart|"
			.. "🍕 pizza|🍔 burger|🍟 fries|🌮 taco|🍩 donut|🍪 cookie|🍦 ice cream|🍫 chocolate|⚽ soccer|"
			.. "🏀 basketball|🏈 football|⚾ baseball|🎮 gaming|📱 phone|🎧 headphones|🦈 shark|🐊 crocodile|"
			.. "🦁 lion|🐒 monkey|🐵 monkey|🦍 gorilla|🐸 frog|🦆 duck|🐧 penguin|🦖 dinosaur|🦄 unicorn",
		"|"
	)
do
	local emoji, word = pair:match("^(%S+) (.+)$")
	EMOJI[emoji :: string] = " " .. (word :: string) .. " "
end

-- Lowercase, with accented letters and known emoji spelled out. Every accent and emoji key is
-- multi-byte, so plain ASCII text (nearly every board form) skips the per-character pass.
local function fold(input: string): string
	local low = input:lower()
	if not low:find("[\128-\255]") then
		return low
	end
	return (
		low:gsub(utf8.charpattern, function(character)
			return ACCENTS[character] or EMOJI[character] or character
		end)
	)
end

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

-- Bounded memo tables: board forms repeat on every guess, player guesses never stop arriving.
local CACHE_LIMIT = 100000
local normalizeCache: { [string]: string } = {}
local normalizeCount = 0

function FuzzyMatcher.normalize(input: string): string
	local cached = normalizeCache[input]
	if cached then
		return cached
	end
	local s = fold(input)
	s = s:gsub("&", " and "):gsub("[^%w%s]", ""):gsub("%s+", " ")
	s = s:match("^%s*(.-)%s*$") or ""
	s = s:gsub("^the ", ""):gsub("^an ", ""):gsub("^a ", "")
	local words = {}
	for w in s:gmatch("%S+") do
		table.insert(words, singular(w))
	end
	local result = table.concat(words, " ")
	if normalizeCount >= CACHE_LIMIT then
		table.clear(normalizeCache)
		normalizeCount = 0
	end
	normalizeCache[input] = result
	normalizeCount += 1
	return result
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

-- Row buffers for `within`, reused across calls (it never yields, so calls cannot interleave).
local rowA: { number }, rowB: { number }, rowC: { number } = {}, {}, {}

-- math.min(distance(a, b), limit + 1), computed only near the diagonal: a path costing at most `limit`
-- never strays more than `limit` cells from it, and every cell outside holds at least limit + 1. It
-- builds no tables and stops as soon as a whole row is over the limit, which keeps a wrong guess
-- cheap against a full board (the matcher only ever needs to know "within 1 or 2 edits?").
function FuzzyMatcher.within(a: string, b: string, limit: number): number
	local la, lb = #a, #b
	local over = limit + 1
	if math.abs(la - lb) > limit then
		return over
	elseif la == 0 or lb == 0 then
		return math.max(la, lb)
	end
	local twoUp, up, row = rowA, rowB, rowC
	for j = 0, math.min(lb, limit) do
		up[j] = j
	end
	if over <= lb then
		up[over] = over
	end
	for i = 1, la do
		local lo, hi = math.max(1, i - limit), math.min(lb, i + limit)
		row[0] = math.min(i, over)
		if lo > 1 then
			row[lo - 1] = over
		end
		local rowMin = if lo == 1 then row[0] else over
		local ai = string.byte(a, i)
		local aPrev = if i > 1 then string.byte(a, i - 1) else 0
		for j = lo, hi do
			local bj = string.byte(b, j)
			local v = up[j] + 1
			local left = row[j - 1] + 1
			if left < v then
				v = left
			end
			local diag = up[j - 1] + (if ai == bj then 0 else 1)
			if diag < v then
				v = diag
			end
			if i > 1 and j > 1 and ai == string.byte(b, j - 1) and aPrev == bj then
				local swap = twoUp[j - 2] + 1
				if swap < v then
					v = swap
				end
			end
			if v > over then
				v = over
			end
			row[j] = v
			if v < rowMin then
				rowMin = v
			end
		end
		if hi < lb then
			row[hi + 1] = over
		end
		if rowMin > limit then
			return over
		end
		twoUp, up, row = up, row, twoUp
	end
	return math.min(up[lb], over)
end

local function allowed(len: number): number
	if len <= 4 then
		return 0
	elseif len <= 7 then
		return 1
	end
	return 2
end

-- Word set and distinct-word count of a normalized form (memoized: board forms repeat every guess).
local tokenCache: { [string]: { set: { [string]: boolean }, size: number } } = {}
local tokenCount = 0
local function tokens(s: string): { set: { [string]: boolean }, size: number }
	local cached = tokenCache[s]
	if cached then
		return cached
	end
	local set, size = {}, 0
	for w in s:gmatch("%S+") do
		if not set[w] then
			set[w] = true
			size += 1
		end
	end
	if tokenCount >= CACHE_LIMIT then
		table.clear(tokenCache)
		tokenCount = 0
	end
	cached = { set = set, size = size }
	tokenCache[s] = cached
	tokenCount += 1
	return cached
end

-- Every word of the guess appears in the candidate and covers more than half of it
-- ("golden gate" ~ "golden gate bridge", but "gate" alone is not "golden gate").
local function subset(guess: string, candidate: string): boolean
	if #guess < 4 then
		return false
	end
	local cand = tokens(candidate)
	local n = 0
	for w in guess:gmatch("%S+") do
		if not cand.set[w] then
			return false
		end
		n += 1
	end
	return n * 2 > cand.size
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
	switch = "nintendo switch",
}

-- Number words -> values: units/teens 0-19, tens 20-90 and ordinals; "forty one" sums to 41.
local NUMBER_WORDS: { [string]: number } = {}
for i, word in
	string.split(
		"zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen "
			.. "sixteen seventeen eighteen nineteen",
		" "
	)
do
	NUMBER_WORDS[word] = i - 1
end
for i, word in string.split("twenty thirty forty fifty sixty seventy eighty ninety", " ") do
	NUMBER_WORDS[word] = (i + 1) * 10
end
for i, word in
	string.split("first second third fourth fifth sixth seventh eighth ninth tenth eleventh twelfth", " ")
do
	NUMBER_WORDS[word] = i
end
NUMBER_WORDS.twentieth = 20

-- Rewrites spelled-out numbers as digits: "forty one" -> "41", "one hundred" -> "100", "3rd" -> "3",
-- "three am" -> "3am", "ten out of ten" -> "10 10" (digit groups join later, so it equals "10/10").
local function numberize(s: string): string
	local out: { string } = {}
	local value: number? = nil -- value of the number just read
	local canAdd = false -- that number was a round tens/hundreds, so a smaller word adds on
	for word in s:gmatch("%S+") do
		local n = NUMBER_WORDS[word]
		local digits = word:match("^(%d+)[snrt][tdh]$")
		if digits then
			word, n = digits, nil
		end
		if word == "hundred" or word == "thousand" then
			local scale = if word == "hundred" then 100 else 1000
			if value and value > 0 and value < scale then
				value *= scale
				out[#out] = tostring(value)
			else
				value = scale
				table.insert(out, tostring(scale))
			end
			canAdd = true
		elseif n and value and canAdd and n > 0 and n < 10 ^ (#tostring(value) - 1) then
			value += n
			out[#out] = tostring(value)
			canAdd = n >= 20 and n % 10 == 0
		elseif n then
			value = n
			canAdd = n >= 20 and n % 10 == 0
			table.insert(out, tostring(n))
		else
			value = if word:match("^%d+$") then tonumber(word) else nil
			canAdd = false
			table.insert(out, word)
		end
	end
	s = table.concat(out, " ")
	s = s:gsub("(%d) out of (%d)", "%1 %2"):gsub("(%d) ([ap]m)%f[%W]", "%1%2")
	return s
end

-- Phrase intents: whole phrases that mean one thing collapse to one concept, on both the
-- guess and the board form, so "destroy the earth" ~ "World domination".
local INTENTS: { { string } } = {}
local function intent(concept: string, phrases: { string })
	table.sort(phrases, function(a, b)
		return #a > #b
	end)
	for _, phrase in phrases do
		table.insert(INTENTS, { phrase, concept })
	end
end
do
	local phrases = { "world domination", "global domination", "world conquest" }
	local objects = { "earth", "the earth", "world", "the world", "planet", "the planet" }
	for _, verb in
		string.split(
			"destroy destroying destroyed rule ruling rules conquer conquering dominate dominating "
				.. "take_over taking_over took_over takes_over",
			" "
		)
	do
		for _, object in objects do
			table.insert(phrases, verb:gsub("_", " ") .. " " .. object)
		end
	end
	intent("worlddomination", phrases)
	intent("didnt charge", {
		"forgot to charge",
		"dead battery",
		"battery dead",
		"battery died",
		"battery ran out",
		"no battery",
		"low battery",
		"forgot charger",
		"forgot the charger",
		"forgot his charger",
		"forgot her charger",
		"forgot my charger",
	})
	intent("trip", { "wipe out", "wiped out", "wiping out", "wipeout", "wipes out" })
end

-- Every phrase starts at a word boundary, so a text holding none of the phrases' first words cannot
-- change; checking those words first skips ~100 pattern scans for nearly every form.
local INTENT_FIRST: { [string]: boolean } = {}
for _, rule in INTENTS do
	INTENT_FIRST[rule[1]:match("^%S+") :: string] = true
end

local function applyIntents(s: string): string
	local any = false
	for word in s:gmatch("%w+") do
		if INTENT_FIRST[word] then
			any = true
			break
		end
	end
	if not any then
		return s
	end
	for _, rule in INTENTS do
		s = s:gsub("%f[%w]" .. rule[1] .. "%f[%W]", rule[2])
	end
	return s
end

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
			.. "did do does doing done have has had having got get gets getting just like um uh so really probably maybe "
			.. "think guess very too then there some someone somebody person people thing stuff would could should "
			.. "will can hes shes theyre oh yeah yes ok okay also still all up",
		" "
	)
do
	STOP[word] = true
end

-- Irregular verb and noun forms -> their base word, before stemming.
local IRREGULAR: { [string]: string } = {
	fell = "fall",
	fallen = "fall",
	lost = "lose",
	ran = "run",
	ate = "eat",
	eaten = "eat",
	broke = "break",
	broken = "break",
	caught = "catch",
	threw = "throw",
	thrown = "throw",
	went = "go",
	gone = "go",
	won = "win",
	sang = "sing",
	sung = "sing",
	swam = "swim",
	drove = "drive",
	driven = "drive",
	wrote = "write",
	written = "write",
	flew = "fly",
	flown = "fly",
	slept = "sleep",
	cried = "cry",
	cries = "cry",
	died = "die",
	dying = "die",
	spent = "spend",
	stole = "steal",
	stolen = "steal",
	sat = "sit",
	made = "make",
	took = "take",
	taken = "take",
	saw = "see",
	seen = "see",
	began = "begin",
	begun = "begin",
	bought = "buy",
	brought = "bring",
	fought = "fight",
	felt = "feel",
	hid = "hide",
	hidden = "hide",
	slid = "slide",
	children = "child",
	mice = "mouse",
	teeth = "tooth",
	feet = "foot",
	geese = "goose",
	men = "man",
	women = "woman",
}

-- Stemmed words that share one meaning: "tripping", "fall down" and "slipped" all read "trip".
-- shortcut: global, so a "Fall" (autumn) answer also matches "trip"; move to per-board aliases if that bites.
local CONCEPTS: { [string]: string } = {
	fall = "trip",
	stumbl = "trip",
	slip = "trip",
	tumbl = "trip",
	faceplant = "trip",
}
-- Direction words dropped right after a "trip" concept ("falling down", "tripping over").
local PARTICLES: { [string]: boolean } = { down = true, over = true, out = true }

local function stem(word: string): string
	local n = #word
	if n < 3 or word == "neg" then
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
		last = word:sub(-1)
	end
	if #word >= 4 and last == "e" then
		word = word:sub(1, -2)
	elseif #word >= 3 and last == "y" then
		word = word:sub(1, -2) .. "i" -- "cry", "crying" and "cries" all read "cri"
	end
	return word
end

local canonicalCache: { [string]: { string } } = {}
local canonicalCount = 0

-- Ordered canonical tokens. Forms whose every word is a filler word keep their words
-- so a board answer like "The Who" still exists; player input never does.
function FuzzyMatcher.canonical(input: string, keepFiller: boolean?): { string }
	local key = (if keepFiller then "1" else "0") .. input
	local cached = canonicalCache[key]
	if cached then
		return cached
	end
	if canonicalCount >= CACHE_LIMIT then
		table.clear(canonicalCache)
		canonicalCount = 0
	end
	canonicalCount += 1
	local s = fold(input)
	s = s:gsub("['’`]", ""):gsub("&", " and "):gsub("[^%w%s]", " ")
	s = s:gsub("mc%s+donald", "mcdonald"):gsub("xbox%s+one", "xbox"):gsub("xbox%s+series%s*[xs]?", "xbox")
	s = s:gsub("nintendo%s+switch", "switch")
	s = applyIntents(numberize(s))
	local raw: { string } = {}
	for word in s:gmatch("%S+") do
		local expanded = SHORTHAND[word] or word
		for part in expanded:gmatch("%S+") do
			-- Neighbouring digit groups join, so "6 7", "6-7", "6/7" and "six seven" all read "67".
			local previous = raw[#raw]
			if part:match("^%d+$") and previous and previous:match("^%d+$") then
				raw[#raw] = previous .. part
			else
				table.insert(raw, part)
			end
		end
	end
	local out: { string } = {}
	for _, word in raw do
		if NEGATION[word] then
			if out[#out] ~= "neg" then
				table.insert(out, "neg")
			end
		elseif not STOP[word] then
			local root = stem(IRREGULAR[word] or word)
			root = CONCEPTS[root] or root
			if not (PARTICLES[root] and out[#out] == "trip") then
				table.insert(out, root)
			end
		end
	end
	if #out == 0 and keepFiller then
		for _, word in raw do
			table.insert(out, stem(IRREGULAR[word] or word))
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
	return limit > 0 and math.abs(#a - #b) <= limit and FuzzyMatcher.within(a, b, limit) <= limit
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

-- Returns the 1-based rank of the best matching answer, the answer and its score (lower is better,
-- 0 is exact), or nil when nothing matches.
function FuzzyMatcher.match(input: string, answers: { Answer }): (number?, Answer?, number?)
	local guess = FuzzyMatcher.normalize(input)
	if guess == "" then
		return nil, nil, nil
	end
	local phrase = FuzzyMatcher.canonical(input)
	local bestRank, bestScore = nil, math.huge
	for rank, answer in answers do
		local aliases = answer.aliases
		for i = 0, if aliases then #aliases else 0 do
			local form = if i == 0 then answer.text else (aliases :: { string })[i]
			local norm = FuzzyMatcher.normalize(form)
			local score: number
			if norm == guess then
				score = 0
			elseif subset(guess, norm) then
				score = 0.5
			else
				-- Edit distance is at least the length gap, so skip forms that cannot be close enough.
				local limit = allowed(math.min(#guess, #norm))
				if limit > 0 and math.abs(#guess - #norm) <= limit then
					local dist = FuzzyMatcher.within(guess, norm, limit)
					score = if dist <= limit then dist else math.huge
				else
					score = math.huge
				end
			end
			if score > 0 then
				score = math.min(score, phraseScore(phrase, FuzzyMatcher.canonical(form, true)))
			end
			if score < bestScore then
				if score == 0 then
					-- Only an exact form scores 0: nothing beats it and later ranks lose ties, so stop here.
					return rank, answer, 0
				end
				bestRank, bestScore = rank, score
			end
		end
	end
	if bestRank then
		return bestRank, answers[bestRank], bestScore
	end
	return nil, nil, nil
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
