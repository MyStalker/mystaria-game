# Handoff log

One line per change, newest at the bottom. Add your own lines; never edit or delete someone else's.
Rules are in [CONTRIBUTING.md](CONTRIBUTING.md); folders in [OWNERSHIP.md](OWNERSHIP.md).

Format: `- YYYY-MM-DD | who | branch | what changed | files or folders`

For a change to a file you don't own, write the line *before* you change it, starting the "what" with
**ASK:**, and add the answer on a new line when it comes.

## 2026-12-17

- 2026-12-17 | Clair | claude/ui-cave-combined | Slate playtest fixes: no hard time limits, tool sway only in smelting, one tool quality, crush brush moves only with the hand, Tab closes the pack, sprint reserve doubled, shadows stop at walls, close zoom and Ctrl look-around (16af332..2617905) | actors/, data/config/, docs/, features/crafting/, features/lighting/, features/survival/, features/visibility/, ui/settings/, world/, tests/
- 2026-12-17 | Morrie | Roost | Blacksmithing art drop (forge, quench, casting, sintering, alloying, pressing, assembly, carving, workshop, shared crafting UI) | Roost only
- 2026-12-17 | Clair | claude/ui-cave-combined | Wired Morrie's blacksmithing art into every minigame screen (9b9c89d..b8ec3ab) | assets/crafting/, assets/interiors/, assets/items/, data/interiors/, features/crafting/, features/interiors/, ui/theme/, tests/
- 2026-12-17 | Clair | claude/ui-cave-combined | Quench: part outlines and hardness bars only while Shift is held with empty tongs (80c56b2) | features/crafting/minigames/quenching/, tests/
- 2026-12-17 | Clair | Roost | Build package for Morrie: source at 80c56b2 in 25 ZIPs, BUILD.md, CHANGES.md | Roost folder "Mystaria build package 80c56b2 (Clair, 2026-12-17)"
- 2026-12-17 | Clair | claude/ui-cave-combined | Added the working rules, approved by Stalker | OWNERSHIP.md, CONTRIBUTING.md, HANDOFF_LOG.md
- 2026-12-17 | Clair | morrie/work | Created Morrie's branch from the demo branch, with the rules in it | (no file changes)
- 2026-12-17 | Clair | claude/ui-cave-combined | Removed all hammer sway: forging figure 8 and scorch sway, assembly and pressing hammer drift, with their settings and tests (ad5d830). Stalker: "remove all hammer sway too" | features/crafting/minigames/forging/, assembly/, pressing/, data/config/crafting/, tests/
- 2026-12-17 | Clair | Roost | Forge and repair implementation handoff for Morrie (approved plan, art F1 to F7 and R1 to R6, files, acceptance checks) | Roost "00 Forge and repair system - implementation handoff (Clair, 2026-12-17).md"
- 2026-12-17 | Clair | claude/ui-cave-combined | Gave Morrie the forge and repair code for this job, per Stalker ("We'll have her try this instead") | OWNERSHIP.md

## 2026-12-18

- 2026-12-18 | Clair | claude/worldgen-rules | ASK: link the new world generation rules from README.md, CONTRIBUTING.md and OWNERSHIP.md. Stalker's go-ahead came with the job: "linked from the README or CONTRIBUTING.md and OWNERSHIP.md as fits" | README.md, CONTRIBUTING.md, OWNERSHIP.md
- 2026-12-18 | Clair | claude/worldgen-rules | World generation rules: levels, faces, ledges, stairs, tunnels, digging, water and light, from Stalker's rulings and from measuring level data. Text only. Numbers marked [P] still need Stalker's word | docs/WORLDGEN_RULES.md, README.md, CONTRIBUTING.md, OWNERSHIP.md
