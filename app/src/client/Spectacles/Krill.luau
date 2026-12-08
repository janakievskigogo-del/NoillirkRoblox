--!strict
local Kit = require(script.Parent.Kit)

-- Krill has no climb trail: the sprite alone carries the ascent.
return function(_kit: Kit.Tools, _ctx: Kit.Context)
	return {
		frequency = 1.55,
		step = function(_dt: number, _t: number, _alpha: number) end,
	}
end
