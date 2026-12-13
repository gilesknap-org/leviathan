# Leviathan on two PCs

Extract the matching Linux and Windows ZIPs. No engine installation is needed. Both clients must be able to reach UDP 29418 on the Linux host. Use a trusted home network.

1. In the extracted Linux directory, start one server in a terminal and leave it running.
   - Spoiler-free calibration runs with `./Leviathan.x86_64 --headless -- --server`.
   - The adventure runs with `./Leviathan.x86_64 --headless -- --server --story`.
2. In another terminal start `./Leviathan.x86_64`. On Windows open `Leviathan.exe`.
3. Leave the local address as `127.0.0.1`. On Windows enter the Linux PC’s LAN address. Let Noah join first, then choose the other role.
4. In calibration, approach the beacon straight ahead. Sound both beacons and check that you see your companion move and hear two distinct notes.

## Controls

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move and look | WASD and mouse | Left and right sticks |
| Interact, assist or confirm | E | A |
| Ask for the next hint | H | Y |
| Locate companion for four seconds | Middle click | D-pad up (if unassigned) |
| Disconnect | Esc twice | Start twice |

Connect the pad before launch. The join menu remembers the server address and has settings for bindings, volume, fullscreen, sensitivity, stick dead zone and vertical inversion. Entering a new address requires a keyboard.

The six-region build can upgrade older saves. To keep an alpha playthrough separate, use `./Leviathan.x86_64 --headless -- --server --story --save=user://development.cfg` on the new host. Both clients and the server must be on the same build.

Both players confirm before travelling to the next region. Progress saves on the host at checkpoints. Reconnect with your previous role. Stop the server with Ctrl+C. Calibration and story have separate saves. To replay without losing progress, add `--save=/absolute/path/new.cfg` after `--`. To clear role ownership while keeping progress, start the server once with `--reset-roles`.

If Linux reports permission denied after extraction, run `chmod +x Leviathan.x86_64`.
