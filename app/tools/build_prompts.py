# Builds src/shared/Prompts/<Pack>.luau from tools/prompt_spec/*.tsv plus the current pack files.
# Spec lines (tab separated):
#   K  <pack code>  <existing prompt text>  <new text or empty>  <extra answers a|b/alias|...>
#   N  <pack code>  <prompt text>           <empty>              <ranked answers a|b/alias|...>
# Answers on N lines get shares from their rank; extra answers on K lines get share 1. Boards over 100
# are trimmed from the top answer. tools/sync_prompts.luau mirrors this exactly for the Studio sync.
import glob
import os
import re
import sys

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACKS = {
    "G": "GenZAndTikTokMemes",
    "B": "BrainrotAndViralInternet",
    "R": "Roblox",
    "M": "GamingAndMinecraft",
    "F": "FunnyAndImaginative",
    "S": "SchoolAndEverydayLife",
    "D": "FoodAndSnacks",
    "A": "AnimalsAndNature",
    "V": "MoviesCartoonsAndAnime",
    "H": "Superheroes",
    "P": "SportsAndFootball",
    "U": "MusicAndPopCulture",
}


BASE = "93ab0f1"  # Phase 1B bank; Studio held exactly these boards before this build.


def old_rows():
    import subprocess

    rows = {}
    pattern = re.compile(r'\{\s*"([^"]*)",\s*"([^"]*)",?\s*\}')
    listing = subprocess.run(
        ["git", "-C", APP, "ls-tree", "--name-only", BASE, "src/shared/Prompts/"],
        capture_output=True, text=True, check=True,
    ).stdout.split()
    for path in listing:
        if path.endswith(".luau") and not path.endswith("init.luau"):
            source = subprocess.run(
                ["git", "-C", APP, "show", f"{BASE}:app/{path}" if not path.startswith("app/") else f"{BASE}:{path}"],
                capture_output=True, text=True, encoding="utf-8", check=True,
            ).stdout
            for text, board in pattern.findall(source):
                rows[text] = board
    return rows


def ranked(names):
    weights = [600 // (i + 1) for i in range(1, len(names) + 1)]
    total = sum(weights)
    return [f"{name}:{max(1, 100 * w // total)}" for name, w in zip(names, weights)]


def trim(entries):
    # Take the excess one point at a time from the last of the largest shares, so order is kept.
    names = [e.rpartition(":")[0] for e in entries]
    shares = [int(e.rpartition(":")[2]) for e in entries]
    while sum(shares) > 100:
        top = max(shares)
        j = max(i for i, s in enumerate(shares) if s == top)
        shares[j] -= 1
    return [f"{n}:{s}" for n, s in zip(names, shares)]


def build(spec_lines, rows):
    packs = {code: [] for code in PACKS}
    for line in spec_lines:
        kind, code, text, new_text, answers = line.split("\t")
        extra = [a.strip() for a in answers.split("|") if a.strip()]
        if kind == "K":
            entries = rows[text].split("|") + [f"{a}:1" for a in extra]
            text = new_text or text
        else:
            entries = ranked(extra)
        packs[code].append((text, "|".join(trim(entries))))
    return packs


def render(rows):
    body = "".join(f'\t{{\n\t\t"{t}",\n\t\t"{b}",\n\t}},\n' for t, b in rows)
    return "--!strict\nreturn {\n" + body + "}\n"


def spec_lines():
    lines = []
    for path in sorted(glob.glob(os.path.join(APP, "tools", "prompt_spec", "*.tsv"))):
        for line in open(path, encoding="utf-8"):
            line = line.rstrip("\n")
            if line.strip() and not line.startswith("#"):
                lines.append(line)
    return lines


if __name__ == "__main__":
    packs = build(spec_lines(), old_rows())
    problems = 0
    seen = set()
    for code, rows in packs.items():
        for text, board in rows:
            n = board.count("|") + 1
            if text.lower() in seen or not 18 <= n <= 30 or '"' in text + board:
                print("PROBLEM", PACKS[code], n, text)
                problems += 1
            seen.add(text.lower())
        print(PACKS[code], len(rows))
    print("TOTAL", sum(len(r) for r in packs.values()), "problems", problems)
    if "--write" in sys.argv and problems == 0:
        folder = os.path.join(APP, "src", "shared", "Prompts")
        for path in glob.glob(os.path.join(folder, "*.luau")):
            if os.path.basename(path) != "init.luau":
                os.remove(path)
        for code, rows in packs.items():
            open(os.path.join(folder, PACKS[code] + ".luau"), "w", encoding="utf-8", newline="\n").write(render(rows))
        print("written")
