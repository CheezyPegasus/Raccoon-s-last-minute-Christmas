# Raccoon’s Last-Minute Christmas · 3D

A native Godot game with an original Blender library, characters, and props. The raccoon has one winter evening to pack the contents of his study-table apartment onto a single cart.

## Play on desktop

Unzip the project to a regular folder. In the Godot 4.7.2 Project Manager, choose **Import**, select this folder’s `project.godot`, and let the assets import. Press **F5** to play. Blender is only needed to edit the artwork.

- Click an open room or use **WASD / arrows** to walk. Press **E** at a door to work there.
- At the workbench, drag objects with a mouse or trackpad. You can also click an object and then click its destination.
- Fold a flat carton by clicking the arrows on its flaps or using the arrow keys. For tape, ribbon, and the blanket, drag along the trail or click START and then FINISH.
- For detailed work, press at the bright guide dot and follow the path, or hold and release when the action calls for it. Turn selected lantern batteries using **R** or the mouse wheel.
- Use **Esc** to put work down or return to the hall.
- Complete all eight room objectives, collect the printout, and sanitize your paws at the front desk to unlock the exit.
- The raccoon pulls a three-tier cart that fills as he packs. He parks it beside the door while he works inside. Gray glass covers occupied rooms so you can see the person inside.

| Room | Objective | Mini-tasks |
|---|---|---|
| Usual room | Pack up the study | Fold and tape the moving box, then wind the charger and sleeve the laptop |
| Corner study | Recover the library stash | Find the marked books |
| Snack room | Get ready for the road | Pack the order into the snack tin and hold the kettle to pour into the flask, then release at the gold ring |
| Whiteboard room | Turn in the homework | Solve the four worksheet parts and send them to the printer |
| Gift room | Pack the Christmas gifts | Fold cartons for three gifts, tie the ribbon, and gild and thread a pinecone ornament |
| Group room | Prepare the cove kit | Nest the crates, fit four torn pieces into the lining from six scraps, and roll the wool blanket and wind its cord |
| Mail room | Send the holiday mail | Address the envelope, choose the requested winter stamp, sort three letters, and fold, pad, and seal the parcel |
| Coat room | Bundle up for the walk home | Match the mittens, pack the scarf and beanie, and match cell polarity and test the lantern |
| Printer | Collect the homework | Submit the checked worksheet to unlock the station and start the print job. Ease a jammed page out of the rollers if you want to speed it up, then stack the pages and press the stapler |
| Front desk | Sanitize the raccoon’s paws | Click the light-blue pump. The raccoon dispenses gel, scrubs between its toes, and shakes its paws dry |

Rooms start with at least 28 seconds of availability when they open. The visitor chooses a line from the dialogue bank. After the three-second conversation and eviction, the raccoon pleads for one second before movement returns. Room walls turn translucent behind the characters and the game panels briefly hide so both characters are visible. Packed cargo, placed items, raised flaps, traced work, and worksheet drafts survive room evictions. Select **Continue the night** from the title screen to resume an unfinished run after closing the game. If the printout is the only task left at closing time, you can still collect it and take the cart home. A seed fixes item selection and position, book clues, the snack list, the torn edges and colors of the crate lining, the requested stamp, mail destinations, the mitten pairs, and the Christmas star placement.

| Route | Requirement | Ending |
|---|---|---|
| 0 | Closing time arrives before the exit is unlocked | The raccoon is evicted with his messy cart |
| 1 | Unlock the exit and take the cart home | The raccoon settles into his cove with a croissant |
| 2 | Find the hidden star, unlock the exit, and take the cart home | The same cozy cove, with the star on the tree |

## Run with local game data

The game works offline using the included worksheet and dialogue bank. For live dialogue from SQLite and recorded runs, launch the optional `local_server.py` included in the project download, or the repo’s existing `server.py`, using Python 3.10+.

```sh
python3 local_server.py
godot --path . -- --server=http://127.0.0.1:8000 --seed=42
```

Run history is also saved locally under Godot’s `user://` game data directory. Omit `--seed` for a new random run.

## Edit and verify

The hall uses the Blender models in `art_source/` and the imported GLBs in `assets/`. The raccoon and visitors use camera-facing illustrations in the 3D scene. Student appearances are drawn without concurrent duplicates from a seeded 12-student roster. They walk in, speak during eviction, and use their seated laptop pose in private rooms. The librarian reads at her seat and walks up to greet players at the front desk. Player frames are in `assets/raccoon-poses/` and all 52 visitor and librarian frames are in `assets/npcs/`. The two walk frames advance with distance in the 3D hall. Reactions appear during evictions, at the workbench, and on the ending screen. The game uses Alegreya and Berkshire Swash under the bundled SIL Open Font Licenses.

```sh
blender --background --factory-startup --python tools/make_art.py
godot --headless --path . --editor --import
godot --headless --debug --ignore-error-breaks --path . --script res://tests/playthrough.gd
```

The playthrough uses a synthetic save and exercises room navigation, mouse drags, carton folding, the paw-cleaning animation, eviction checkpoints, the printer closing-time exception, the hidden star, and each ending.
