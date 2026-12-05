"""Sync app/src Luau files into the open Studio place (Edit mode) via the Studio MCP. No Rojo.

python sync_studio.py check   -> report drift only
python sync_studio.py push    -> push every drifted/missing file, then re-check
"""

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
SRC = os.path.join(REPO, "app", "src")
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "round-1"))

from inspect_live import call_with_retry  # noqa: E402

STUDIO_ID = os.environ.get("STUDIO_ID", "43601338-e1ae-4b6d-9f37-f768b164be53")
ROOTS = {
    "client": ["StarterPlayer", "StarterPlayerScripts", "Client"],
    "server": ["ServerScriptService", "Server"],
    "shared": ["ReplicatedStorage", "Shared"],
}


def norm(text):
    lines = [ln.rstrip() for ln in text.replace("\r\n", "\n").split("\n")]
    while lines and lines[-1] == "":
        lines.pop()
    return "\n".join(lines)


def checksum(text):
    h = 0
    for b in text.encode("utf-8"):
        h = (h * 31 + b) % 2147483647
    return h


def mapping():
    """Yield (relpath, instance path list, class name, is_container_module)."""
    for dirpath, _, files in os.walk(SRC):
        for name in files:
            if not name.endswith(".luau"):
                continue
            rel = os.path.relpath(os.path.join(dirpath, name), SRC).replace("\\", "/")
            parts = rel.split("/")
            top = parts[0]
            if top == "shared" and len(parts) > 1 and parts[1] == "Prompts":
                base = ["ServerStorage", "Prompts"]
                rest = parts[2:]
            else:
                base = ROOTS[top]
                rest = parts[1:]
            stem = rest[-1][: -len(".luau")]
            cls = "ModuleScript"
            if stem.startswith("init"):
                cls = "LocalScript" if stem == "init.client" else "Script" if stem == "init.server" else "ModuleScript"
                path = base + rest[:-1]
            else:
                path = base + rest[:-1] + [stem]
            yield rel, path, cls


LUAU_HASH = """
local function norm(s)
	s = s:gsub("\\r\\n", "\\n")
	local out = {}
	for line in (s .. "\\n"):gmatch("(.-)\\n") do
		out[#out + 1] = line:gsub("%s+$", "")
	end
	while #out > 0 and out[#out] == "" do out[#out] = nil end
	return table.concat(out, "\\n")
end
local function checksum(s)
	local h = 0
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 2147483647 end
	return h
end
local function find(path)
	local node = game:GetService(path[1])
	for i = 2, #path do
		node = node and node:FindFirstChild(path[i])
	end
	return node
end
"""


def live_checksums(entries):
    lines = [LUAU_HASH, "local result = {}", "local list = " + lua_table(entries), "for i, e in list do"]
    lines += [
        "\tlocal s = find(e.path)",
        "\tif s and s:IsA('LuaSourceContainer') then result[e.rel] = { s.ClassName, checksum(norm(s.Source)) } end",
        "\tif i % 10 == 0 then task.wait() end",
        "end",
        "return game:GetService('HttpService'):JSONEncode(result)",
    ]
    body, _ = call_with_retry(
        "execute_luau",
        {"studio_id": STUDIO_ID, "datamodel_type": "Edit", "code": "\n".join(lines)},
    )
    start, end = body.find("{"), body.rfind("}")
    if start < 0 or "not available in Play mode" in body:
        raise SystemExit("ABORT: Studio is not in Edit mode: " + body[:200])
    return json.loads(body[start : end + 1])


def lua_str(s):
    return json.dumps(s)


def lua_table(entries):
    rows = []
    for rel, path, _ in entries:
        rows.append("{ rel = %s, path = { %s } }" % (lua_str(rel), ", ".join(lua_str(p) for p in path)))
    return "{\n" + ",\n".join(rows) + "\n}"


def long_bracket(src):
    n = 1
    while ("]" + "=" * n + "]") in src:
        n += 1
    return "[" + "=" * n + "[", "]" + "=" * n + "]"


def push(rel, path, cls, src):
    open_b, close_b = long_bracket(src)
    code = LUAU_HASH + f"""
local path = {{ {", ".join(lua_str(p) for p in path)} }}
local node = game:GetService(path[1])
for i = 2, #path - 1 do
	local child = node:FindFirstChild(path[i])
	if not child then
		child = Instance.new("Folder")
		child.Name = path[i]
		child.Parent = node
	end
	node = child
end
local s = node:FindFirstChild(path[#path])
if s and not s:IsA("LuaSourceContainer") then
	-- A plain Folder standing where a container ModuleScript belongs: swap it, keeping children.
	local folder = s
	s = Instance.new({lua_str(cls)})
	s.Name = folder.Name
	for _, c in folder:GetChildren() do c.Parent = s end
	folder:Destroy()
	s.Parent = node
elseif not s then
	s = Instance.new({lua_str(cls)})
	s.Name = path[#path]
	s.Parent = node
end
local src = {open_b}
{src}{close_b}
game:GetService("ScriptEditorService"):UpdateSourceAsync(s, function() return src end)
task.wait()
return "OK " .. s:GetFullName() .. " " .. checksum(norm(s.Source))
"""
    body, _ = call_with_retry("execute_luau", {"studio_id": STUDIO_ID, "datamodel_type": "Edit", "code": code})
    return body


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "check"
    entries = sorted(mapping())
    disk = {}
    for rel, path, cls in entries:
        disk[rel] = norm(open(os.path.join(SRC, rel), encoding="utf-8").read())
    live = live_checksums(entries)
    drift = [e for e in entries if e[0] not in live or live[e[0]][1] != checksum(disk[e[0]])]
    print(f"{len(entries)} files, {len(drift)} drifted/missing")
    for rel, path, cls in drift:
        print(("MISSING " if rel not in live else "DRIFT   ") + rel)
    if mode != "push":
        return
    # Push leaf modules before their parents' new requirers so a running require never sees a half tree.
    for rel, path, cls in sorted(drift, key=lambda e: -len(e[1])):
        result = push(rel, path, cls, disk[rel])
        ok = result.find("OK ") >= 0 and result.strip().endswith(str(checksum(disk[rel])))
        print(("PUSHED  " if ok else "FAILED  ") + rel + ("" if ok else "  :: " + result[:300]))
        if "not available in Play mode" in result:
            raise SystemExit("ABORT: Studio left Edit mode mid-push")
    live = live_checksums(entries)
    left = [e[0] for e in entries if e[0] not in live or live[e[0]][1] != checksum(disk[e[0]])]
    print("RECHECK: " + ("all files match" if not left else f"{len(left)} still differ: {left}"))


if __name__ == "__main__":
    main()
