-- Records every mascot's REAL climb by running the game's own Luau outside Studio.
-- Reads app/src only; writes nothing there. Run from app/:  lune run ../tools/anim-preview/bake/bake.luau   (or just: node build.mjs)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local process = require("@lune/process")
local rbx = require("@lune/roblox")

local SRC = "src/"
local FPS = 60
local UDim2, Vector2, Color3 = rbx.UDim2, rbx.Vector2, rbx.Color3

-- ---------- a tiny stand-in for Roblox instances ----------
local Inst = {}
local DEFAULT = {
	Position = UDim2.new(), Size = UDim2.new(), AnchorPoint = Vector2.new(), Rotation = 0, Visible = true,
	ZIndex = 1, BackgroundTransparency = 0, BackgroundColor3 = Color3.new(0.64, 0.64, 0.65), GroupTransparency = 0,
	Transparency = 0, Scale = 1, Thickness = 1, Enabled = true, Color = Color3.new(1, 1, 1), ClipsDescendants = false,
	Offset = Vector2.new(), LayoutOrder = 0, Name = "",
}
local GUI = { Frame = true, CanvasGroup = true, TextLabel = true, ImageLabel = true, TextButton = true }
local serial = 0
local new: (string) -> any
local function scaleOf(node): number
	for _, c in node._c do
		if c._class == "UIScale" then return c.Scale end
	end
	return 1
end
-- World transform of a node's local space: a rotation/scale matrix plus origin.
local function world(node): (number, number, number, number, number, number)
	if not node or not GUI[node._class] then return 1, 0, 0, 0, 0, 0 end
	local s, r, ox, oy, pw, ph = world(node._parent)
	local k = scaleOf(node)
	local p, z, a = node.Position, node.Size, node.AnchorPoint
	local w, h = (pw * z.X.Scale + z.X.Offset) , (ph * z.Y.Scale + z.Y.Offset)
	local cx = pw * p.X.Scale + p.X.Offset - a.X * w * k + w * k / 2
	local cy = ph * p.Y.Scale + p.Y.Offset - a.Y * h * k + h * k / 2
	local wx, wy = ox + s * (cx * math.cos(r) - cy * math.sin(r)), oy + s * (cx * math.sin(r) + cy * math.cos(r))
	local r2, s2 = r + math.rad(node.Rotation), s * k
	return s2, r2, wx - s2 * (w / 2 * math.cos(r2) - h / 2 * math.sin(r2)), wy - s2 * (w / 2 * math.sin(r2) + h / 2 * math.cos(r2)), w, h
end
local METHODS = {}
function METHODS.IsA(self, class)
	return self._class == class or class == "Instance" or (GUI[self._class] and (class == "GuiObject" or class == "GuiBase2d")) or false
end
function METHODS.GetChildren(self) return table.clone(self._c) end
function METHODS.GetDescendants(self)
	local out = {}
	local function walk(n) for _, c in n._c do table.insert(out, c) walk(c) end end
	walk(self)
	return out
end
function METHODS.FindFirstChild(self, name, deep)
	for _, c in if deep then self:GetDescendants() else self._c do if c.Name == name then return c end end
	return nil
end
METHODS.WaitForChild = METHODS.FindFirstChild
function METHODS.FindFirstChildOfClass(self, class)
	for _, c in self._c do if c._class == class then return c end end
	return nil
end
function METHODS.FindFirstChildWhichIsA(self, class, deep)
	for _, c in if deep then self:GetDescendants() else self._c do if c:IsA(class) then return c end end
	return nil
end
function METHODS.FindFirstAncestor(self, name)
	local n = self._parent
	while n and n.Name ~= name do n = n._parent end
	return n
end
function METHODS.IsDescendantOf(self, other)
	local n = self._parent
	while n and n ~= other do n = n._parent end
	return n ~= nil
end
function METHODS.GetAttribute(self, k) return self._a[k] end
function METHODS.SetAttribute(self, k, v) self._a[k] = v end
function METHODS.Destroy(self) self.Parent = nil end
function METHODS.Clone(self)
	local copy = new(self._class)
	for k, v in self._p do copy._p[k] = v end
	for k, v in self._a do copy._a[k] = v end
	for _, c in self._c do c:Clone().Parent = copy end
	return copy
end
Inst.__index = function(self, key)
	local m = METHODS[key]
	if m then return m end
	if key == "Parent" then return rawget(self, "_parent") end
	if key == "ClassName" then return self._class end
	local v = self._p[key]
	if v ~= nil then return v end
	if key == "AbsolutePosition" or key == "AbsoluteSize" then
		local s, r, x, y, w, h = world(self)
		if key == "AbsoluteSize" then return Vector2.new(w * s, h * s) end
		-- Roblox reports the unrotated corner around the true centre.
		local cx = x + s * (w / 2 * math.cos(r) - h / 2 * math.sin(r))
		local cy = y + s * (w / 2 * math.sin(r) + h / 2 * math.cos(r))
		return Vector2.new(cx - w * s / 2, cy - h * s / 2)
	end
	if DEFAULT[key] ~= nil then return DEFAULT[key] end
	for _, c in self._c do if c.Name == key then return c end end
	return nil
end
Inst.__newindex = function(self, key, value)
	if key == "Parent" then
		local old = rawget(self, "_parent")
		if old then table.remove(old._c, table.find(old._c, self) :: number) end
		rawset(self, "_parent", value)
		if value then table.insert(value._c, self) end
	else
		self._p[key] = value
	end
end
function new(class)
	serial += 1
	local self = { _class = class, _p = { Name = class }, _a = {}, _c = {}, _id = serial }
	return setmetatable(self, Inst) :: any
end

-- ---------- module loading ----------
local cache = {}
local nodeOf
local function exists(path) return fs.isFile(path) end
local NodeMeta = {}
NodeMeta.__index = function(self, key)
	if key == "Parent" then return nodeOf((string.gsub(self._path, "/?[^/]*$", ""))) end
	if key == "Name" then return string.match(self._path, "[^/]*$") end
	if key == "IsA" then return function(_, c) return c == "ModuleScript" end end
	if key == "WaitForChild" then return function(_, n) return nodeOf(self._path .. "/" .. n) end end
	if key == "FindFirstChild" then
		return function(_, n)
			local p = self._path .. "/" .. n
			return if exists(SRC .. p .. ".luau") or fs.isDir(SRC .. p) then nodeOf(p) else nil
		end
	end
	return nodeOf(self._path .. "/" .. key)
end
local nodes = {}
function nodeOf(path)
	nodes[path] = nodes[path] or setmetatable({ _path = path }, NodeMeta)
	return nodes[path]
end
local quiet; quiet = setmetatable({}, { __index = function() return quiet end, __call = function() return quiet end })
local env
local function load(node)
	local path = node._path
	if cache[path] ~= nil then return cache[path] end
	if path == "client/Sounds" then cache[path] = quiet return quiet end
	local file = if exists(SRC .. path .. ".luau") then SRC .. path .. ".luau" else SRC .. path .. "/init.luau"
	local e = setmetatable({ script = node }, { __index = env })
	cache[path] = luau.load(fs.readFile(file), { debugName = path, environment = e :: any, injectGlobals = false })()
	return cache[path]
end
local seedState = 7
local fakeRandom = { new = function()
	return { NextNumber = function(_, a, b)
		seedState = (seedState * 16807) % 2147483647
		local u = seedState / 2147483647
		return if a then a + (b - a) * u else u
	end, NextInteger = function(self, a, b) return math.floor(self:NextNumber(a, b + 1)) end }
end }
local services = setmetatable({ ReplicatedStorage = { Shared = nodeOf("shared"), WaitForChild = function(_, n) return nodeOf(string.lower(n)) end } }, { __index = function() return quiet end })
env = setmetatable({
	Instance = { new = function(class, parent) local i = new(class) if parent then i.Parent = parent end return i end },
	game = { GetService = function(_, n) return services[n] end },
	workspace = quiet, Random = fakeRandom, require = load, task = quiet,
	typeof = function(v) return if type(v) == "table" and getmetatable(v) == Inst then "Instance" else typeof(v) end,
}, { __index = function(_, k)
	local g = (getfenv and nil) or nil
	if rbx[k] ~= nil then return rbx[k] end
	return g
end })
for _, name in { "math", "string", "table", "bit32", "buffer", "utf8", "os", "coroutine", "pairs", "ipairs", "next", "select", "tostring", "tonumber", "type", "assert", "error", "pcall", "xpcall", "setmetatable", "getmetatable", "rawget", "rawset", "rawequal", "rawlen", "unpack", "print", "warn", "newproxy" } do
	local ok, v = pcall(function() return ({ math = math, string = string, table = table, bit32 = bit32, buffer = buffer, utf8 = utf8, os = os, coroutine = coroutine, pairs = pairs, ipairs = ipairs, next = next, select = select, tostring = tostring, tonumber = tonumber, type = type, assert = assert, error = error, pcall = pcall, xpcall = xpcall, setmetatable = setmetatable, getmetatable = getmetatable, rawget = rawget, rawset = rawset, rawequal = rawequal, rawlen = rawlen, unpack = unpack, print = print, warn = warn, newproxy = newproxy } :: any)[name] end)
	if ok then rawset(env, name, v) end
end

-- ---------- recording ----------
local function q(v, n) local m = 10 ^ (n or 1) return math.round(v * m) / m end
local function hex(c) return string.format("%02x%02x%02x", math.clamp(math.round(c.R * 255), 0, 255), math.clamp(math.round(c.G * 255), 0, 255), math.clamp(math.round(c.B * 255), 0, 255)) end
local function gradientKey(g)
	local c, t = g._p.Color, g._p.Transparency
	local out = { tostring(q(g.Rotation)) , tostring(q(g.Offset.X, 2)) .. "," .. tostring(q(g.Offset.Y, 2)) }
	local cs, ts = {}, {}
	if typeof(c) == "ColorSequence" then for _, k in c.Keypoints do table.insert(cs, q(k.Time, 4) .. ":" .. hex(k.Value)) end end
	if typeof(t) == "NumberSequence" then for _, k in t.Keypoints do table.insert(ts, q(k.Time, 4) .. ":" .. q(k.Value, 2)) end end
	table.insert(out, table.concat(cs, " "))
	table.insert(out, table.concat(ts, " "))
	return table.concat(out, "|")
end
-- One row per GUI object: parent, z, visible, x, y, sx, sy, w, h, sw, sh, ax, ay, rot, scale, colour, alpha, corner, stroke, gradient, clip
local function sample(node, parentIndex)
	local p, z, a = node.Position, node.Size, node.AnchorPoint
	local corner, stroke, grad, strokeGrad = "", "", "", ""
	for _, c in node._c do
		if c._class == "UICorner" then local r = c.CornerRadius corner = q(r.Scale, 2) .. "," .. q(r.Offset)
		elseif c._class == "UIStroke" and c.Enabled then
			stroke = hex(c.Color) .. "," .. q(c.Thickness) .. "," .. q(c.Transparency, 2)
		elseif c._class == "UIGradient" and c.Enabled then grad = gradientKey(c) end
	end
	local canvas = node._class == "CanvasGroup"
	return { parentIndex, node.ZIndex, if node.Visible then 1 else 0, q(p.X.Offset), q(p.Y.Offset), q(p.X.Scale, 3), q(p.Y.Scale, 3), q(z.X.Offset), q(z.Y.Offset), q(z.X.Scale, 3), q(z.Y.Scale, 3), q(a.X, 2), q(a.Y, 2), q(node.Rotation), q(scaleOf(node), 3), hex(node.BackgroundColor3), q(1 - node.BackgroundTransparency, 2), corner, stroke, grad, if canvas then q(1 - node.GroupTransparency, 2) else 1 }
end

local Config = load(nodeOf("shared/Config"))
local Catalog = load(nodeOf("shared/Catalog"))
local Screen = load(nodeOf("client/Screen"))
Screen.reduceMotion = false
local Mascots = load(nodeOf("client/Mascots"))
local Spectacle = load(nodeOf("client/MascotSpectacle"))

local liveCtx: any
local PHASE = { prep = "COIL", ascent = "RISE", sustain = "FOLLOW", decel = "SETTLE", stop = "SETTLE", settle = "RECOVER", idle = "HANG" }
local function record(def)
	seedState = 7
	local container = new("Frame")
	local root = new("Frame"); root.Parent = container; root.Size = UDim2.fromOffset(1, 1); root.BackgroundTransparency = 1
	local stage = new("Frame"); stage.Parent = root; stage.Size = UDim2.fromOffset(1, 1); stage.BackgroundTransparency = 1; stage.ZIndex = 3
	local body = new("Frame"); body.Name = "StageBody"; body.Parent = stage; body.Size = UDim2.fromOffset(1, 1); body.BackgroundTransparency = 1; body.ZIndex = 3
	local model, animate = Mascots(body, def.id)
	local prime = def.id == "NoillirkPrime"
	local spectacle = Spectacle.create(stage, def.id, 3)
	local Pixel = load(nodeOf("client/Mascots/Pixel"))
	-- Find the live state through the pose the controller publishes.
	local ids, order, last, tracks, phases = {}, {}, {}, {}, {}
	local dt, t = 1 / FPS, 0
	local frame = 0
	local states = {}
	local function snap()
		local seen = {}
		local function walk(n, parentIndex)
			if not GUI[n._class] then return end
			local i = ids[n]
			if not i then
				table.insert(order, n)
				i = #order
				ids[n] = i
				last[i], tracks[i] = {}, {}
			end
			seen[i] = true
			local now, before = sample(n, parentIndex), last[i]
			local changed = {}
			for k, v in now do
				if before[k] ~= v then table.insert(changed, k) table.insert(changed, v) before[k] = v end
			end
			if #changed > 0 then table.insert(tracks[i], { frame, changed }) end
			if now[3] == 0 then return end
			for _, c in n._c do walk(c, i) end
		end
		walk(stage, 0)
		for i in order do
			if not seen[i] and last[i][3] ~= 0 and order[i]._parent == nil then last[i][3] = 0 table.insert(tracks[i], { frame, { 3, 0 } }) end
		end
		frame += 1
	end
	-- Warm up in the idle hover so the loop starts from a natural pose.
	local tilt = 0
	local function tick(alpha)
		t += dt
		spectacle.update(dt, t, alpha)
		if prime then
			-- Prime trails its own head, so it needs the root position before it animates.
			local at = Vector2.new(math.sin(t * 1.22) * 6, math.sin(t * 2.1) * 7)
			model:SetAttribute("PrimeRootPosition", at)
		end
		animate(dt, if alpha > 0.07 then "climb" else "idle")
		-- Same body lean as Mascot.update: 9 degrees into a climb (the Phoenix pitches 15 instead).
		tilt += (alpha * 9 - tilt) * (1 - math.exp(-dt * 6))
		body.Position = UDim2.fromOffset(0, alpha * 5)
		body.Rotation = math.sin(t * 1.45) * 4 - (if def.id == "Phoenix" then tilt / 9 * 15 else tilt)
		if prime then body.Position, body.Rotation = UDim2.fromOffset(0, 0), 0 end
		Spectacle.poseBody(container)
	end
	for _ = 1, 60 do tick(0) end
	-- The Shop's CLIMB preview: lift eases in, cruises, eases out, then the pet hangs.
	local RAMP, HOLD, OUT, HANG = 0.35, 1.7, 0.4, 1.2
	local clock, hang = 0, 0
	while hang < HANG and frame < 330 do
		clock += dt
		local a = if clock < RAMP then clock / RAMP elseif clock < HOLD then 1 elseif clock < HOLD + OUT then 1 - (clock - HOLD) / OUT else 0
		a = a * a * (3 - 2 * a)
		tick(a)
		local s = liveCtx.state
		if s == "idle" and clock > HOLD then hang += dt end
		-- Frame 0 is the first frame of the wind-up.
		if s ~= "idle" or frame > 0 then
			table.insert(states, PHASE[s] or "HANG")
			snap()
		end
	end
	for i, s in states do if i == 1 or states[i - 1] ~= s then table.insert(phases, { s, i - 1 }) end end
	local fx = {}
	for i, n in order do if n._class == "CanvasGroup" then table.insert(fx, i) end end
	return { fx = fx, id = def.id, name = def.name or def.id, rarity = def.rarity, stage = def.stageScale or 1, frames = frame, phases = phases, tracks = tracks }
end

-- Every recipe context records its state on `state`; capture it when Kit builds the context.
local Kit = load(nodeOf("client/Spectacles/Kit"))
local kitNew = Kit.new
Kit.new = function(ctx, ...) liveCtx = ctx return kitNew(ctx, ...) end

-- Optional arguments: mascot ids to record (none = all).
local only = {}
for _, id in process.args do only[id] = true end
local all = next(only) == nil
local OUT = "../tools/anim-preview/bake/out/"
if not fs.isDir(OUT) then fs.writeDir(OUT) end
for _, def in Config.Mascots do
	if all or only[def.id] then
		local ok, res = pcall(record, def)
		if ok then
			fs.writeFile(OUT .. def.id .. ".json", serde.encode("json", res))
			print(def.id, res.frames, #res.tracks, serde.encode("json", res.phases))
		else
			print("FAILED", def.id, tostring(res))
		end
	end
end
