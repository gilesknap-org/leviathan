# Leviathan on two PCs

Extract the matching Linux and Windows ZIPs. No engine installation is needed. Both clients must be able to reach UDP 29418 on the Linux host. Use a trusted home network.

1. In the extracted Linux directory, start one server in a terminal and leave it running.
   - Spoiler-free calibration runs with `./Leviathan.x86_64 --headless -- --server`.
   - The adventure runs with `./Leviathan.x86_64 --headless -- --server --story`.
2. In another terminal start `./Leviathan.x86_64`. On Windows open `Leviathan.exe`.
3. Leave the local address as `127.0.0.1`. On Windows enter the Linux PC’s LAN address. Let Noah join first, then choose the other role.
4. In calibration, approach the beacon straight ahead. Sound both beacons and check that you see your companion move and hear two distinct notes.

## Play both roles on one PC

Open three terminals in the extracted folder. Run each command in its own terminal. The server uses a separate solo adventure save.

| Window | Linux | Windows PowerShell |
| --- | --- | --- |
| Server | `./Leviathan.x86_64 --headless -- --server --story --save=user://solo.cfg` | `$server = Start-Process -FilePath .\Leviathan.exe -ArgumentList '--headless -- --server --story --save=user://solo.cfg' -PassThru` |
| First client | `./Leviathan.x86_64` | `.\Leviathan.exe` |
| Second client | `./Leviathan.x86_64 -- --second` | `.\Leviathan.exe -- --second` |

For beacon calibration, replace `--story --save=user://solo.cfg` with `--save=user://solo-calibration.cfg`.

Enter `127.0.0.1` in both clients and choose different roles. Use Alt+Tab to switch which window receives controls. Keep both windows visible if your desktop pauses minimised games. The second client keeps its own identity and settings in `user://player-second.cfg`. Use the same commands and roles to resume.

## Controls

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move and look | WASD and mouse | Left and right sticks |
| Interact, assist or confirm | E | A |
| Ask for the next hint | H | Y |
| Locate companion for four seconds | Middle click | D-pad up (if unassigned) |
| Settings or resume | Esc | Start |
| Disconnect | Esc, then Disconnect | Start, then Disconnect |

Adjust mouse and controller sensitivity independently while connected. Choose Resume to save your settings. The online world keeps running while the menu is open.

The adventure includes a short scene with AI-generated English voices. Subtitles stay on. In **Controls and sound**, turn **AI-generated story voice** down to **Captions only** to keep music and effects. **Master volume** controls all sound. Each profile saves its own levels.

Connect the pad before launch. The join menu remembers the server address and has settings for bindings, volume, fullscreen, sensitivity, stick dead zone and vertical inversion. Entering a new address requires a keyboard.

Both clients and the server must use the same build. The story server upgrades an older save in place on startup. Back it up first if you plan to return to an older version. You resume in your saved region, skipping any new regions before it. Saves already in the original finale keep that ending. To play all 20 chapters while keeping your old save, start a new adventure with `./Leviathan.x86_64 --headless -- --server --story --save=user://expansion.cfg` using a filename you haven’t used before.

Both players confirm before travelling to the next region. Progress saves on the host at checkpoints. Reconnect with your previous role. On Linux, stop the server with Ctrl+C. On Windows, the server runs in the background without a console. Keep its PowerShell session open and run `Stop-Process -InputObject $server` there to stop it. Calibration and story have separate saves. To replay without losing progress, add `--save=/absolute/path/new.cfg` after `--`. To clear role ownership while keeping progress, start the server once with `--reset-roles`.

If Linux reports permission denied after extraction, run `chmod +x Leviathan.x86_64`.
