# Codex goal 4: Phase 1B — inventory button cleanup, 450+ kid-friendly prompts, natural-phrase matcher

Work only inside `app/`. Rules from `CLAUDE.md`, `docs/CODEX_GOAL.md` and `docs/CODEX_GOAL_3.md` still apply:
Noillirk + Sky Coins branding (no `DIG DEEP`, `Krillion`, `Crowdict`, `Norical`), `--!strict`, safe area via
`GuiService:GetGuiInset()`, 44x44 px targets, answers only in `ServerStorage.Prompts`, keep the world, mascots,
6-tier ladder, Shop, `ProcessReceipt`, DataService intact. **Never run `rojo serve` or `rojo build`.**
The working tree has uncommitted Phase 1 work: build on it, do not revert it.

You run as ONE of two tasks; do only the task named in your prompt.

## Task A (matcher, server logic)
Files: `src/shared/FuzzyMatcher.luau`, `src/server/RoundService.luau` (only the submit path), `tests/FuzzyMatcher.spec.luau`.
Board format stays `"Answer/alias/alias phrase:share|..."` (aliases may be multi-word phrases).
1. Normalisation: lowercase, strip accents/punctuation, expand contractions (`didn't`/`didnt` -> `did not`,
   `can't` -> `can not`, `won't` -> `will not`, `'s` dropped), drop filler/stop words (because, he, she, they,
   it, was, is, are, the, a, an, to, my, his, her, their, that, you, when, i, im, like, just, um, so, really,
   probably, maybe), light stemming (`playing/plays/played -> play`, plural `s`/`es`/`ies`).
2. Global shorthand dictionary in FuzzyMatcher (token-level, applied to input and board): ps/ps4/ps5 ->
   playstation, pc -> computer, mc -> minecraft, gta -> grand theft auto, yt -> youtube, tt -> tiktok,
   cr7 -> cristiano ronaldo, mcd/mcds/maccas -> mcdonalds, kfc -> kentucky fried chicken, bball -> basketball,
   phone/cell/cellphone -> smartphone, tv -> television, xbox one/series -> xbox, fn -> fortnite, ig -> instagram,
   nba/nfl kept as-is. Expansion must also work the other way (board "PlayStation" matches input "ps5").
3. Concept matching: negation family (`did not`, `never`, `forgot`, `no`, `forget`) is one concept token
   `NEG`; so `because he didn't charge it`, `didnt charge`, `forgot his charger` all reduce to {NEG, charge}
   and match board answer `Forgot to charge` ({NEG, charge}). Stem `charger -> charge`. Match when the board
   answer's core tokens are all present in the input (input may contain extra words) or vice versa for
   single-token answers, preferring the best-ranked full match; keep Levenshtein typo tolerance per token
   (distance 1 for length 4-7, 2 for 8+), keep existing alias/partial-name behaviour.
4. Gibberish rejection: inputs with no token matching any answer (after all steps) return nil. Never match on
   stop words alone. Very short inputs (1-2 chars) only match exact aliases/shorthands.
5. Bounce-back already exists in RoundService: keep it zero-penalty (turn stays active, no balloon loss, no
   timer reset) and make sure the client shows `Not recognized - bounce back and try another answer!` in red
   directly above the input box, shakes the input, keeps focus. Check `src/client/Screens/Round.luau` does
   this; fix only that path if not.
6. Tests: add cases for every shorthand above, `because he didn't charge it` / `didnt charge` /
   `never plugged it in` / `forgot his charger` -> `Forgot to charge` (board with alias `plug in`),
   `playing soccer` / `play football` -> `Soccer`/`Football`, typos (`pizzza`, `basill`), and gibberish
   (`asdfgh`, `qwerty`, `the`, `because`) -> nil. Keep all existing cases passing.
7. Keep matching O(answers x tokens) per submit; no per-submit table churn beyond small token lists.

## Task B (UI cleanup + prompt bank)
1. `src/client/Screens/Home.luau` (+ `Toolbar.luau` if needed): remove the `Wardrobe` toolbar control next to
   `?` and any skin/change/"Your mascot" button under or next to the mascot. Top-right bar = gold `SHOP`,
   `Sky Coins` pill, then exactly 3 icon buttons: audio mute, settings gear, `?` how to play (each >= 44x44).
   Left rail `INVENTORY / YOUR SKINS` is the only entry to the inventory/mascots/skins view. Remove now-dead code.
2. Prompt bank to >= 450 prompts, all clear for ages 8-16 and casual players (short, concrete, no obscure
   adult trivia, no alcohol/gambling/violence/dating, no current politics). Audit every existing prompt and
   rewrite or replace unclear ones. Categories (update `src/shared/Topics.luau`, `Prompts/init.luau`, the Setup
   topic pills and Home topic pills; keep labels short): `Classic`, `Roblox`, `Gaming`, `Minecraft`,
   `GenZ` (label `Gen-Z / TikTok`), `Animals`, `FoodDrink`, `School` (label `School & Life`),
   `MoviesCartoons` (label `Movies & Cartoons`), `Football`, `NFL`, `Music`, `Sports`, `Superheroes`,
   plus keep `ScienceNature` and `Geography`. Split `RobloxGaming` into `Roblox` and `Gaming`; rename
   `FilmTV` to `MoviesCartoons`. Minimum 25 prompts per category, 10-15 ranked answers each with shares
   summing to ~100, most common first, and generous aliases (plurals, nicknames, common misspellings,
   kid phrasings as multi-word aliases, e.g. `Forgot to charge/plug in/dead battery`). Include the prompt
   `Why is someone's phone at 1%?` in `School`. Do not rely on the global shorthand dictionary for spelled-out
   forms: list the full name as the answer (e.g. `PlayStation`).
3. `tests/Prompts.spec.luau`: assert >= 450 prompts, >= 25 per category, 10-15 answers each, no duplicate
   prompt text, no banned brand strings.

## Gates (both tasks)
```
stylua src tests
selene src
lune run tests/FuzzyMatcher.spec
lune run tests/Scoring.spec
lune run tests/Prompts.spec
```
Plus a case-insensitive search for `dig deep|krillion|crowdict|norical` in `src tests` returns 0 hits.
Append a short section to `docs/STATUS.md`. Do not run any rojo command.
