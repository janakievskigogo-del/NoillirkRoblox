-- Studio (Edit) side of tools/prompt_bank/carrier.js. Run through Roblox_Studio execute_luau after
-- replacing CARRIER_URL. Decodes the carrier PNG, checks each file's length + djb2 against the
-- manifest, then writes every script with ScriptEditorService:UpdateSourceAsync (creating missing
-- ModuleScripts), yielding between files. Paths are dot paths from game, e.g.
-- "ServerStorage.Prompts.Roblox". Nothing is written unless every file verifies.
local URL = "CARRIER_URL"
local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")

local function djb2(s: string): number
	local h = 5381
	for i = 1, #s do
		h = (h * 33 + string.byte(s, i)) % 4294967296
	end
	return h
end

local image = AssetService:CreateEditableImageAsync(Content.fromUri(URL))
local size = image.Size
local rgba = image:ReadPixelsBuffer(Vector2.zero, size)
local pixels = size.X * size.Y
local bytes = buffer.create(pixels * 3)
for i = 0, pixels - 1 do
	buffer.writeu8(bytes, i * 3, buffer.readu8(rgba, i * 4))
	buffer.writeu8(bytes, i * 3 + 1, buffer.readu8(rgba, i * 4 + 1))
	buffer.writeu8(bytes, i * 3 + 2, buffer.readu8(rgba, i * 4 + 2))
	if i % 200000 == 0 then
		task.wait()
	end
end
image:Destroy()
local data = buffer.tostring(bytes)
assert(data:sub(1, 6) == "NLPK1\n", "not a Noillirk carrier")
local headerEnd = assert(data:find("\n", 7, true), "no manifest")
local manifest = HttpService:JSONDecode(data:sub(7, headerEnd - 1))
local files = {}
local offset = headerEnd + 1
for _, entry in manifest do
	local text = data:sub(offset, offset + entry.size - 1)
	offset += entry.size
	assert(#text == entry.size and djb2(text) == entry.djb2, "verify failed: " .. entry.path)
	table.insert(files, { path = entry.path, text = text })
end
task.wait()

local function resolve(path: string): Instance
	local parts = string.split(path, ".")
	local node: Instance = game:GetService(parts[1])
	for i = 2, #parts do
		local child = node:FindFirstChild(parts[i])
		if not child then
			assert(i == #parts, "missing parent for " .. path)
			child = Instance.new("ModuleScript")
			child.Name = parts[i]
			child.Parent = node
		end
		node = child
	end
	return node
end

local report = {}
for _, file in files do
	local target = resolve(file.path) :: LuaSourceContainer
	ScriptEditorService:UpdateSourceAsync(target, function()
		return file.text
	end)
	local now = (target :: any).Source:gsub("\r\n", "\n"):gsub("\n+$", "")
	table.insert(report, `{file.path} {#now} {djb2(now)} {if now == file.text then "ok" else "MISMATCH"}`)
	task.wait()
end
return table.concat(report, "\n")
