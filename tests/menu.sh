#!/bin/bash
set -eu
engine="${GODOT:-godot}"
work=$(mktemp -d)
export XDG_DATA_HOME=$work
port=$(python3 -c 'import socket; s=socket.socket(type=socket.SOCK_DGRAM); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')
"$engine" --headless --path game -- --server --bind=127.0.0.1 --port="$port" --save="$work/server.cfg" &
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
"$engine" --headless --path game --script ../tests/client.gd -- --port="$port"

# Share the same OS account and data directory across both clients and launches.
for phase in --first-run --restart; do
    "$engine" --headless --path game --script ../tests/client.gd -- --port="$port" --pair "$phase" &
    first=$!
    "$engine" --headless --path game --script ../tests/client.gd -- --port="$port" --pair "$phase" --second &
    second=$!
    wait "$first"
    wait "$second"
done

# Shutdown diagnostics are emitted after the last scene has exited.
for mode in --direct --from-menu; do
    log="$work/exit-$mode.log"
    if ! timeout 15 "$engine" --verbose --headless --path game --script ../tests/shutdown.gd -- --port="$port" "$mode" > "$log" 2>&1 ||
        grep -Eq 'ERROR:|ObjectDB instances leaked|Leaked instance:' "$log"; then
        tail -n 40 "$log"
        exit 1
    fi
    echo "Clean shutdown $mode"
done
