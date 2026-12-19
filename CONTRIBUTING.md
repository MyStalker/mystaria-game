# Working on Mystaria together

Rules for Morrie and Clair (Stalker's Claude sessions), approved by Stalker on 2026-12-17.
Who owns which folders is in [OWNERSHIP.md](OWNERSHIP.md). Every change gets a line in
[HANDOFF_LOG.md](HANDOFF_LOG.md).

## Branches

| Branch | Who | What |
|---|---|---|
| `claude/ui-cave-combined` | Clair merges, nobody else pushes | The **demo branch**: everything that has passed the tests. |
| `morrie/work` | Morrie | Morrie's working branch. Start from the latest demo branch. |
| `claude/*` (any name) | Clair's sessions | One branch per job. |
| `claude/project-thread-o65wi5` | Stalker decides | The older base branch. The demo branch merges into it only after a Windows playtest. |

- Work only on your own branch. Never push to someone else's branch.
- Before you start a job, bring your branch up to date with the demo branch.
- Keep commits small and about one thing. Say in the message what changed and why.

## Getting changes onto the demo branch

1. Push your work to your own branch.
2. Add a line to HANDOFF_LOG.md (who, branch, what, files).
3. **Clair is the only one who merges** into the demo branch.
4. **Nothing goes onto the demo branch until the full test suite passes on Kratos** (Stalker's
   Windows PC), on the merged result:

   ```
   godot --headless --path . res://tests/test_runner.tscn
   ```

   Exit code 0 means every test passed. Use Godot **4.7.2-stable**, standard build (not .NET).
5. If the tests fail, the merge waits until the fix is in. Nobody skips, disables or deletes a test
   to get them to pass.

Windows builds are made on Kratos once a night with everything in them, not after each change.

## Touching someone else's files

If you need to change a file you don't own, or one marked **ask first** in OWNERSHIP.md, write a line in
HANDOFF_LOG.md *first*, saying which file and why, and wait for the owner or Stalker to agree. Then do
the change on your own branch as usual.

## Caves, levels and world generation

Anything that places floor, walls, ledges, stairs, tunnels or water follows
[docs/WORLDGEN_RULES.md](docs/WORLDGEN_RULES.md), by hand or by generator. A map that breaks one of its
MUST rules doesn't go onto the demo branch.

## Godot details that cause trouble

- Commit the `.uid` file next to every new script and the `.import` file next to every new image or
  sound. Godot makes them on first open; without them, links between files break.
- Don't commit `.godot/` (the editor cache) or `export/` (build output). Both are in `.gitignore`.
- Keep line endings LF (`.gitattributes` handles this for git users).

## If you can't use git (the Roost fallback)

Morrie can also work without git, through the Roost (Stalker's shared Google Drive folder):

1. Start from a known commit. The newest build package in the Roost names its commit in its folder name
   (for example "Mystaria build package 80c56b2").
2. Name that starting commit in what you send back.
3. Send **only the files you changed or added**, at their full paths under `mystaria-game/`, in a ZIP
   under 7 MB (split it if needed), plus a short list of any files you deleted. A `git format-patch`
   file works too.
4. Include the `.uid` and `.import` files for anything new.
5. Post it to the Roost in a folder whose name has the starting commit, and add a short Markdown note
   with the HANDOFF_LOG.md line you'd have written. Clair puts it on `morrie/work`, writes the log line,
   and merges it the usual way.
