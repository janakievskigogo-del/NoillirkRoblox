# CODEX GOAL 21 — True Noillirk (Noillirk Prime) serpentine sky-swim ascent

Game title is always **Noillirk**. Never run rojo. Only touch files under `app/`. Keep `--!strict`, tabs, house
helpers (`Pixel`, `Plumage`, `Kit`, `Screen`). Smallest complete diff in these files only:
`src/client/Mascots/NoillirkPrime.luau`, `src/client/Spectacles/NoillirkPrime.luau`, and (only Prime entries)
`src/client/Mascot.luau` (`CLIMB_CENTER_SHIFT`, showcase rects), plus tests. Never revert changes you did not make.
Keep CRLF/LF line endings as each file already has them. Finish with `stylua` on changed files, `selene src`, and
lune on `tests/Royal16.spec.luau` (already fails at line 120 "Spine7 follows the full-body wave" — make it pass if
your work naturally satisfies it, otherwise update it only for the new motion) and any Prime specs; tools are
`C:/Users/Hristijan/.rokit/bin/{stylua,selene,lune}.exe`. Report changed files and verbatim results.

## Problem (live bug)
During post-answer ascents and the Shop CLIMB preview, Prime locks into a fixed hanging S (`climbRest`,
`CLIMB_BEND`/`CLIMB_BENDS`, `WAVE_AXIS`) with only a 3–7 px sideways ripple (`pose(wave, 3.2 + 3.8 * strength, ...)`),
so it looks frozen and slides stiffly sideways with the world's lateral drift.

## Target (3-panel reference: EXTEND & UNCOIL → SWIM RIGHT WAVE → SWIM LEFT WAVE)
1. **Extend & uncoil**: when the climb starts (`flight.lift` rising), smoothly blend from the idle coil into a longer,
   sleeker ascending silhouette: head + golden horns leading UP, wings sweeping out, body and glowing tail-fluke
   trailing BELOW the head (vertical/diagonal). Blend over ~0.35–0.5 s, no pop.
2. **Swim**: head and upper torso weave right → left → right → left (period ~1.4–1.8 s, scaled mildly by tier
   strength) and bank/tilt into each turn. Every spine/tail joint follows the head's lateral path with a phase lag:
   `lateral_i = A(s_i) * sin(ω t − i * phaseStep)` with amplitude growing toward the tail (clearly visible: tens of
   pixels at the tail at stage scale, not 3–7 px), so a crest visibly travels from neck to tail tip. Segments must
   keep link lengths (no stretching/gaps, no seams) — reuse the existing link-walk that preserves rest lengths.
   Wingbeats are locked to the stroke phase (downbeat as the head crosses center).
3. **Astrolabe ring** stays centered on the torso (no square-box artifacts) and **prismatic stardust wake** sheds
   along the tail path: pooled, within `Kit.mascotLimit` (240 GUI objects incl. spectacle) / `PARTICLE_LIMIT` 65.
4. **Return**: on IDLE or landing (`flight.lift` → 0) blend back smoothly to the compact hovering coil.
5. Same motion in live gameplay ascents and the Shop CLIMB preview. Reduce Motion: a static extended pose (no wave,
   no particles). Keep CLIMB size = IDLE size and the body within the Shop stage (desktop + 375px); adjust the
   Prime `CLIMB_CENTER_SHIFT` / showcase rect only if the new silhouette needs it. Don't regress the launch dash /
   ghost / kick puffs, or the 44×40 badge / shelf card / banner (static coil).
6. Add/extend a lune spec asserting: (a) in CLIMB the head's lateral offset changes sign over one period (weave),
   (b) a later spine joint lags the head in phase (travelling wave), (c) adjacent joint distances stay within 1 px
   of rest, (d) lift=0 returns to the idle coil joints.
