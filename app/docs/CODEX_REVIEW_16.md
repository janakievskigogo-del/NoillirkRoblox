# CODEX REVIEW 16 — read-only review of Goal 16

Spec: `docs/CODEX_GOAL_16.md`. Diff vs Studio: `docs/CODEX_DIFF_16.patch`. Boss offline render of the IDLE rigs:
`docs/ref16_9_boss_preview.png` (left Prime, right Astral). Do NOT edit source. Write findings ONLY to
`docs/CODEX_FIX_16.md`, ranked, each with `file:line`, concrete failure, minimal fix.

Boss finding to confirm and specify the fix for (top priority):
- **Astral Sovereign anatomy still fails A4.** The render shows a horizontal purple sausage torso with a magenta
  belly stripe, only ONE gold front talon visible, stubby back legs barely below the belly, a pink chest blob, and the
  wing sitting mid-back as a separate dark block. Target ref16_8: deep eagle chest that tapers into a lean waist,
  rounded muscular lion haunch, TWO visible front eagle legs (near + far, far darker) with gold talons, TWO lion back
  legs with bent hock and paws (near + far), legs ~40% of total body height so the body stands clearly off the ground,
  folded wing overlapping the back/shoulder, tail curving up with a tuft. Specify exact silhouette changes.

Also check: Roblox runtime errors (nil, ColorSequence > 20 keys, bad properties), Prime wing seam/shoulder anchoring
in CLIMB flap, whole-body slither covering head→tail, tail never clipped by `showcaseBounds` / Shop stage / 44×40 badge,
curling cloud-wave pooling + respawn timing + no slabs + dark sky, Astral nebula transparency (world visible) and
<= 12 stars, budgets (240 / 90 / 65), leaks on Shop close / mascot switch.
