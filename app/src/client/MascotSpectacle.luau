--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(Shared.Catalog)
local Screen = require(script.Parent.Screen)
local Ui = require(script.Parent.Ui)
local Spectacles = script.Parent.Spectacles
local Kit = require(Spectacles.Kit)

local MascotSpectacle = {}
export type Controller = {
	ownsSky: boolean,
	update: (dt: number, t: number, climbAlpha: number) -> (),
	destroy: () -> (),
}
type Builder = (Kit.Tools, Kit.Context) -> Kit.Recipe
local loadRecipe: (ModuleScript) -> Builder = require

-- A bounded canvas fades its fills, gradients and outlines together. Both recipe origins
-- coincide with the mascot's pivot, even when the whole showcase is scaled.
local function layer(root: Instance, name: string, z: number): (CanvasGroup, Frame)
	local canvas: CanvasGroup = Ui.make("CanvasGroup", {
		Name = name,
		Position = UDim2.fromOffset(-230, -260),
		Size = UDim2.fromOffset(460, 340),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		GroupTransparency = 1,
		Interactable = false,
		Visible = false,
		ZIndex = z,
		Parent = root,
	})
	return canvas, Kit.group(canvas, 230, 260)
end

local function fallback(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local color = Catalog.color(ctx.def.rarity)
	local wind = kit.group(ctx.back, -65, 18)
	wind.Rotation = -16
	local curl = kit.ribbon(wind, 0, 0, 125, 6, 3, color)
	local halo = kit.ring(ctx.back, 0, -3, 76, 63, color, 1.5, 0.45)
	return {
		step = function(_dt, clock, _alpha)
			curl(clock * 1.2)
			halo.Rotation = -14 + math.sin(clock * 0.9) * 5
		end,
	}
end

function MascotSpectacle.create(root: Instance, mascotId: string): Controller
	local def = Catalog.mascot(mascotId)
	local rank = Catalog.rank(def.rarity)
	local build: Builder = fallback
	local module = Spectacles:FindFirstChild(mascotId)
	if module and module:IsA("ModuleScript") and module ~= Spectacles.Kit then
		build = loadRecipe(module)
	end
	local backCanvas, back = layer(root, "SpectacleBack", 1)
	local frontCanvas, front = layer(root, "SpectacleFront", 5)
	local kit, updateParticles = Kit.new(rank)
	local ctx: Kit.Context = {
		back = back,
		front = front,
		def = def,
		rank = rank,
		trail = def.trail or { def.color, Color3.new(1, 1, 1) },
		reduceMotion = function()
			return Screen.reduceMotion
		end,
	}
	local recipe = build(kit, ctx)
	local clock = 0
	local visible = false
	local inStaticPose = false
	local destroyed = false
	return {
		ownsSky = rank >= 4,
		update = function(dt, _t, climbAlpha)
			if destroyed then
				return
			end
			local alpha = math.clamp(climbAlpha, 0, 1)
			local showing = alpha > 0.001
			if showing ~= visible then
				visible = showing
				backCanvas.Visible, frontCanvas.Visible = showing, showing
				if not showing then
					updateParticles(0, clock, false)
					inStaticPose = false
				end
			end
			if not visible then
				return
			end
			backCanvas.GroupTransparency, frontCanvas.GroupTransparency = 1 - alpha, 1 - alpha
			if ctx.reduceMotion() then
				if not inStaticPose then
					if recipe.rest then
						recipe.rest(alpha)
					else
						recipe.step(0, 0, alpha)
					end
					updateParticles(0, clock, false)
					inStaticPose = true
				end
			else
				inStaticPose = false
				local step = math.clamp(dt, 0, 1 / 15)
				clock += step
				recipe.step(step, clock, alpha)
				updateParticles(step, clock, true)
			end
		end,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			backCanvas:Destroy()
			frontCanvas:Destroy()
		end,
	}
end

return MascotSpectacle
