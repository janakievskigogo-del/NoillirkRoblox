"""Line-diff live Studio scripts against local files (writes a report)."""

import difflib
import re
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(0, HERE)

from inspect_live import call_with_retry  # noqa: E402

STUDIO_ID = "8b8b3b85-2c7f-430c-a1b8-0e726c0ef8b8"
REPO = os.path.dirname(os.path.dirname(HERE))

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


LINE_NO = re.compile("^\\s*\\d+\u2192")


def lines(text):
    text = text.replace("\r\n", "\n")
    # script_read returns "  12\u2192code" style line numbering; drop it.
    text = "\n".join(LINE_NO.sub("", ln) for ln in text.split("\n"))
    out = [ln.rstrip() for ln in text.split("\n")]
    while out and out[-1] == "":
        out.pop()
    return out


def main():
    report = []
    for rel, target in PAIRS:
        body, _ = call_with_retry(
            "script_read",
            {"studio_id": STUDIO_ID, "target_file": target, "should_read_entire_file": True},
        )
        disk = lines(open(os.path.join(REPO, rel), encoding="utf-8").read())
        live = lines(body)
        diff = [
            d
            for d in difflib.unified_diff(disk, live, fromfile="disk", tofile="live", lineterm="", n=1)
            if d.startswith(("+", "-", "@"))
        ]
        report.append(
            {
                "file": rel,
                "target": target,
                "head": body[:80],
                "tail": body[-60:],
                "disk_lines": len(disk),
                "live_lines": len(live),
                "diff_count": len(diff),
                "diff": diff[:40],
            }
        )
        print(f"{rel}: disk={len(disk)} live={len(live)} diff_lines={len(diff)}", flush=True)
    with open(os.path.join(HERE, "drift-report.json"), "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=2, ensure_ascii=False)


if __name__ == "__main__":
    main()
