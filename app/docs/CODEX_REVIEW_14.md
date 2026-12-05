# CODEX REVIEW 14 — read-only adversarial review of Goal 14

Read `docs/CODEX_GOAL_14.md` (the spec) and `docs/CODEX_DIFF_14.patch` (the diff vs the Studio baseline; PromptFrame
and two Banner lines in it are an older already-synced change, ignore them). Read the changed source files as needed.
Do NOT edit any file. Write findings to `docs/CODEX_FIX_14.md` ONLY (that one file may be created), ranked by
severity, each with `file:line`, concrete failure, and the minimal fix.

Look for:
1. Runtime errors in Roblox (not just lune): nil indexing, `ColorSequence` > 20 keypoints, `NumberSequence` misuse,
   strict-type casts hiding nil, `Destroying`/connection leaks, Heartbeat loops not disconnected, modules required
   by a path that does not exist in the Studio tree (`StarterPlayerScripts.Client`, `ReplicatedStorage.Shared`).
2. Home Coming soon overlay: does a click anywhere close it (incl. on the card; `Active` frames swallowing input);
   ZIndex vs other overlays / topbar; does it still open when Home is hidden; 375px layout of 3 pills (>=44px).
3. Removing RANKED from Multiplayer: leftover references (`Multiplayer.ranked`, `context.queue`, `findMatch`),
   server still sending `Ranked` "queue" events to a client that no longer listens (harmless?), Results screen for
   a ranked match still reachable without crashing.
4. Cloud sea: any remaining circles (`UICorner` scale 0.5) anywhere in the Prime takeover or `Kit.cloudWave`;
   wave timing math; budget.
5. Wings: `Feathers.paintWing` per-pixel shading correctness, frame counts vs `Kit.mascotLimit` 240 for every
   winged mascot, mirrored side (`side = -1`) colour order, Bone Dragon unchanged.
6. Phoenix vs spec C1 — the Boss's preview shows the 7 tail plumes as short crossed tufts beside the talons instead
   of 7 long wavy ribbon flames fanning DOWNWARD below the body (reference: tail length ~1.1–1.3× body height,
   plumes fanning out from the rump like the ref image, outer ones curling outward). Specify the exact fix.
7. Albatross vs C2 (rename everywhere incl. banners/shop text, downstroke direction, wind ribbons anchored to the
   wing-outer parts).
