# StudCheck

Finds things that are placed wrong in a Roblox map, without opening Studio. Made for people who build with AI.

An AI that builds a map types numbers and never sees the result. So crates float, ladders stand in doors, and signs hang inside walls, until you find them yourself in a playtest. studcheck builds the map in a simulated Roblox, measures every thing in it, takes pictures, and tells the AI what to fix and by how much.

```
FIX (measured, almost always a mistake)
  FLOATING   Palm at (77.1, 13.4, 58.2): nothing holds it up: 1.0 studs of air down to Terrain -> lower it by 1.0 [tried: solves it]
  SUNK       LampPost at (60, 8.6, 4.6): 5.2 studs lower in its floor than the other 5 of its kind -> raise it by 5.2 [tried: solves it]
```

`[tried: solves it]` means that StudCheck did that repair on a copy of the map, together with all the others: the problem was gone and nothing new was wrong. Your own file is never changed.

![Mistakes StudCheck found on maps it had never seen](results/new-found-in-unseen-maps.jpg)

## Use it

**First, the engine.** StudCheck needs [rbx-headless](https://github.com/Intelfy-Co/rbx-headless) (free, MIT), a simulated Roblox made by Intelfy. Download it from [its releases](https://github.com/Intelfy-Co/rbx-headless/releases) and put the `rbx-headless` file in the `bin` folder. StudCheck was tested with version 0.6.1 on a Mac with an Apple chip. You also need Python 3.9 or newer, and [Rojo](https://rojo.space) if your game is a Rojo project.

**With Claude Code:** put this folder in `~/.claude/skills/studcheck`. From then on Claude runs it by itself after it changes a map. You can also just say "check my map".

**Better: say what you mean first.** Let your AI write a small [plan file](PLAN.md) before it builds ("the hood is above the stove", "the sign faces the plaza"). Every broken rule is then found for free.

**With any other AI, or by hand:** `python3 studcheck.py MyGame.rbxl` (or your Rojo project), and give the AI the report.

## What it costs

Measuring and pictures: nothing, no tokens, all on your computer. For a map of 240 to 740 things: 2 to 5 seconds for a quick look (`--no-pictures`), 7 to 20 seconds with pictures and tried repairs, about 2 seconds after one small change, nothing when nothing changed. Bigger, without pictures: 10,000 crowded parts about 19 seconds, 23,000 about 50. The AI reads a short report.
`--judge` (optional): fresh AIs read the map as numbers and look at the pictures, for mistakes that no fixed rule can measure. After that first look it remembers what they saw, and where everything stood:

| with `--judge` | time | cost |
|---|---|---|
| whole map, 160 to 740 things | 45 seconds to 2 minutes | $0.30 to $0.85 |
| after one change | about 11 to 29 seconds | $0.03 to $0.07 |
| nothing changed | 0.1 seconds | $0 |
| a whole session: 1 full check, 9 changes, 1 full check | | $1.04 and $1.24 on two maps |

After a change the AIs get what changed **and** what stands next to it, or next to the place it left. The report says what the change broke (`NEW`) and what it really solved (`REPAIRED`: the same check ran again on the same thing, and it is right now). What only disappeared, because the thing was deleted or the plan asks something else, is told apart as not proven.

These costs come from runs before an answer that could not be used was counted too. In the three runs with a full log there were none; the others kept only their total, so they may have cost a little more. The report now counts every answer.

## It names the line to repair

When a script builds the map, every mistake comes with the script lines that made it: `{Build:272 < 552}` is line 272 of the script Build, called from line 552. An AI repairs a script, not a part, and one wrong line often makes the same mistake ten times. (Not for maps that were saved from Studio without such a script. A copy made with something like `list[1]:Clone()` may have no line.)

## What it remembers, and "what if?"

- `--about Stove` tells at once where every Stove stands, what it touches and how much room is round it, and which mistakes it had. It comes from the last run, and it says so when the map has changed since.
- A mistake that was repaired and comes back is told as `WRONG AGAIN`, so your AI notices when one repair undoes another.
- `--try moves.json` answers "what if I move this table?" on a copy, before you build it: what it would solve, and what it would break. Taking a thing away does not count as solving its mistake, and a rule of your plan that can no longer be checked is told. `python3 studcheck.py --help` shows how to write the moves.

How good are the repairs? On 21 test maps 161 of 239 sure mistakes got a repair that was tried and works. **That it works does not mean that it is what you wanted**: of 95 things that really stood in the wrong place, 53 went back to within half a stud of the right place, 19 more came nearer, and 23 did not. (Those are maps that the tool was made with, so expect a little less on yours.) Where you meant the thing to be always goes first.

## What it finds

| Measured, free | Also with `--judge` |
|---|---|
| floating, raised, sunk, buried, tipping over an edge | things in the way of a door, path or road |
| inside another thing, hidden, two copies on one spot | shelves, seats, counters and machines that face the wrong way |
| wrong size or tilt next to others of its kind | signs and arrows that point to the wrong place |
| places a player cannot walk to, jumps that are too far | fences, pipes, ladders and posts that stop short |
| flickering surfaces, signs against a wall, parts that fall | one part of a thing that is turned, too big or loose |
| models that are blurry up close (needs your model files) | things in the wrong room |
| **everything you wrote in a [plan file](PLAN.md)** | names that say nothing ("Part", "Model") are no problem |

## How good is it?

### Real mistakes, free

An AI wrote ten whole maps in one go (harbor, hotel, village, school, spaceport, museum, farm, hospital, subway, castle; they are in `tests/wild`). Nothing was planted: these are the mistakes that it really makes. Then the same AI got one try to repair its own script.

| wrong places | five new maps | the five maps this version was made with |
|---|---|---|
| as the AI built them | 75 | 193 |
| after it looked for mistakes itself | 61 | 65 |
| **after it got the report of StudCheck** | **7** | **1** |

What you should know about these numbers:
- StudCheck counted them itself, so they only hold mistakes that it can measure. A sign that points the wrong way is not in them.
- It was one try a map (two answers that the test could not read were asked again). Another try gives other numbers.
- The AI did not repair by taking things away: of 6,755 things only 36 posts are gone, such as the second post where two fences meet.
- 4 of the 7 that are left are a false alarm (fence posts that do stand on their floor).
- The report of version 4.5, without script lines, left 8 on the new maps. So the lines did not clearly make the repairs better there.
- On the new maps 32 things were called sure mistakes. Checked by hand, 29 were real. Two of the other three are no longer called sure.

`python3 tests/wild.py` checks for free that the real mistakes in these maps are still found. With `--repair` it does the whole test again (about $0.45 a map).

### Planted mistakes, with `--judge`

These numbers were measured with version 4.0; the AI part has not been measured again since.

Other AIs built six new maps (restaurant, subway, desert, ice rink, factory, island) and separate AIs hid 14 mistakes in each. The tool was finished before it saw them. A mistake only counts as found when two different AI graders both say that the report names the right thing **and** the right problem.

| | found, of 84 | cost a map |
|---|---|---|
| the version before, with `--judge` | 77 (92%) | $0.73 to $0.95 |
| **this version with `--judge`** | **77 (92%)** | **$0.31 to $0.40** |
| this version with `--judge` and a plan file | 75 (89%) | $0.33 to $0.42 |

What you should know about these numbers:
- 84 mistakes is a small test. The true number is probably somewhere between 84% and 96%, and per map it went from 12 to 14 of 14.
- What it misses differs a little from run to run: a difference of 2 or 3 between two rows means nothing.
- Without `--judge` it finds about half of the mistakes (measured on six earlier maps: 44 of 84).
- The mistakes were planted by an AI. Yours may be different.
- On the same six maps without planted mistakes it still named 4 to 10 things per map. Some were real slips of the AI that built the map (the same ceiling rib built twice), others were wrong. So check before you change something.
- It is weakest at things that are in the wrong place for a reason only a person thinks of, such as a riddle that hangs behind the gate it opens.

It does not see scripts, animations, sound or how fun your game is, and the simulated Roblox is not the real one, so still walk through your map before you publish. It has not been compared with real Studio yet.

This is a community tool, not made by or connected to Roblox.

## Make it better

`python3 tests/run.py`, `tests/flow.py`, `tests/edits.py`, `tests/release.py`, `tests/review.py`, `tests/geometry.py`, `tests/world.py` and `tests/wild.py` check everything in about two minutes, for free. Found a mistake that studcheck misses? Put a small map with it in `tests/` first, then write the rule in `check.luau`.

`studcheck.py` starts it all and writes the report, `check.luau` measures and picks the camera places, `shoot.luau` takes the pictures. `geometry.luau` works out exactly how deep two boxes are in each other, `repair.luau` thinks of moves that may solve a mistake, and `world.py` is the memory. `relations.luau` has the rules about how things belong together, `plan.luau` tests your plan file, and `read.luau` writes the map down as text. `judge.md` is what the AI that looks at the pictures is told, `reader.md` what the AI that reads the numbers is told.
