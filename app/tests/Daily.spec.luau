--!strict
-- lune run tests/Daily.spec
local Daily = require("../src/shared/Daily")

local prompts = {}
for i = 1, 300 do
	table.insert(prompts, { id = string.format("P_%03d", i) })
end
local function ids(list)
	local out = {}
	for _, p in list do
		table.insert(out, p.id)
	end
	return table.concat(out, ",")
end

-- UTC day boundaries.
assert(Daily.today(0) == 0 and Daily.today(86399) == 0 and Daily.today(86400) == 1)

local day = Daily.today(1796947200)
local a = Daily.pick(prompts, day)
assert(#a == 7, "seven prompts")
-- Same day: same set and order, whatever order the bank was loaded in.
local reversed = {}
for i = #prompts, 1, -1 do
	table.insert(reversed, prompts[i])
end
assert(ids(Daily.pick(reversed, day)) == ids(a), "load order must not matter")
assert(ids(Daily.pick(prompts, day)) == ids(a), "deterministic")
-- No repeats inside a day.
local seen = {}
for _, p in a do
	assert(not seen[p.id], "duplicate " .. p.id)
	seen[p.id] = true
end
-- Different days differ.
assert(ids(Daily.pick(prompts, day + 1)) ~= ids(a), "next day changes")
-- Small banks never error.
assert(#Daily.pick({ { id = "x" } }, day) == 1)
-- Input is not mutated.
assert(prompts[1].id == "P_001" and prompts[300].id == "P_300")
print("Daily: all checks pass")
