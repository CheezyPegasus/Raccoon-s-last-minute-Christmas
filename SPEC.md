# Project specification

**Evicted Raccoon II — Raccoon's Last-Minute Christmas**

CMU 15-114 Project 3

## Goal and scope

Make an offline-capable desktop packing game in a miniature 3D Sorrells Library. Players should understand what goes on the cart, learn each task from cues in the scene, and recover after an interruption. The core loop is to find an available room, work through its objective, load the cart, and leave before closing.

The project uses Godot 4.7.2 with the compatibility renderer. Blender source and imported models are included. The raccoon and visitors use illustrated sprite poses inside the 3D set. A keyboard and mouse or trackpad are the supported inputs.

## Player objectives

| Room or station | Objective and interactions |
| --- | --- |
| A · Usual Room | Fold and tape the moving box, wind the charger, and sleeve the laptop |
| B · Corner Study | Recover the marked books |
| C · Snack Room | Pack the requested snack order and pour tea to the fill line |
| D · Whiteboard Room | Solve the warmup, graph a line, subtract two 2×2 matrices, multiply a 2×2 matrix by a 2×1 vector, and submit the worksheet |
| E · Gift Room | Fold and wrap three gifts, gild a pinecone, then dip and paint a bauble with three or four seeded pigments |
| F · Group Room | Nest the crates, fit torn liner scraps, and roll and tie the blanket |
| G · Mail Room | Address and stamp a card, sort outgoing mail, and pad and seal a parcel |
| H · Coat Room | Match mirrored mittens, pack the scarf and beanie, and fit and test lantern batteries |
| Front desk | Dispense gel and complete the paw-washing animation |
| Printer | Collect, stack, and staple the worksheet after printing. Clearing a jam manually can speed it up. |

## Game rules

- The night timer starts at **5:30 (330 seconds)** at most. At **60 seconds** remaining, shared scene lights dim. A warm spotlight follows the raccoon in the library and illuminates the active workbench. Worksheet controls stay legible.
- A seed determines the initial booking order, task variations, and one hidden star location among eight rooms with three search spots per room. Each room unlocks its tasks in order and allows star searches as soon as its own work is complete. Until the star is found, packed rooms can be searched again from the hallway without reopening task slots. Checked objects are saved per room.
- Four or more unfinished rooms share two open slots. Three or two unfinished rooms share one. The last unfinished room stays available. When a room is packed it leaves the rotation, and a student takes it after eight seconds.
- Standard opening windows are seeded between **18 and 30 seconds**. Walking to a selected room protects the visit until arrival. Each visit gets a seeded grace period from three seconds below to one second above its room’s base time **D 59s, E 23s, A 26s, F 29s, H 32s, C/G 36s, B 41s**. The scheduler prioritizes rooms that have waited 36 seconds or longer when it can rotate a slot. A protected visit can delay that rotation.
- An eviction stages the arrival and dialogue, routes the raccoon around furniture and out the doorway, and preserves the task draft and cart. An unfinished run can also be resumed from its saved checkpoint.
- The bauble requires a fresh dip in the highlighted paint pot for every stripe. Input measures downward movement relative to the ball in screen space. The shader handles the wavy surface coverage. Paint already added survives an interrupted drag. Dipping is silent, and the brush cue plays when paint advances.
- Early departure requires eight completed room objectives. At closing, the star can cover one room, so seven rooms and the star qualify. Both routes also require the printout and clean paws. If all requirements are met and the player has the star, the cart leaves automatically at closing. Once the room goal is met, the player can finish one remaining service task after closing, either cleaning their paws or collecting the printout for a submitted worksheet. The star adds a tree topper to the cove ending. Both victory routes show the elapsed run time, including any time spent finishing after closing.

## Implementation boundaries

| Area | Entry points |
| --- | --- |
| Scene, controls, local save/resume, eviction staging, and ending | `game/main.gd`, `game/main.tscn` |
| Scheduler, objective counts, seeded state, and ending eligibility | `game/night.gd`, `game/bank.json` |
| Task recipes and interactions | `game/jobs.gd`, `game/bench.gd`, `game/craft.gd` |
| Bauble geometry and wavy stripe coverage | `game/bauble.gd`, `game/bauble.gdshader` |
| Paw-washing rig and Foley | `game/washing.gd`, `game/task_sounds.gd` |
| Last-minute lighting | `game/lights_out.gd` |
| Optional HTTP and SQLite service | `local_server.py` |

The core game loads the bundled worksheet and dialogue data when the optional backend is absent or unavailable. The backend supplies configuration and records completed runs. It uses Python’s standard library and no external API credentials.

## Acceptance checks

Run the [six focused cases](tests/README.md) and the complete playthrough. In a rendered build, also check the legibility of the workbench and worksheet after lights-out, the path of the raccoon and student around the room walls, the gold marker for each paint pot, and the title and art on both ending cards. Headless assertions cover state and input events. Those visual checks cover what a player actually sees.
