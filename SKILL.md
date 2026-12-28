---
name: studcheck
description: Checks a Roblox map for things that are placed wrong (floating, sunk, clashing, blocking a door, wrong size, turned the wrong way, flickering, unreadable signs) without opening Studio. Use it every time after you build or change a Roblox map, level, building or prop placement, before you say it is done, and when the user says something floats, clips, overlaps or looks off.
---
You cannot see the map you build, so your numbers can be wrong while the code looks right. This tool builds the map in a simulated Roblox, measures every thing in it and takes pictures.

1. Run it on the place file, or on the Rojo project that builds the map:
   `python3 <this folder>/studcheck.py PLACE_OR_PROJECT --out OUT`
   Add `--models a.glb --textures a.png` if the map uses uploaded models and you have their files. Without them they are drawn as rough blocks.
2. `FIX` lines are measured and almost always real. Correct them in the code that places the thing, not in the built map. The line says how far to move it.
3. `LOOK` lines may be on purpose. Decide for each from what you meant; open the picture (`OUT/viewNN.png`) that shows it if you are not sure.
4. What only makes sense to somebody who looks (a sign that points the wrong way, a wardrobe in a doorway) cannot be measured. Before you hand the map over, run once with `--judge` (a fresh AI looks at the pictures, about $0.50 or its share of a subscription; ask the user the first time). No `claude` command? Look at the pictures yourself, one by one, with the questions in `judge.md`.
5. Run it again after fixing. It only looks at what changed, and lists every `FIX` until it is gone. When all that is left is on purpose, run it with `--accept`.
6. `CHECK NOT DONE` or exit code 2 means nothing was checked. Never call the map fine then: solve what it says, or tell the user.

Tell the user what was wrong, what you fixed and what you left on purpose. It finds many mistakes, not all: never say the map is perfect.

If it says that rbx-headless is missing, tell the user to download it from https://github.com/Intelfy-Co/rbx-headless/releases into the `bin` folder.
