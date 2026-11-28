--!strict
-- Studio twin of tools/build_prompts.py, run through the Roblox_Studio MCP (execute_luau, Edit mode).
-- Usage: set _G.NoillirkSpec to the concatenated tools/prompt_spec/*.tsv text, then run this file.
-- It reads the current boards from ServerStorage.Prompts, builds the 12 packs exactly like the
-- Python builder (same shares, same trimming, same source text) and replaces the pack modules.

local PACKS = {
	G = "GenZAndTikTokMemes",
	B = "BrainrotAndViralInternet",
	R = "Roblox",
	M = "GamingAndMinecraft",
	F = "FunnyAndImaginative",
	S = "SchoolAndEverydayLife",
	D = "FoodAndSnacks",
	A = "AnimalsAndNature",
	V = "MoviesCartoonsAndAnime",
	H = "Superheroes",
	P = "SportsAndFootball",
	U = "MusicAndPopCulture",
}
local ORDER = { "G", "B", "R", "M", "F", "S", "D", "A", "V", "H", "P", "U" }

local registry = game:GetService("ServerStorage"):WaitForChild("Prompts")

-- Old boards come from the modules' source text so nothing is required or cached.
local old: { [string]: string } = {}
for _, child in registry:GetChildren() do
	if child:IsA("ModuleScript") then
		for text, board in child.Source:gmatch('{%s*"([^"]*)",%s*"([^"]*)",?%s*}') do
			old[text] = board
		end
	end
end

local function trim(names: { string }, shares: { number }): { string }
	local total = 0
	for _, s in shares do
		total += s
	end
	while total > 100 do
		local top, j = 0, 0
		for i, s in shares do
			if s >= top then
				top, j = s, i
			end
		end
		shares[j] -= 1
		total -= 1
	end
	local out = {}
	for i, name in names do
		out[i] = name .. ":" .. shares[i]
	end
	return out
end

local packs: { [string]: { { string } } } = {}
for _, code in ORDER do
	packs[code] = {}
end
local spec = _G.NoillirkSpec :: string
for line in spec:gmatch("[^\n]+") do
	line = line:gsub("\r", "")
	if line:sub(1, 1) ~= "#" and line:find("%S") then
		local parts = string.split(line, "\t")
		assert(#parts == 5, "bad spec line: " .. line)
		local kind, code, text, newText, answers = parts[1], parts[2], parts[3], parts[4], parts[5]
		local extra = {}
		for _, a in string.split(answers, "|") do
			a = a:match("^%s*(.-)%s*$") :: string
			if a ~= "" then
				table.insert(extra, a)
			end
		end
		local names, shares = {}, {}
		if kind == "K" then
			local board = assert(old[text], "missing old prompt: " .. text)
			for _, entry in string.split(board, "|") do
				local name, share = entry:match("^(.*):(%d+)$")
				table.insert(names, name :: string)
				table.insert(shares, tonumber(share) :: number)
			end
			for _, a in extra do
				table.insert(names, a)
				table.insert(shares, 1)
			end
			if newText ~= "" then
				text = newText
			end
		else
			local weights, total = {}, 0
			for i = 1, #extra do
				weights[i] = 600 // (i + 1)
				total += weights[i]
			end
			for i, a in extra do
				names[i] = a
				shares[i] = math.max(1, 100 * weights[i] // total)
			end
		end
		table.insert(packs[code], { text, table.concat(trim(names, shares), "|") })
	end
end

local made = 0
for _, code in ORDER do
	local body = {}
	for _, row in packs[code] do
		table.insert(body, '\t{\n\t\t"' .. row[1] .. '",\n\t\t"' .. row[2] .. '",\n\t},\n')
	end
	local source = "--!strict\nreturn {\n" .. table.concat(body) .. "}\n"
	local module = registry:FindFirstChild(PACKS[code]) or Instance.new("ModuleScript")
	module.Name = PACKS[code]
	module.Source = source
	module.Parent = registry
	made += #packs[code]
end
local keep = {}
for _, name in PACKS do
	keep[name] = true
end
for _, child in registry:GetChildren() do
	if child:IsA("ModuleScript") and not keep[child.Name] then
		child:Destroy()
	end
end
return `built {made} prompts into 12 packs`
