# Outdoor ground A/B pilot — 2026-12-22

## Direction
The latest all-green mottled concept was rejected: dense turf must be immediately distinguishable from light grass. Use distinct layered ground textures and occasional illustrated flowers, stones, shrubs, and other small detail without obstructing Rascal. Compare a debris-rich variant with a cleaner one at identical map layout and camera position. No tall swaying grass. Material edge art (dirt, normal stone, hard rock) concept approved, still needs atlas and engine integration.

## Native test (isolated, non-release)
Both variants were rendered as a real Godot scene, not generated mockups: Windows Godot 4.7.2 official, RTX 5070, OpenGL 3.3 Compatibility, 1280 x 720 viewport. Same native camera (480,292) and Rascal position (480,316) in each capture. Used original Mystaria Rascal movement/camera and approved light and dark turf, dirt and oak, plus selected private references to the earlier Stardew Valley study. Temporary third-party crops are segregated and must be removed/replaced before any public build, package, repo commit or distribution. No borrowed assets or screenshots are included in this repository.

Both variants passed actual movement through two grass types and all six test decoration footprints in both directions: x=210 to 738 to 210, y=251, zero unintended solid contacts. A known control obstruction stopped Rascal and recorded 37 contacts. Busy variant has 53 shared assets plus 73 extra visual-only details; the walkable area/collision layout is identical. Game process exited successfully. No existing game build, save or renderer integration checkout was edited.

## Art assessment (recommendation, awaiting owner response)
Cleaner variant is preferable as default exploration baseline. Distinct bright and dark turf now reads at gameplay zoom. Directly borrowed saturated pixel flowers/sticks contrast poorly with painted Mystaria assets and risk being mistaken for pickups; reproduce those visual details in original art, not copied sprites. Make the path edge a more clearly drawn leaf/grass lip instead of the uniform blended border. Place stones, clover, shrubs and flowers in small asymmetric groups separated by quiet stretches; reserve busy composition for selected locations, with scale/contrast consistent with the illustrated oak and rocks.

Neither native capture establishes production renderer performance, 3D lighting, atlas integration or full map readiness. Maintain the authored elevation and local-update rules from the environment production notes.
