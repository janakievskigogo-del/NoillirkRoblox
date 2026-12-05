"""Push app/src/client/init.client.luau to Studio with `task.wait(1e9)` parked before line N (N=0 restores)."""
import sys
sys.path.insert(0, "."); sys.path.insert(0, "..") ; sys.path.insert(0, "../round-1")
import sync_studio as s
n = int(sys.argv[1])
src = s.norm(open("../../app/src/client/init.client.luau", encoding="utf-8").read())
lines = src.split("\n")
if n > 0:
    lines.insert(n - 1, "task.wait(1e9) -- BISECT PARK")
print(s.push("client/init.client.luau", ["StarterPlayer", "StarterPlayerScripts", "Client"], "LocalScript", "\n".join(lines))[:120])
