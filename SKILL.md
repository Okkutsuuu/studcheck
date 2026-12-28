---
name: studcheck
description: Checks a Roblox map for things that are placed wrong (floating, sunk, clashing, blocking a door, wrong size, turned the wrong way, flickering, unreadable signs) without opening Studio. Use it every time after you build or change a Roblox map, level, building or prop placement, before you say it is done, and when the user says something floats, clips, overlaps or looks off.
---
You cannot see the map you build, so your numbers can be wrong while the code looks right. This tool builds the map in a simulated Roblox, measures every thing in it and takes pictures.

0. Before you place anything, write down what you mean in `studcheck.plan.json` next to the place file: which thing stands on, in, against or near which other, what its front looks at, how big it is, how many there are. `PLAN.md` in this folder says how. Every broken rule is then found for free. Never change the plan only to make it agree with the map.
1. Run it on the place file, or on the Rojo project that builds the map:
   `python3 <this folder>/studcheck.py PLACE_OR_PROJECT --out OUT`
   Add `--models a.glb --textures a.png` if the map uses uploaded models and you have their files. Without them they are drawn as rough blocks.
   Things the plan names that are not in the map are listed: correct the name in the plan, or build the thing.
2. `FIX` lines are measured and almost always real. Correct them in the code that places the thing, not in the built map. `{Build:12 < 40}` names that code: line 12 of the script `Build`, called from line 40 (only in maps that a script builds). One line often makes the same mistake many times: repair the line once. `[tried: solves it]` means that this move was done on a copy of the map: the problem was gone and nothing new was wrong. It is one way that works, not always the way you meant: if you know where the thing belongs, put it there. `[tried, but ...]` says what the first idea breaks, so do something else.
3. `LOOK` lines may be on purpose. Decide for each from what you meant; open the picture (`OUT/viewNN.png`) that shows it if you are not sure.
4. What only makes sense to somebody who understands the scene (a sign that points the wrong way, a stove with its door to the wall, a ladder that ends below its floor) cannot be measured by rules. Before you hand the map over, run once with `--judge`: fresh AIs read the map as numbers and look at the pictures. The first time costs about $0.30 to $0.85 a map, every later run after a change about $0.03 to $0.07, or its share of a subscription; ask the user the first time. No `claude` command? Do it yourself: the questions are in `reader.md` and `judge.md`.
   `SEEN` lines come from those AIs. Some are wrong or a matter of taste: check each one against what you meant before you change anything.
5. Run it again after every change, with `--judge` if you used it before. The AIs then only get what changed and what stands around it. `REPAIRED` means the problem is really gone, `NOT ON THE LIST ANY MORE` that nobody proved it (look why: it says so), `NEW` is what your change broke: solve that before you go on. `WRONG AGAIN` is a repair of yours that something later undid: find out what, do not just repeat it. Every `FIX` and `SEEN` stays on the list until the thing is changed. When all that is left is on purpose, run it with `--accept`.
6. Before you move or add something in a crowded place, ask first: `--try moves.json` does it on a copy and says what it solves and breaks (`--help` shows how to write the moves; `NOT SOLVED, the thing itself is gone` means that taking a thing away is not repairing it), and `--about NAME` tells at once where things with that name stand and what is round them. For a quick look between small steps use `--no-pictures`: it takes a few seconds, but tries no repairs.
7. `CHECK NOT DONE` or exit code 2 means nothing was checked. Never call the map fine then: solve what it says, or tell the user.

Tell the user what was wrong, what you fixed and what you left on purpose. It finds many mistakes, not all: never say the map is perfect.

If it says that rbx-headless is missing, tell the user to download it from https://github.com/Intelfy-Co/rbx-headless/releases into the `bin` folder.
