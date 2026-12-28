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

**With any other AI, or by hand:** `python3 studcheck.py MyGame.rbxl` (or your Rojo project), and give the AI the report.

## What it costs

Measuring and pictures: nothing, no tokens, all on your computer, about 5 to 20 seconds. The AI reads a short report.
`--judge` (optional): a fresh AI looks at the pictures for mistakes that cannot be measured. About $0.50 and under a minute for a map of 600 parts. Later runs only look at what changed.

## What it finds

| Measured, free | Seen by the judge |
|---|---|
| floating, raised, sunk, buried, tipping over an edge | things in the way of a door, path or road |
| inside another thing, hidden, two copies on one spot | shelves, seats, stalls and statues that face the wrong way |
| wrong size or tilt next to others of its kind | signs that point to the wrong place |
| places a player cannot walk to, jumps that are too far | things in the wrong room, or next to a fire |
| flickering surfaces, signs against a wall, parts that fall | |
| models that are blurry up close (needs your model files) | |

## How good is it?

Other AIs built five maps and hid mistakes in them, 112 in total, which the tool's rules had never seen:

| | found, on mistakes it had never seen |
|---|---|
| first test: game lobby, castle, school | 28 of 42 |
| second test: the same, and a fishing village | 40 of 56 |
| third test: a new city | 8 of 14 |
| **together** | **76 of 112 (68%)** |

(Judge: Opus in the first two, Sonnet in the last.) After each test the rules were improved with what was missed, so on these maps it finds more now; the true number for *your* map is probably around two out of three. On the five maps before mistakes were hidden, it calls 2 things a sure mistake and lists 0 to 10 per map to look at. That was counted after tuning on those same maps; expect a few more false alarms on yours.
It does not see scripts, animations, sound or how fun your game is, and the simulated Roblox is not the real one, so still walk through your map before you publish. It has not been compared with real Studio yet.

This is a community tool, not made by or connected to Roblox.

## Make it better

`python3 tests/run.py` checks everything in about 20 seconds. Found a mistake that studcheck misses? Put a small map with it in `tests/` first, then write the rule in `check.luau`.

`studcheck.py` starts it all and writes the report, `check.luau` measures and picks the camera places, `shoot.luau` takes the pictures, `judge.md` is what the judge is told.
