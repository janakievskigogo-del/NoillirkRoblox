"""Resilient live-inspection driver for the local Roblox Studio MCP server.

The Studio bridge only advertises a place intermittently, so each call gets its
own short-lived MCP session with retries until the studio shows up.

Usage:
    python inspect_live.py <out.json> [--wait 60]
"""

import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import McpClient  # noqa: E402

STUDIO_ID = "8b8b3b85-2c7f-430c-a1b8-0e726c0ef8b8"

CALLS = [
    ("get_studio_state", {"studio_id": STUDIO_ID}),
    ("get_console_output", {"studio_id": STUDIO_ID}),
    *[
        (
            "search_game_tree",
            {
                "studio_id": STUDIO_ID,
                "datamodel_type": "Edit",
                "path": path,
                "max_depth": depth,
                "head_limit": limit,
            },
        )
        for path, depth, limit in [
            ("ReplicatedStorage", 5, 300),
            ("ServerScriptService", 5, 300),
            ("ServerStorage", 5, 300),
            ("StarterPlayer", 6, 400),
            ("StarterGui", 5, 300),
            ("Workspace", 2, 120),
        ]
    ],
]


def text_of(resp):
    result = (resp or {}).get("result") or {}
    return " ".join(c.get("text", "") for c in result.get("content", []))


def call_with_retry(tool, args, wait_s=45.0, attempts=25):
    """Open a fresh session; retry until the bridge reports a connected studio."""
    last = "never attempted"
    for i in range(attempts):
        client = McpClient()
        try:
            client.initialize()
            resp = client.request("tools/call", {"name": tool, "arguments": args}, timeout=60.0)
            body = text_of(resp)
            if "No Roblox Studio instances are connected" not in body:
                return body, i + 1
            last = "bridge up, no studio attached"
        except TimeoutError as exc:
            last = f"timeout: {exc}"
        finally:
            client.close()
        time.sleep(min(wait_s / attempts, 3.0))
    raise RuntimeError(f"{tool}: gave up after {attempts} tries ({last})")


def main():
    out_path = sys.argv[1]
    results = {}
    for tool, args in CALLS:
        key = tool if tool != "search_game_tree" else f"tree:{args['path']}"
        try:
            body, tries = call_with_retry(tool, args)
            results[key] = {"tries": tries, "text": body}
            print(f"[ok] {key} ({tries} tries, {len(body)} chars)", flush=True)
        except RuntimeError as exc:
            results[key] = {"error": str(exc)}
            print(f"[fail] {key}: {exc}", flush=True)
        os.makedirs(os.path.dirname(out_path), exist_ok=True)
        with open(out_path, "w", encoding="utf-8") as fh:
            json.dump(results, fh, indent=2)
    print(f"\nwrote {out_path}", flush=True)


if __name__ == "__main__":
    main()
