--!strict
-- Daily climb: the same prompts, in the same order, for everyone on a UTC day. Resets at 00:00 UTC.
-- Pure Luau (its own seeded generator, no Random) so servers and Lune tests agree exactly.

local Daily = { Count = 7 }

function Daily.today(time: number?): number
	return (time or os.time()) // 86400
end

-- Picks `count` entries from `prompts` for `day`. Ids are sorted first so module load order never matters.
function Daily.pick(prompts: { any }, day: number, count: number?): { any }
	local list = table.clone(prompts)
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	local state = (day * 2654435761 + 12345) % 4294967296
	for i = #list, 2, -1 do
		state = (1664525 * state + 1013904223) % 4294967296
		local j = state % i + 1
		list[i], list[j] = list[j], list[i]
	end
	local picked = {}
	for i = 1, math.min(count or Daily.Count, #list) do
		picked[i] = list[i]
	end
	return picked
end

return Daily
