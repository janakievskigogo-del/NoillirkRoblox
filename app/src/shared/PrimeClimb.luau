--!strict
-- Noillirk Prime's own climbs: a better answer takes it through more cloud pairs, so each has its own length.
-- The server times the reveal with these and the client flies them (client/Mascots/PrimeFlight).
local PrimeClimb = {
	MASCOT = "NoillirkPrime",
	-- True Noillirk's climb: two trips at a rush, because the sky goes past so much faster.
	RUSH = 3,
	-- Seconds for 0, 1 and 2 trips through the clouds, and for the rush.
	SECONDS = { [0] = 3.5, [1] = 4.07, [2] = 6.24, [3] = 4.1 },
}

-- Grounded to Kite swim one wide loop, Cloud Nine and Jet Stream take one trip, Sky High takes two.
function PrimeClimb.trips(points: number): number
	return if points >= 200 then PrimeClimb.RUSH elseif points >= 100 then 2 elseif points >= 32 then 1 else 0
end

-- The celebration of a run's last answer waits until the dragon has landed, so the results wait this much longer.
-- (A little more than client/TierFx takes.)
function PrimeClimb.celebration(points: number): number
	return if points >= 200 then 3.3 elseif points >= 100 then 1.9 elseif points >= 64 then 1.5 else 0
end

return PrimeClimb
