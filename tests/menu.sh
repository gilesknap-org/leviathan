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
