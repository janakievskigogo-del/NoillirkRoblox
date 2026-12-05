"""Read-only Luau probe: locate which live instances point at the failing asset."""

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(0, HERE)

from inspect_live import call_with_retry  # noqa: E402

STUDIO_ID = "8b8b3b85-2c7f-430c-a1b8-0e726c0ef8b8"

CODE = r'''
local found = {}
local function check(inst)
    for _, prop in ipairs({"Texture", "Decal", "SoundId", "Image", "MeshId", "MeshContent"}) do
        local ok, val = pcall(function() return inst[prop] end)
        if ok and typeof(val) == "string" and string.find(val, "203785492", 1, true) then
            table.insert(found, inst:GetFullName() .. " ." .. prop .. " = " .. val)
        end
    end
end
for _, inst in ipairs(game:GetDescendants()) do
    if inst:IsA("Decal") or inst:IsA("Texture") or inst:IsA("Sound") or inst:IsA("ImageLabel")
        or inst:IsA("ImageButton") or inst:IsA("MeshPart") or inst:IsA("SurfaceAppearance") then
        check(inst)
    end
end
local gui = 0
for _, inst in ipairs(game:GetDescendants()) do
    if inst:IsA("ScreenGui") then gui = gui + 1 end
end
local rootName = game.Name
local ws = #workspace:GetChildren()
return string.format("place=%s | ScreenGuiCount=%d | workspaceChildren=%d | assetHits=%d :: %s",
    rootName, gui, ws, #found, table.concat(found, " ;; "))
'''


def main():
    body, tries = call_with_retry(
        "execute_luau", {"studio_id": STUDIO_ID, "datamodel_type": "Edit", "code": CODE}
    )
    with open(os.path.join(HERE, "probe-result.txt"), "w", encoding="utf-8") as fh:
        fh.write(body)
    print(f"tries={tries} chars={len(body)}")


if __name__ == "__main__":
    main()
