"""Minimal stdio MCP client for the local Roblox Studio MCP server.

The server is launched the same way Cursor/Claude launch it:
    %LOCALAPPDATA%\\Roblox\\mcp.bat  ->  StudioMCP.exe

Usage:
    python studio_mcp.py <batch.json>

batch.json:
    {
      "out": "checks/round-x/studio-state.json",   # optional
      "stderr": "checks/round-x/mcp.stderr.log",   # optional
      "calls": [
        {"tool": "list_roblox_studios", "args": {}},
        {"tool": "get_studio_state", "args": {"target": "..."}}
      ]
    }

Every result is printed as pretty JSON and, when "out" is set, written there.
"""

import json
import os
import queue
import subprocess
import sys
import threading
import time

LOCALAPPDATA = os.environ.get("LOCALAPPDATA", "")
ROBLOX_DIR = os.path.join(LOCALAPPDATA, "Roblox")
MCP_BAT = os.path.join(ROBLOX_DIR, "mcp.bat")


class McpClient:
    def __init__(self, stderr_path=None):
        self.messages = queue.Queue()
        self.stderr_path = stderr_path
        self._next_id = 0
        self._proc = subprocess.Popen(
            ["cmd.exe", "/c", MCP_BAT],
            cwd=ROBLOX_DIR,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            bufsize=0,
        )
        threading.Thread(target=self._read_stdout, daemon=True).start()
        threading.Thread(target=self._read_stderr, daemon=True).start()

    def _read_stderr(self):
        fh = None
        if self.stderr_path:
            os.makedirs(os.path.dirname(self.stderr_path), exist_ok=True)
            fh = open(self.stderr_path, "wb")
        try:
            while True:
                chunk = self._proc.stderr.readline()
                if not chunk:
                    break
                if fh:
                    fh.write(chunk)
                    fh.flush()
        finally:
            if fh:
                fh.close()

    def _read_stdout(self):
        stream = self._proc.stdout
        headers = {}
        while True:
            line = stream.readline()
            if not line:
                break
            stripped = line.strip()
            if not stripped:
                if headers.get("content-length") is not None:
                    n = int(headers["content-length"])
                    body = stream.read(n)
                    self._push(body)
                    headers = {}
                continue
            if stripped.lower().startswith(b"content-length:"):
                headers["content-length"] = stripped.split(b":", 1)[1].strip()
                continue
            if headers:
                continue
            self._push(stripped)

    def _push(self, raw):
        try:
            self.messages.put(json.loads(raw.decode("utf-8", "replace")))
        except Exception:
            pass

    def _send(self, payload):
        data = (json.dumps(payload) + "\n").encode("utf-8")
        self._proc.stdin.write(data)
        self._proc.stdin.flush()

    def request(self, method, params=None, timeout=180.0, notify=False):
        self._next_id += 1
        rid = self._next_id
        msg = {"jsonrpc": "2.0", "method": method}
        if params is not None:
            msg["params"] = params
        if not notify:
            msg["id"] = rid
        self._send(msg)
        if notify:
            return None
        deadline = time.time() + timeout
        while time.time() < deadline:
            try:
                incoming = self.messages.get(timeout=max(0.1, deadline - time.time()))
            except queue.Empty:
                break
            if incoming.get("id") == rid and ("result" in incoming or "error" in incoming):
                return incoming
            # keep unrelated notifications out of the way
        raise TimeoutError(f"no response for {method} (id={rid}) in {timeout}s")

    def initialize(self):
        res = self.request(
            "initialize",
            {
                "protocolVersion": "2025-06-18",
                "capabilities": {},
                "clientInfo": {"name": "dsh-lead-agent", "version": "1.0.0"},
            },
        )
        self.request("notifications/initialized", None, notify=True)
        return res

    def close(self):
        try:
            self._proc.stdin.close()
        except Exception:
            pass
        try:
            self._proc.terminate()
        except Exception:
            pass


def main():
    batch_path = sys.argv[1]
    with open(batch_path, "r", encoding="utf-8") as fh:
        batch = json.load(fh)

    out_path = batch.get("out")
    client = McpClient(stderr_path=batch.get("stderr"))
    results = []
    try:
        init = client.initialize()
        results.append({"step": "initialize", "response": init})
        if batch.get("list_tools"):
            results.append({"step": "tools/list", "response": client.request("tools/list", {})})

        wait = batch.get("wait_for_studio")
        if wait:
            deadline = time.time() + float(wait.get("timeout", 90))
            interval = float(wait.get("interval", 3))
            studios = []
            while time.time() < deadline:
                res = client.request(
                    "tools/call", {"name": "list_roblox_studios", "arguments": {}}, timeout=60.0
                )
                text = ""
                try:
                    text = res["result"]["content"][0]["text"]
                    studios = json.loads(text).get("studios") or []
                except Exception:
                    pass
                if studios:
                    results.append(
                        {
                            "step": "wait_for_studio",
                            "waited_s": round(float(wait.get("timeout", 90)) - max(0.0, deadline - time.time()), 1),
                            "response": res,
                        }
                    )
                    break
                time.sleep(interval)
            else:
                results.append({"step": "wait_for_studio", "error": "no studio connected before timeout"})
        for call in batch.get("calls", []):
            try:
                res = client.request(
                    "tools/call",
                    {"name": call["tool"], "arguments": call.get("args", {})},
                    timeout=call.get("timeout", 240.0),
                )
                results.append({"tool": call["tool"], "response": res})
            except Exception as exc:  # keep going, record the failure
                results.append({"tool": call["tool"], "error": f"{type(exc).__name__}: {exc}"})
    finally:
        client.close()

    text = json.dumps(results, indent=2)
    print(text)
    if out_path:
        os.makedirs(os.path.dirname(out_path), exist_ok=True)
        with open(out_path, "w", encoding="utf-8") as fh:
            fh.write(text)


if __name__ == "__main__":
    main()
