# Noillirk prompt bank: research and design notes (December 2026)

The survey bank behind every Noillirk round: 360 original prompts, 40 in each of 9 topics, each with
35-40 ranked answers, 8-12 kid-typed spellings per answer and a list of valid answers that missed the
board. This note records why the bank is shaped the way it is, what 2025-2026 culture it draws on, and
how to change it safely.

## 1. What keeps kids coming back to a guess-the-crowd game

There is little published research on survey games like Family Feud or on Roblox trivia games
specifically. The nearest evidence is about Wordle, Candy Crush and Roblox word games. Each point below
pairs that evidence with how Noillirk applies it. The "How Noillirk uses it" parts are design
reasoning, not research findings.

| Evidence | How Noillirk uses it |
| --- | --- |
| Unpredictable rewards keep people playing (Psychology Today on Candy Crush; MIT "Ask an Engineer"). | A seven-step tier ladder (Grounded 4 up to Sky High 100) plus a rare **True Noillirk** (200 pts) only on a consensus board's #1. The player never knows in advance which tier a guess will land on. |
| Puzzles feel good because they are a challenge to overcome, and even a loss gives closure when the answer is revealed (Big Think, Discover and Science Friday on Wordle). | Every round ends with the full board revealed, so a miss still teaches the crowd's answer and makes the next guess feel winnable. |
| Short, "bite-sized" sessions and easy sharing drive Wordle's spread (NBC Bay Area; Science Friday). | One question per round, a 7-prompt run, and results that are easy to compare in a lobby. |
| Roblox's most-played word games are fast, social and avatar-based, with escalating pressure (Word Bomb's speeding bomb, Type or Die's rising lava). | Timed rounds in a shared lobby, with your avatar's altitude as the visible score. |
| Kids talk about what is happening *right now* (Gen Alpha slang lists, Roblox charts, TikTok trend reports). | Every topic is written from 2025-2026 references, not evergreen filler (section 4). |

Other choices that follow from this:

- **Typing should never feel unfair.** Answers accept many spellings, plurals, typos, emoji, number words and
  natural phrasing ("i would stretch" → *Stretch*). A guess the game cannot read bounces back with
  no penalty, so a fumble costs time, not points.
- **A right answer is never "wrong".** A valid answer that missed the board still confirms, off the
  board, at **Kite (16 pts)**.
- **The game stays fresh.** Memory across runs means a player does not see a repeat until a topic is used
  up (section 3).

## 2. Board shapes

Every topic has **8 Universal Consensus** boards (20%) and **32 Competitive Spread** boards (80%). Shares
are in tenths of a percent and sum to exactly 100.0 on every board. The tier for each rank comes from
`Scoring.tier`: #1, #2-4, #5-9, then the rest split evenly into thirds.

| Ranks (36 answers) | Tier | Consensus share | Competitive share |
| --- | --- | --- | --- |
| #1 | True Noillirk (consensus) / Sky High | 60-70% | 16-24% |
| #2-4 | Jet Stream (64) | 3-6% | 7-12% |
| #5-9 | Cloud Nine (32) | 1-2.5% | 3-6% |
| #10-18 | Kite (16) | 0.2-0.8% each | 1.2-2.5% |
| #19-27 | Treetop (8) | 0.2-0.8% each | 0.6-1.1% |
| #28-36 | Grounded (4) | 0.2-0.8% each | 0.2-0.5% |

On a consensus board, ranks 10 and below together hold 12-15%.

## 3. Matching and memory

- **Aliases.** Each answer carries 4-5 hand-written aliases plus generated kid-typo variants, 8-12 in
  total. No spelling belongs to two answers on the same board.
- **The matcher** (`FuzzyMatcher`) tries, in order: an exact normalized form, a subset of the answer's
  words, 1-2 typos (scaled to word length), whole-phrase cover ("playing soccer" → *Soccer*), and
  intents ("destroy the earth" → *World domination*). It also reads number words as digits ("six seven"
  → *6 7*) and emoji as their names (💀 → *Skull*).
- **Off-board answers.** These are the prompt's own extras plus, for `in:` rules, a lexicon pool. The
  best match wins across the board and the extras, and ties go to the board. So an exact valid answer is
  never swallowed by a merely similar board answer: *Spider-Woman* does not become *Spider-Man*,
  *Stumble Guys* does not become *Tumblr*. Extras that were just another spelling of a board answer
  were removed in December 2026 (749 of them: *Polar bear* → *Bear*, *Kung Fu Panda 2* → *Kung Fu
  Panda*, *Princess Moana* → *Moana*). Those guesses now land on the board answer.
- **Speed.** An exact hit returns at once. Typo checks only compute cells near the diagonal, and plain
  ASCII text skips the emoji/accent pass, so a wrong guess costs well under a millisecond against a full
  board.
- **Anti-repeat (`PromptDeck` + each profile's `recentPrompts`, 400 ids).** A deck deals prompts nobody
  at the table has played yet. In a lobby, everyone's histories are merged. Once a topic is used up, it
  replays the least recently played quarter. Two rounds in a row never share a #1 answer when another
  choice exists. In practice:
  - one topic gives about 5 fully fresh 7-prompt runs (40 prompts) before replays start;
  - **All Topics** gives about 51 fresh runs (360 prompts).

## 4. Culture references used (2025-2026)

- **TikTok / Gen Z and Brainrot:**
  - Slang: 6-7, aura, mog, crash out, cooked, delulu and "-maxxing" (Mental Floss; Gabb).
  - 2026 words of the year: Oxford "slopaganda", Cambridge "human", Collins "mogging", Dictionary.com
    "maxxing" (TIME).
  - Italian brainrot characters (Tung Tung Tung Sahur, Tralalero Tralala, Bombardiro Crocodilo,
    Ballerina Cappuccina and others; The Tab, Good Morning America) and *Steal a Brainrot* characters.
  - Know Your Meme's monthly meme reviews.
- **Roblox:**
  - December 2026 charts: Anime Pixel Legends, Steal An Egg, Adopt Me!, RIVALS, Blox Fruits,
    Brookhaven, 99 Nights in the Forest, Murder Mystery 2, Grow a Garden, Steal a Brainrot (RoStats;
    GEEIQ; Bloxism).
  - Roblox chat slang guides for parents.
- **Gaming & Streamers:**
  - GTA VI launched November 19, 2026, with about $3.8B in first-day sales (Forbes; Deadline).
  - Circana's best-seller lists.
  - Top streamers: Kai Cenat, IShowSpeed, Jynxzi, CaseOh, TheBurntPeanut (Streams Charts; The Loadout).
- **Everyday & School:** Gen Alpha obsessions (Pokémon cards, Labubu, skincare; Bloomberg) and
  back-to-school trends.
- **Food & Snacks:** 2026 viral TikTok food trends (Canadian Grocer; Glimpse; Chowhound).
- **Animals:** 2026's viral animals, including Punch the monkey and Jimothy (Wikipedia; Yahoo). Punch
  died on December 11, 2026, so no prompt jokes about him.
- **Movies & Cartoons:**
  - 2026 worldwide box office: *Spider-Man: Brand New Day*, *Toy Story 5*, *The Super Mario Galaxy
    Movie*, *Zootopia 2*, *Hoppers* and *Elio* (The Numbers).
  - *Avengers: Doomsday* opens December 18, 2026.
  - *KPop Demon Hunters*; its sequel was confirmed (Variety).
  - Most-watched Netflix animation (What's on Netflix).
- **Sports:**
  - Seattle beat New England 29-13 in Super Bowl LX (The Hollywood Reporter).
  - The Knicks won the 2026 NBA title; Carolina won the Stanley Cup (NHL.com).
  - Milwaukee won its first World Series, 4-1 over Tampa Bay (ABC13; Flashscore).
  - Spain beat Argentina 1-0 in extra time in the World Cup final, Ferran Torres scoring (MPR News).
  - Lamine Yamal missed the Ballon d'Or but won a third Young Player award (Daily Sabah).
  - Also referenced: the Milan-Cortina 2026 Winter Olympics (ski mountaineering's debut) and Bad Bunny's
    Super Bowl LX halftime show.

## 5. Safety (Roblox ToS, ages 8-18)

- **Builder scan.** `build.js` rejects any question, answer, alias, extra or lexicon entry that contains
  a banned word or phrase. The list covers profanity, sexual or dating terms, alcohol and drugs (so
  *root beer* is out), self-harm, slurs, hate, politics and current conflicts, gambling, and the retired
  game names. The scan also catches banned substrings hidden across words ("finish it", "Sushi Tycoon").
  `tests/Prompts.spec.luau` repeats the scan on the generated packs.
- **People are chosen for kids.** People known mainly for scandals or adult content are left out. Sports
  boards skip wrestlers and athletes tied to abuse or violence cases, plus retired team names and
  nicknames (no *Redskins*, *Indians*, *Bills Mafia*). No kiss cam, no beer, no gambling odds, no
  "suicide" drills (*Line drills* instead).
- **Unrevealed boards stay on the server.** The bank lives in ServerStorage; clients only see the
  revealed board.

## 6. Changing the bank

1. Edit the chunk files in `tools/prompt_bank/<Topic>.N.txt`. Each board looks like:
   - `@id U|C [rule]`
   - the question line
   - one `Text; alias; alias` line per answer, in rank order
   - one `+ extra/alias; extra` line of valid off-board answers

   Rules are `free`, `in:<pool>`, `is:<pool>` or `starts:<letters>`. Pools live in `pools.txt`.
2. `node build.js --only <Topic>` validates one topic. A plain `node build.js` adds the bank-wide
   near-duplicate title and recycled-board checks. `node build.js --write` emits
   `src/shared/Prompts/<Topic>.luau` and `Pools.luau`. Never hand-edit those generated files.
3. `lune run tests/Prompts.spec` (about 30 s) verifies:
   - all 360 boards;
   - every answer text and one alias per answer;
   - every extra and lexicon entry;
   - gibberish on every board;
   - the matcher edge cases above;
   - deck memory across runs and lobbies.

   `lune run tests/FuzzyMatcher.spec` covers the matcher itself.
4. Watch for these gotchas:
   - An extra must be a *different* answer. If it is just another way to say a board answer, make it an
     alias instead, or the exact extra will score off the board.
   - A line starting with `+` is the extras line.
   - `normalize` strips one leading "a/an/the", so "A button" reads as "button".
   - Draft notes containing `?` or `(` must not stay in chunk files.

## Sources

Engagement and game design
- Psychology Today, "Why are the Candy Crushes of the world dominating our lives?" https://www.psychologytoday.com/us/blog/behind-online-behavior/201508/why-are-the-candy-crushes-the-world-dominating-our-lives
- Big Think, Wordle psychology. https://bigthink.com/high-culture/wordle-psychology-addictive/
- Discover Magazine, "Can't stop playing Wordle? Science might be able to explain why." https://www.discovermagazine.com/cant-stop-playing-wordle-science-might-be-able-to-explain-why-43319
- Science Friday, "This is Your Brain on Wordle." https://sciencefriday.com/?p=64735
- NBC Bay Area, "Bite-sized fun: the psychology behind your sudden Wordle obsession." https://www.nbcbayarea.com/news/business/money-report/bite-sized-fun-the-psychology-behind-your-sudden-wordle-obsession/2812750/?amp=1
- MIT Engineering, "How do people become addicted to online games?" https://engineering.mit.edu/ask-an-engineer/how-do-people-become-addicted-to-online-games-and-social-networking-sites
- Word Bomb on Roblox. https://www.roblox.com/games/2653064683/Word-Bomb

Roblox
- RoStats, Top Roblox Games December 2026. https://rostats.io/charts/2026-12
- GEEIQ, Top Roblox games December 2026. https://geeiq.com/resources/blog/top-roblox-games
- Bloxism, Most Played Roblox Games. https://bloxism.com/charts/most-played
- Steal a Brainrot (Wikipedia). https://en.wikipedia.org/wiki/Steal_a_Brainrot
- AirDroid, Roblox slang for parents. https://www.airdroid.com/teen-slang/roblox-chat-words-for-parents/

TikTok, slang and memes
- Mental Floss, Top Gen Alpha slang of 2026. https://www.mentalfloss.com/language/slang/top-gen-alpha-slang-2026
- Gabb, Gen Z slang 2026. https://gabb.com/blog/teen-slang/
- TIME, 2026's Words of the Year. https://time.com/article/2026/11/19/2026-words-of-the-year-dictionary-collins-cambridge-oxford-merriam/
- Know Your Meme, Meme Review. https://knowyourmeme.com/editorials/meme-review
- The Tab, Italian brainrot list. https://thetab.com/2025/04/24/here-is-the-full-list-from-the-bizzare-italian-brainrot-trend-thats-everywhere
- Good Morning America, Italian brainrot explainer for parents. https://www.goodmorningamerica.com/family/story/what-parents-should-know-about-the-viral-italian-brainrot-trend-taking-over-kids-screens-121751636

Gaming and streamers
- Forbes, GTA 6 first-day sales. https://www.forbes.com/sites/antoniopequenoiv/2026/11/20/gta-6-raked-in-38-billion-sales-on-first-day-the-largest-entertainment-launch-ever/
- Circana, Best-selling video games. https://www.circana.com/post/top-10-video-games
- Streams Charts, Top Twitch streamers Q1 2026. https://streamscharts.com/news/top-twitch-streamers-live-viewership-q1-2026
- The Loadout, Biggest Twitch streamers. https://theloadout.com/streamers/biggest-streamers

School, food and animals
- Bloomberg, Gen Alpha's obsessions. https://www.bloomberg.com/features/2026-gen-alpha-rooms-obsessions/
- Canadian Grocer, Most viral TikTok food trends of 2026. https://canadiangrocer.com/most-viral-tiktok-food-trends-2026-so-far
- Punch (monkey), Wikipedia. https://en.wikipedia.org/wiki/Punch_(monkey)
- Jimothy, Wikipedia. https://en.wikipedia.org/wiki/Jimothy

Movies and TV
- The Numbers, 2026 worldwide box office. https://www.the-numbers.com/box-office-records/worldwide/all-movies/cumulative/released-in-2026
- What's on Netflix, Most-watched animated series of 2026. https://www.whats-on-netflix.com/what-to-watch/most-watched-animated-tv-series-on-netflix-in-2026-so-far/
- Variety, KPop Demon Hunters 2 confirmed. https://variety.com/2026/film/news/kpop-demon-hunters-2-confirmed-netflix-sony-1236686126/

Sports
- The Hollywood Reporter, Super Bowl LX winner. https://www.hollywoodreporter.com/news/general-news/super-bowl-2026-winner-team-1236500094/
- 2026 NBA Finals (Wikipedia). https://en.wikipedia.org/wiki/2026_NBA_Finals
- NHL.com, Hurricanes win the 2026 Stanley Cup. https://www.nhl.com/news/carolina-hurricanes-win-2026-stanley-cup-final
- ABC13, Brewers win the World Series. https://abc13.com/post/milwaukee-brewers-win-1st-world-series-title-franchise-history-beating-tampa-bay-rays/19988093/
- MPR News, Spain wins the World Cup final. https://www.mprnews.org/story/2026/07/19/spain-wins-world-cup-final-against-argentina-ferran-torres-goal
- Daily Sabah, Yamal and the 2026 Ballon d'Or. https://www.dailysabah.com/sports/football/yamal-misses-ballon-dor-but-bags-3rd-straight-young-talent-award/amp
