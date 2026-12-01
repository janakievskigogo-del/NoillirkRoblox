--!strict
local Ranked = require("../src/shared/Ranked")

-- Ladder, divisions and labels.
assert(Ranked.label(0) == "BREEZE I", Ranked.label(0))
assert(Ranked.label(150) == "BREEZE II", Ranked.label(150))
assert(Ranked.label(299) == "BREEZE III", Ranked.label(299))
assert(Ranked.label(300) == "CLOUD I", Ranked.label(300))
assert(Ranked.label(1420) == "LUNAR III", Ranked.label(1420))
assert(Ranked.label(1799) == "SUPERNOVA III", Ranked.label(1799))
assert(Ranked.label(2600) == "TRUE NOILLIRK", Ranked.label(2600))
local from, to, fraction = Ranked.progress(1420)
assert(from == 1400 and to == 1500 and math.abs(fraction - 0.2) < 1e-9, "progress")

-- Matchmaking window widens every 8 s and caps at +-500 from 24 s.
assert(Ranked.window(0) == 150 and Ranked.window(7.9) == 150, "window start")
assert(Ranked.window(8) > 150 and Ranked.window(16) > Ranked.window(8), "window widens")
assert(Ranked.window(24) == 500 and Ranked.window(600) == 500, "window cap")

-- RP deltas stay in the specified bands.
for gap = -1000, 1000, 50 do
	local win, loss = Ranked.delta(1000, 1000 + gap, "win"), Ranked.delta(1000, 1000 + gap, "loss")
	assert(win >= 22 and win <= 32, `win {win} at gap {gap}`)
	assert(loss <= -14 and loss >= -22, `loss {loss} at gap {gap}`)
end
assert(Ranked.delta(1000, 1000, "draw") == 0, "draw")
assert(Ranked.delta(1000, 1000, "win", true) == 54, "placement doubles")

-- Floor at 0, promotion sets a shield, the shield holds one demotion.
local record = Ranked.new("2026-12")
record.rp = 10
Ranked.apply(record, -22, false)
assert(record.rp == 0, "floored at 0")
record.rp = 290
local _, promoted = Ranked.apply(record, 30, true)
assert(promoted and record.rp == 320 and record.shield, "promoted into CLOUD with shield")
local change, _, used = Ranked.apply(record, -22, false)
assert(used and record.rp == 300 and change == -20 and not record.shield, "shield held at tier floor")
Ranked.apply(record, -22, false)
assert(record.rp == 278, "second loss demotes")

-- Season rewards: 10 wins at a tier (or above) lock it; paid once; soft reset keeps 60% above 300.
local season = Ranked.new("2026-11")
season.rp = 1300
season.wins = { 0, 0, 0, 4, 6, 0, 0 }
assert(Ranked.earnedTier(season) == 4, "AURORA earned from wins at AURORA and LUNAR")
local claim = Ranked.rollSeason(season, "2026-12")
assert(claim and claim.tier == 4 and claim.feathers == 10000, "claim")
assert(season.rp == 300 + math.floor(1000 * 0.6), "soft reset")
assert(season.lastRewardedSeason == "2026-11" and season.season == "2026-12", "season keys")
assert(Ranked.rollSeason(season, "2026-12") == nil, "same season never pays twice")
assert(#season.trophies == 2, "trophies recorded")

-- A stale record that already paid its season is rolled forward without a second payout.
local stale =
	Ranked.read({ rp = 900, season = "2026-10", lastRewardedSeason = "2026-10", wins = { 20 } }, "2026-12")
assert(Ranked.rollSeason(stale, "2026-12") == nil and stale.season == "2026-12", "no double pay")

-- Garbage input reads as a fresh record.
local fresh = Ranked.read({ rp = -5, wins = "x", trophies = { 1, "ok" } }, "2026-12")
assert(fresh.rp == Ranked.START_RP and fresh.wins[1] == 0 and #fresh.trophies == 1, "sanitised")

assert(Ranked.seasonKey(0) == "1970-01", Ranked.seasonKey(0))
assert(Ranked.secondsLeft(0) == 31 * 86400, tostring(Ranked.secondsLeft(0)))

print("Ranked.spec passed")
