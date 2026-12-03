# Regression checks

Run the six focused cases against the actual Godot scene with a fixed seed and isolated saves.

```sh
godot --headless --path . --editor --import
godot --headless --debug --ignore-error-breaks --path . --script res://tests/demo_cases.gd
```

| Test | Setup and action | Expected result |
| --- | --- | --- |
| 1 · Lights-out and resume | Cross 1:00, walk, open the workbench and worksheet, resume a save, and end the run. | The environment dims once, the beam follows the intended focus, the HUD is visible, the resumed night is dark, and normal lighting returns after ending. |
| 2 · Paw wash | Click the blue pump and tick through the wash cycle. | The pump moves, gel appears, wrists stay attached and above the mat, Foley plays, and the task completes. |
| 3 · Eviction staging and draft | Interrupt a partially lined crate with a reservation. | The cutaway puts both characters in front of translucent walls, the student sits behind the restored roof, and the checkpoint keeps the draft and eviction count. |
| 4 · Room rotation | Pack rooms one at a time and advance the schedule. | Two slots become one near the end, packed rooms leave the task rotation, and their scheduled occupants arrive and remain. |
| 5 · Christmas star credit | Complete seven rooms and both service stations, find the star, then remove each service completion in turn. | The star qualifies the run for the good ending without changing the actual room count. Removing clean paws or the printout locks the exit. |
| 6 · Step and printer Foley | Walk and run a print job through its feed, jam, and output states. | Footstep, feed, jam, and paper-ejection cues fire on the corresponding events. |

The [full playthrough](playthrough.gd) also covers the new paint-pot interaction, stripe progression, worksheet grace, puzzles, and routes through the endings.

```sh
godot --headless --debug --ignore-error-breaks --path . --script res://tests/playthrough.gd
```
