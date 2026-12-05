"""Compare local Luau files against their live Studio scripts (read-only)."""

import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(0, HERE)

from studio_mcp import McpClient  # noqa: E402
from inspect_live import call_with_retry  # noqa: E402

STUDIO_ID = "8b8b3b85-2c7f-430c-a1b8-0e726c0ef8b8"

PAIRS = [
    ("app/src/client/init.client.luau", "game.StarterPlayer.StarterPlayerScripts.Client"),
    ("app/src/client/Shop.luau", "game.StarterPlayer.StarterPlayerScripts.Client.Shop"),
    ("app/src/client/Screens/Home.luau", "game.StarterPlayer.StarterPlayerScripts.Client.Screens.Home"),
    ("app/src/client/Screens/Info.luau", "game.StarterPlayer.StarterPlayerScripts.Client.Screens.Info"),
    ("app/src/client/Screens/Multiplayer.luau", "game.StarterPlayer.StarterPlayerScripts.Client.Screens.Multiplayer"),
    ("app/src/client/Screens/Results.luau", "game.StarterPlayer.StarterPlayerScripts.Client.Screens.Results"),
    ("app/src/client/Screens/Setup.luau", "game.StarterPlayer.StarterPlayerScripts.Client.Screens.Setup"),
    ("app/src/client/Screens/Toolbar.luau", "game.StarterPlayer.StarterPlayerScripts.Client.Screens.Toolbar"),
    ("app/src/shared/Perks.luau", "game.ReplicatedStorage.Shared.Perks"),
]


def norm(text):
    lines = [ln.rstrip() for ln in text.replace("\r\n", "\n").split("\n")]
    while lines and lines[-1] == "":
        lines.pop()
    return "\n".join(lines)


def live_source(target):
    body, _ = call_with_retry(
        "script_read",
        {"studio_id": STUDIO_ID, "target_file": target, "should_read_entire_file": True},
    )
    try:
        return json.loads(body) if body.lstrip().startswith(("{", "[")) else body
    except Exception:
        return body


def main():
    rows = []
    for rel, target in PAIRS:
        disk = norm(open(os.path.join(REPO, rel), encoding="utf-8").read())
        d_hash = hashlib.sha1(disk.encode()).hexdigest()[:10]
        raw = live_source(target)
        if isinstance(raw, dict):
            live = raw.get("source") or raw.get("content") or json.dumps(raw)
        else:
            live = raw
        live_n = norm(live)
        same = live_n == disk
        rows.append(
            {
                "file": rel,
                "target": target,
                "match": same,
                "disk_lines": disk.count("\n") + 1,
                "live_lines": live_n.count("\n") + 1,
                "disk_sha": d_hash,
                "live_sha": hashlib.sha1(live_n.encode()).hexdigest()[:10],
            }
        )
        print(f"{'SAME' if same else 'DRIFT'}  {rel}  ({rows[-1]['disk_lines']} vs {rows[-1]['live_lines']} lines)")
    with open(os.path.join(HERE, "drift.json"), "w", encoding="utf-8") as fh:
        json.dump(rows, fh, indent=2)


if __name__ == "__main__":
    main()
