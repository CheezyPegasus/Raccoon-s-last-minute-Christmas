# Evicted Raccoon II — Raccoon's Last-Minute Christmas

## What the game is

I made this game after taking inspiration from two things, plus one earlier game of my own.

- There was footage on YouTube of a raccoon getting blown out of his tree hole after arborists cut the tree down. The caption was “My boy got evicted 😭🦝,” and I thought it was really funny and cute how he looked confused for two seconds before deciding to flee 🦝💨.
- On one particularly busy day at CMU, I was desperately trying to find a study space in Sorrells. Every room was booked, but a lot of them were still empty. I’d go into one, work until someone showed up with a reservation and effectively evicted me, then move to the next room. After a couple rounds of this, my brain made the connection. I was basically the raccoon, just trying to find somewhere to work quietly.

Those two things inspired my HW10 submission, **Evicted Raccoon Simulator**. It was a 2D game that looked 3D, with fairly simple stealth mechanics. I liked the sneaking around, but I still wanted to capture what it felt like to try to get something done in a library where any room you’re in might be someone else’s.

For Project 3, I took that idea further. I built Sorrells as a 3D space, gave students their own room bookings, and let them actually walk in and talk to you. I also designed a bunch of cute, heartwarming tasks and illustrations. The premise this time is that the raccoon has to pack up before winter break. You might be halfway through painting an ornament when someone comes in to claim the room. Your progress is saved, so you can come back and finish it later.

## How to play

- **WASD** or **↑ ↓ ← →** to move around the hallway.
- **E** near a room to open its task menu. You can also click a room to walk over to it.
- **Click or drag** with your mouse or trackpad to work with items like books, envelopes, and crates.
- **↑ ↓ ← →** at a folding station to fold the cardboard flaps.
- **Type your answers** into the worksheet in Room D and use the pointer to plot points on the graph.
- **Esc** to put down a task or back out of a station.

### Lights out

When the timer hits **1:00**, the library dims. The raccoon gets a tiny warm flashlight that follows him down the hallway and lights up the workbench while he packs. You can keep working through the final minute.

### How to win

1. **Pack all eight rooms**, or **pack seven and find the hidden Christmas star**. The star covers one room objective when the **5:30** timer runs out.
2. **Submit the Room D worksheet and collect your printout** at the printer.
3. **Clean your paws** at the front desk.
4. **Take your cart to the exit.** Early departure requires all eight rooms.

If the star is in your cart and you’ve met the goals, you leave automatically at closing. If your only remaining task is cleaning your paws or collecting a submitted worksheet, you can finish it after closing. The star still only counts as one room.

Tasks in each room unlock in order. Finish a room’s tasks to check its three hiding spots. You can revisit packed rooms from the hallway and pick up where you left off until you find the star.

## What I’m proud of

I’m most proud of the paw-washing animation, actually. AI kept spitting out animations that got neither the paw proportions nor the washing motion right. In some versions the wrists looked dislocated. In others the raccoon was rubbing the backs of his paws together.

I looked up footage of actual raccoons washing their paws and shared it with ChatGPT as a reference. I also added Godot-specific tooling so I could iterate on the animation in the game. Breaking down what looked wrong frame by frame helped me get much better results than just asking for cuter paws again.

## Play in a browser

The Godot **Web** export uses the same keyboard and mouse controls as the desktop game. A recent desktop browser with WebGL 2 is recommended.

To publish it on GitHub Pages, select **GitHub Actions** in **Settings → Pages** and run **Publish browser game** from the **Actions** tab. Once Pages is active, pushes to `main` rebuild the published game.

## Run locally

1. Install **Godot 4.7.2** and download or clone the project.
2. Open the Godot Project Manager, click **Import**, and select `project.godot` in the project folder.
3. Let Godot finish importing the assets, then press **F5** to play.

The game runs offline. You don’t need an account, an API key, or Blender to play. See [the test instructions](tests/README.md) if you want to run the checks locally.

## How I used AI

AI helped me immensely, from building the game’s structure and designing the sprites to implementing the mini-tasks for each room. I supplied the references, played the builds, and pointed out what felt off. I also personally revised the eviction timing four or five times. I wanted rooms to change hands often enough to keep the pressure on while still giving players a fair chance to finish longer tasks like the worksheet.

See the [prompt log](prompt_log.md) for the iteration history and the [technical review](REVIEW.md) for the eviction timing.

## Demo and portfolio

- **Demo videos:** [Edited demo and full recording](https://drive.google.com/drive/folders/1XkYrN1BT2Ftmbl7YuxJFJHTAtvbp9LdL?usp=sharing)
- **Portfolio entry:** [https://cheezypegasus.github.io/Yikai-Charlie-Chen.github.io/projects/#evicted-raccoon-ii](https://cheezypegasus.github.io/Yikai-Charlie-Chen.github.io/projects/#evicted-raccoon-ii)

## AI-assisted notes

- **Advantage:** AI let me prototype a lot of different room interactions quickly. I could play a build, notice that something like a gift-wrapping gesture felt awkward, and try a more specific interaction in the next version.
- **Shortcoming:** An animation could look okay in one screenshot and still have a wrist stretch or clip through the mat in motion. I had to inspect the actual sequence and point to the exact frames where it broke.
