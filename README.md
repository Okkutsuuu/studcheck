# StudCheck

Finds things that are placed wrong in a Roblox map, without opening Studio. Made for people who build with AI.

An AI that builds a map types numbers and never sees the result. So crates float, ladders stand in doors, and signs hang inside walls, until you find them yourself in a playtest. studcheck builds the map in a simulated Roblox, measures every thing in it, takes pictures, and tells the AI what to fix and by how much.

```
FIX (measured, almost always a mistake)
  FLOATING   Palm at (77.1, 13.4, 58.2): nothing holds it up: 1.0 studs of air down to Terrain -> lower it by 1.0
  SUNK       LampPost at (60, 8.6, 4.6): 5.2 studs lower in its floor than the other 5 of its kind -> raise it by 5.2
```

![Mistakes StudCheck found on maps it had never seen](results/new-found-in-unseen-maps.jpg)

## Use it

**First, the engine.** StudCheck needs [rbx-headless](https://github.com/Intelfy-Co/rbx-headless) (free, MIT), a simulated Roblox made by Intelfy. Download it from [its releases](https://github.com/Intelfy-Co/rbx-headless/releases) and put the `rbx-headless` file in the `bin` folder. StudCheck was tested with version 0.6.1 on a Mac with an Apple chip. You also need Python 3.9 or newer, and [Rojo](https://rojo.space) if your game is a Rojo project.

**With Claude Code:** put this folder in `~/.claude/skills/studcheck`. From then on Claude runs it by itself after it changes a map. You can also just say "check my map".

**Better: say what you mean first.** Let your AI write a small [plan file](PLAN.md) before it builds ("the hood is above the stove", "the sign faces the plaza"). Every broken rule is then found for free.

**With any other AI, or by hand:** `python3 studcheck.py MyGame.rbxl` (or your Rojo project), and give the AI the report.

## What it costs

Measuring and pictures: nothing, no tokens, all on your computer, about 15 to 45 seconds for a map of 300 to 700 things (a town of 6,000 parts took about 100). The AI reads a short report.
`--judge` (optional): fresh AIs read the map as numbers and look at the pictures, for mistakes that no fixed rule can measure. It took 1 to 3 minutes and $0.80 to $1.60 a map, for 300 to 650 things. Later runs only look at what changed.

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

Other AIs built six new maps (airport, market, police town, zoo, mansion, sky obby) and separate AIs hid 14 mistakes in each. The rules were not tuned on them. A mistake only counts as found when two different AI graders both say that the report names the right thing **and** the right problem.

| | found, of 84 |
|---|---|
| the first version of StudCheck, free | 41 (49%) |
| this version, free | 44 (52%) |
| **this version with `--judge`** | **76 (90%)** |
| this version with `--judge` and a plan file | 77 (92%) |

What you should know about these numbers:
- 84 mistakes is a small test. The true number is probably somewhere between 82% and 95%, and per map it went from 11 to 14 of 14.
- Three faults in the tool itself came to light during the test and were repaired: a busy map did not run, one repeated complaint hid the others, and slopes were told the wrong way round. No rule was added for a mistake that was missed.
- The mistakes were planted by an AI. Yours may be different.
- On the same six maps without planted mistakes it still named 3 to 8 things per map. Some of those were real mistakes of the AI that built the map (two signs with the arrow the wrong way), others were wrong. So check before you change something.
- What it misses differs from run to run. On four of the maps it found 54 of 56 the first time, and a second run found the other 2.

It does not see scripts, animations, sound or how fun your game is, and the simulated Roblox is not the real one, so still walk through your map before you publish. It has not been compared with real Studio yet.

This is a community tool, not made by or connected to Roblox.

## Make it better

`python3 tests/run.py` and `python3 tests/flow.py` check everything in about a minute, for free. Found a mistake that studcheck misses? Put a small map with it in `tests/` first, then write the rule in `check.luau`.

`studcheck.py` starts it all and writes the report, `check.luau` measures and picks the camera places, `shoot.luau` takes the pictures. `relations.luau` has the rules about how things belong together, `plan.luau` tests your plan file, and `read.luau` writes the map down as text. `judge.md` is what the AI that looks at the pictures is told, `reader.md` what the AI that reads the numbers is told.
