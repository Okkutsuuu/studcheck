# The plan file: say what you mean before you build

Write `studcheck.plan.json` next to the place file **before you place anything**, from what the map should be, not from the numbers you typed. StudCheck then tests the map against it for free, and every broken rule is a `FIX`. Never change the plan only to make it agree with the map.

It is a list of rules. `thing` names what the rule is about; every thing with that name must obey. `*` stands for any text, and `Kitchen/Stove` means a Stove somewhere inside Kitchen. Several words may be in one rule.

```json
[
  {"thing": "ExtractorHood", "above": "Stove"},
  {"thing": "Kitchen/Stove", "in": "Kitchen", "against": "KitchenWall*", "faces": "KitchenTable", "front": "OvenDoor"},
  {"thing": "DiningChair*", "near": "DiningTable*", "within": 2, "faces": "DiningTable*", "back": "Backrest", "size": [2, 4, 2]},
  {"thing": "FrontDoor", "clear": 4},
  {"thing": "ShopSign", "faces": "Plaza"},
  {"thing": "ArrowToShops", "faces": "Shop*", "front": "Tip"},
  {"thing": "JumpPad*", "step": 9, "rise": 5},
  {"thing": "StreetLamp*", "on": "Sidewalk*", "count": 8}
]
```

| Word | Means |
|---|---|
| `on` X | its foot stands on the top of X |
| `above` X | it is higher than X and over it |
| `in` X | its middle is inside the box around X (a room, a building, a garden) |
| `against` X | it touches X, or almost (half a stud) |
| `near` X | at most 8 studs of air between them, or `within` N |
| `faces` X | its front looks at X. Say which part is on its front (`front`) or on its back (`back`). Without that, its text or the way the part was turned counts |
| `clear` N | N studs to walk before and behind it, or only before it when `front` or `back` is given |
| `size` [x, y, z] | about this big (20%), whichever way it is turned |
| `count` N | there are exactly N |
| `step` N | numbered things in a row (Pad1, Pad2, ...) are at most N studs apart, and at most `rise` higher |

Give one or more rules to everything that somebody will use, read, sit on, walk through or jump on. When X is a pattern, the nearest X that fits counts. Give your things names that say what they are.
