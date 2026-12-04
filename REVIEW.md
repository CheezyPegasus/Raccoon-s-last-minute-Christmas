# Technical review

## Eviction timing and frequency

I personally revised the eviction timing about four or five times. I was tuning two things together: how frequently rooms change hands and how much uninterrupted time the player gets after entering. If bookings are too sparse, the player rarely has to change plans. If the grace period is too short, a longer task can feel cut off before the player has a chance to finish. Room D needed the most time because the worksheet takes longer than the packing tasks.

In the final build, a room that reopens receives a seeded booking window of **18–30 seconds**. This is the time from reopening to its usual booking. Entering a room starts a separate protection window, sampled within the range for that room.

| Room | Protected work time |
| --- | ---: |
| D · Whiteboard Room | 56–60 s |
| E · Gift Room | 20–24 s |
| A · Usual Room | 23–27 s |
| F · Group Room | 26–30 s |
| H · Coat Room | 29–33 s |
| C · Snack Room and G · Mail Room | 33–37 s each |
| B · Corner Study | 38–42 s |

The scheduler in [game/night.gd](game/night.gd) waits for the player's protection to expire before a student can take the active room. It uses a 36-second occupancy threshold to prioritize the longest-waiting unfinished room when a slot can rotate. The sole remaining unfinished room stays available so that the final objective can be completed.

The playthrough checks that Room D stays open through its grace period and can be taken afterward. The focused rotation case checks how available slots change as the player finishes rooms. These timings describe the scheduler, since how often the raccoon actually gets evicted also depends on which rooms the player enters and how long they stay.
