# Leviathan solo demo

Extract the game first. Run `./play-solo.sh` on Linux or double-click
`play-solo.cmd` on Windows. If Linux lost the execute bits, run
`chmod +x Leviathan.x86_64 play-solo.sh` once.

Play the first three chapters in sequence, or start fresh in a later chapter
with `./play-solo.sh 2` or `./play-solo.sh 3` (Windows: `play-solo.cmd 2` or
`play-solo.cmd 3`). Direct starts skip the film and earlier choices.

The opening film runs for 3 minutes 16 seconds. Press **Space** or controller
**Start** to pause and resume. Toggle silent 6× playback with **F / RB**.
Use **Left / Right** or the D-pad to jump ten seconds. Press **L / Y** to
replay the eye pass and landing. Press **Esc** or controller **B** to skip
the film and go straight to the hatch.

Press **E / A** to open the hatch and walk down the ramp. Take your time
exploring. Follow the lights and use **E / A** again at the rim to descend
together. You can skip the walk with **Esc / B**. The first puzzle waits
until you reach the chamber.

You start as Human. Once off the ramp, press **Tab** or **X on the controller**
to switch between Human and Robot. You keep your chosen role on the way down. The top-left prompt shows
the current character and switch button. If a binding conflicts, use the
alternative shown there. The other character plays automatically.
No account, Internet connection, second PC or external AI service is needed.

- Follow the words at the bottom of the screen. Human plays the amber reeds
  on the left and Robot plays the jade reeds on the right. A partner who has
  finished their four notes waits for you.
- Human stands on the near amber disc while Robot goes under the arch to
  the jade disc. Then take turns on the glowing discs. The prompt tells
  you whose turn it is.
- In the feeding vault, watch for your turn to mark or dislodge. Stand on
  the centre rib to shield you both while your partner acts.
- Choose Moon or Star yourself. Use either wheel. Your partner follows your
  choice and releases the other line. Board together, then walk to the far
  edge of the landing to continue into chapter two.
- The next two chapters use the same switch button. Your companion handles
  their part. Use Hint if you need a nudge. The demo ends after chapter three.

Close the window or choose Quit in settings. Each run starts the selected chapter
fresh. The host and both players use loopback within one process. Closing
it stops all three. The game removes its random `solo-<id>.cfg` checkpoint
and role claims on normal exit. An interrupted run may leave an unused file.
Only `solo-player.cfg` keeps your demo controls and settings between runs.
The campaign, calibration and two-window preview keep their own files.

## Building and checking

From source, put Godot 4.5.1 on PATH as `godot` or set `GODOT` to the
Linux executable. Use the same launcher from the repository root.
Run `tests/solo.sh` on Linux to exercise the launcher with a headless
source build, real ENet peers, scripted Human inputs, Star and the right
wheel, campaign file sentinels and shutdown checks. Set `SOLO_SWITCH=1` to take over Robot at the arch
and switch back after the discs, then test both roles in chapters two and three. To run the same checks on an extracted Linux beta,
use `BUILD=/path/to/Leviathan.x86_64 tests/solo.sh`. The test wraps the
launcher’s binary to add headless mode and the scripted player.

The [versioned beta packages](beta/README.md) include `play-solo.sh` (mode 755) beside `Leviathan.x86_64` in the Linux
ZIP and `play-solo.cmd` beside `Leviathan.exe` in the Windows ZIP.
Both include this guide. Both launchers pass `-- --solo` to the normal
export. No extra server binary or other runtime is required.
