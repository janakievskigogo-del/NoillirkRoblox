--!strict

local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local gold = Color3.fromHex("#F2B134")
	local paleGold = Color3.fromHex("#FFE6A8")
	local ink = Color3.fromHex("#1A1012")
	local white = Color3.fromHex("#FFFFFF")
	local batPivot = kit.group(ctx.front, 22, 4)
	local bat = kit.soft(batPivot, 0, -29, 12, 58, Color3.fromHex("#C98A52"), 0)
	kit.soft(bat, 4, 25, 3, 38, Color3.fromHex("#E2B07A"), 0.33)
	local drum = kit.soft(ctx.back, 0, 40, 64, 26, Color3.fromHex("#8E2F2A"), 0.05)
	local rim = kit.ring(ctx.back, 0, 40, 64, 26, gold, 2.5, 0.16)

	-- Six two-legged characters take turns running past the drummer and leaping on the beat.
	local props = {}
	for k, look in
		{
			{ color = "#F2D24B", w = 26, h = 11 }, -- banana
			{ color = "#7FB7E8", w = 28, h = 14 }, -- fish
			{ color = "#E85A4F", w = 24, h = 13 }, -- sneaker
			{ color = "#9A6A42", w = 16, h = 20 }, -- coffee cup
			{ color = "#8E9AA8", w = 28, h = 16 }, -- shark fin
			{ color = "#7BC86C", w = 22, h = 16 }, -- crocodile plane
		}
	do
		local holder = kit.group(ctx.front, 0, 0)
		local legs = {}
		for _, side in { -1, 1 } do
			table.insert(legs, kit.soft(holder, side * look.w * 0.22, look.h * 0.55, 4, 9, ink, 0.04))
		end
		local prop = kit.soft(holder, 0, 0, look.w, look.h, Color3.fromHex(look.color), 0.05)
		for _, offset in { 0.3, 0.62 } do
			kit.soft(prop, look.w * offset, look.h * 0.4, 5, 5, white, 0.33)
			kit.soft(prop, look.w * offset, look.h * 0.4, 2, 2, ink, 0.33)
		end
		local streaks = kit.pool(ctx.front, 3, function(parent, s)
			local streak = kit.soft(parent, 0, 0, 2.5, 21 + s * 2, paleGold, 0.53)
			streak.Rotation = 20
			return streak
		end)
		local function poseStreak(streak: Frame, s: number)
			streak.Position = holder.Position + UDim2.fromOffset((s - 2) * 8, 26 + s * 4)
		end
		props[k] = { holder = holder, legs = legs, streaks = streaks, poseStreak = poseStreak }
	end

	local flash = kit.group(ctx.front, 38, -8)
	local impact = kit.ring(flash, 0, 0, 16, 16, paleGold, 2.5, 0.3)
	local rays = kit.pool(flash, 8, function(parent, r)
		local ray = kit.soft(parent, 0, 0, 12, 3, if r % 2 == 0 then paleGold else gold, 0.34)
		ray.Rotation = r * 45
		return ray
	end)
	local sparks = { gold, paleGold, Color3.fromHex("#FF8A3C"), white }
	kit.particles(ctx.front, 18, function(parent: Instance, i: number)
		local color = sparks[i % #sparks + 1]
		local note = i % 3 == 0
		local sprite = kit.soft(parent, 0, 0, if note then 8 else 4, if note then 6 else 4, color, 0.34)
		if note then
			kit.soft(sprite, 7, -2, 2, 11, color, 0.34)
		end
		return sprite
	end, function(sprite: Frame, i: number, life: number, clock: number)
		local angle = i * 2.4
		sprite.Position =
			UDim2.fromOffset(math.cos(angle) * life * 98, 30 + math.sin(angle) * life * 40 - life * 86)
		sprite.Rotation = math.sin(i + clock * 2) * 22
	end, 1.7)

	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local still = ctx.reduceMotion()
			local beat = (clock * 1.6) % 1
			local thump = if still then 0 else math.max(0, 1 - beat * 5)
			batPivot.Rotation = if still
				then -24
				elseif beat < 0.2 then 25 - beat / 0.2 * 95
				else -70 + (beat - 0.2) / 0.8 * 95
			drum.Size = UDim2.fromOffset(64 + thump * 10, 26 - thump * 4)
			rim.Size = drum.Size
			local hit = -1
			for k, character in props do
				local cycle = (clock * 0.32 + k / #props) % 1
				local flying = not still and cycle >= 0.72
				local flight = if flying then (cycle - 0.72) / 0.28 else 0
				local angle = clock * 1.6 + k * math.pi * 2 / #props
				if flying then
					character.holder.Position = UDim2.fromOffset(40 + flight * 60, -10 - flight * 170)
					character.holder.Rotation = flight * 720
					if flight < 0.3 then
						hit = flight / 0.3
					end
				else
					character.holder.Position =
						UDim2.fromOffset(math.cos(angle) * 82, 12 + math.sin(angle) * 32)
					character.holder.Rotation = math.sin(clock * 3 + k) * 12
				end
				for side, leg in character.legs do
					leg.Rotation = if flying
						then (side * 2 - 3) * 15
						else math.sin(clock * 14 + k + side * math.pi) * 35
				end
				if flying then
					for _ = 1, character.streaks.capacity do
						character.streaks.emit(character.poseStreak)
					end
				else
					character.streaks.clear()
				end
			end
			flash.Visible = hit >= 0
			if hit >= 0 then
				local diameter = 14 + hit * 46
				impact.Size = UDim2.fromOffset(diameter, diameter)
				local radius = diameter * 0.68
				local function poseRay(ray: Frame, r: number)
					local angle = math.rad(r * 45)
					ray.Position = UDim2.fromOffset(math.cos(angle) * radius, math.sin(angle) * radius)
					ray.Size = UDim2.fromOffset(10 + hit * 14, 3)
				end
				for _ = 1, rays.capacity do
					rays.emit(poseRay)
				end
			else
				rays.clear()
			end
		end,
	}
end
