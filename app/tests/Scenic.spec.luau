--!strict
-- lune run tests/Scenic.spec
local fs = require("@lune/fs")
local Scenic = require("../src/shared/Scenic")

-- Boundaries match the client band list (each band's first metre, minus the 0 m and 1 m lobby bands).
local firsts = { 450 } -- VILLAGE_FIRST is a named constant in Bands
for first in fs.readFile("src/client/World/Bands.luau"):gmatch("first = (%d+),") do
	local n = tonumber(first) :: number
	if n > 1 then
		table.insert(firsts, n)
	end
end
table.sort(firsts)
assert(#firsts == #Scenic.BOUNDARIES, `boundary count {#firsts} vs {#Scenic.BOUNDARIES}`)
for i, b in Scenic.BOUNDARIES do
	assert(firsts[i] == b, `boundary {i}: {firsts[i]} vs {b}`)
end

-- Upward only; misses never move.
assert(Scenic.rest(500, 500, true) == 500)
for from = 0, 30000, 37 do
	for _, gain in { 1, 5, 20, 90, 400, 2500 } do
		local to = from + gain
		assert(Scenic.rest(from, to, false) >= to, "never lower")
		assert(Scenic.rest(from, to, true) >= to, "never lower (new)")
	end
end
-- Seam skip for everyone; forest seams stay small.
assert(Scenic.rest(7000, 7990, false) == 8040)
assert(Scenic.rest(7000, 8030, false) == 8040)
assert(Scenic.rest(7000, 8040, false) == 8040)
assert(Scenic.rest(40, 58, false) == 65)
assert(Scenic.rest(10, 30, false) == 30, "far from the 60 m line: untouched")
-- New players are pulled into a nearby showcase band (and still off its seam); veterans are not.
assert(Scenic.rest(300, 400, false) == 400)
assert(Scenic.rest(300, 400, true) == 486, tostring(Scenic.rest(300, 400, true)))
assert(Scenic.rest(900, 1400, true) == 1665)
assert(Scenic.rest(12000, 12450, true) == 12725)
assert(Scenic.rest(2000, 2300, true) == 2300, "already in a showcase band")
print("Scenic.spec ok")
