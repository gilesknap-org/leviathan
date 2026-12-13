# Two-PC calibration

Use the Linux and Windows binaries from the same build. Keep the server on your trusted home network. Both clients need to reach UDP 29418 on the host.

1. On Linux, run `./Leviathan.x86_64 --headless -- --server` and leave it running.
2. In another terminal start `./Leviathan.x86_64`. On Windows open `Leviathan.exe`.
3. Leave the local address as `127.0.0.1`. On the Windows PC enter the Linux PC's LAN address. Let Noah join first, then choose the remaining role.
4. Check that you can both see each other move. Try WASD and mouse or the left and right sticks. Approach the beacon directly ahead and use E or A. Both players should hear the two different notes and see confirmation.
5. Press Esc or Start twice to return to the menu. Rejoin to resume. Stop the server with Ctrl+C.

The server saves to Godot's user data directory. Supply `--save=/absolute/path/run.cfg` after `--` for a separate save. To clear role ownership while keeping progress, restart once with `--reset-roles`. Connect the pad before launch. The first host address entry needs a keyboard. Subsequent sessions remember the address.

## Build and test

Use Godot 4.5.1 standard with matching Linux and Windows export templates. From the repository root run `tests/build.sh`. Both standalone executables land in `dist/`. Set `GODOT` to the engine path if it isn't called `godot`. Run `python3 tests/network.py` on Linux, or `BUILD=dist/Leviathan.x86_64 python3 tests/network.py` to test the export. Tests use temporary saves and a loopback port.

## Story build

Calibration is the default. Only start the separate story save when you want to see the adventure. Run `./Leviathan.x86_64 --headless -- --server --story` instead of the calibration server. Use the same clients and controls. H or Y reveals one hint at a time.

The first story passage is playable. Later regions are still in development. To run the two automated players through the current passage with simulated Wi-Fi loss, use `STORY=1 python3 tests/network.py`. The recovery and interface tests run with `godot --headless --path game --script ../tests/recovery.gd` and `godot --headless --path game --script ../tests/ui.gd`.
