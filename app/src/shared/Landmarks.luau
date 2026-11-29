--!strict
-- Absolute-altitude landmarks, shared by the world, the ruler and the server. They never change the
-- points, altitude or Feather math, which follow AltitudeCurve (700 pts = 14,000 m).

return {
	{ name = "Pond Clearing", height = 0 },
	{ name = "Village Rooftops", height = 1000 },
	{ name = "Foothills", height = 5000 },
	{ name = "Storm Peaks", height = 8000 },
	{ name = "High Snowfields", height = 12000 },
	{ name = "Stratosphere", height = 20000 },
	{ name = "Moon Gate", height = 100000 },
}
