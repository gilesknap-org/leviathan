"""Real ENet processes. Run from the repository root with GODOT set."""
import os
import socket
import subprocess
import tempfile
import time
from link import Link
from pathlib import Path

processes = []
command = ([os.environ["BUILD"]] if "BUILD" in os.environ else
           [os.environ.get("GODOT", "godot"), "--path", "game"])


def launch(name, *args, executable=command):
    log = work / name
    with log.open("w") as output:
        proc = subprocess.Popen(["stdbuf", "-oL", *executable, "--headless", "--", f"--port={port}", *args],
                                stdout=output, stderr=subprocess.STDOUT)
    processes.append((proc, log))
    return proc, log


def wait_for(item, text, timeout=12):
    proc, log = item
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        if text in log.read_text():
            print(log.name, text, flush=True)
            return
        if proc.poll() is not None:
            break
        time.sleep(0.05)
    raise AssertionError((text, log.read_text()[-1500:]))


def stop(item):
    proc, _ = item
    proc.terminate()
    proc.wait(timeout=4)


def passage():
    region = os.environ.get("REGION", "0")
    flag = ["--single"] if "REGION" in os.environ else []
    host = launch("story", f"--test-region={region}", "--server", "--bind=127.0.0.1", "--story", f"--save={work}/story.cfg")
    wait_for(host, "LISTENING")
    link = Link(port)
    link.start()
    pair = [launch("player0", "--probe", *flag, "--role=0"),
            launch("player1", "--probe", *flag, "--role=1", f"--port={link.port}")]
    for member in pair:
        wait_for(member, "FINISHED", 220 if flag else 1080)
    assert link.lost > 0
    print("Simulated loss:", link.lost, "datagrams")
    stop(host)


def mixed_versions(previous):
    for index, (host_cmd, client_cmd) in enumerate(((command, [previous]), ([previous], command))):
        server = launch(f"host{index}", "--server", "--bind=127.0.0.1",
                        f"--save={work}/mixed{index}.cfg", executable=host_cmd)
        wait_for(server, "LISTENING")
        stale = launch(f"stale{index}", "--probe", "--role=1", executable=client_cmd)
        wait_for(stale, "ERROR Update both PCs and the server to the same build.")
        assert "JOIN " not in server[1].read_text()
        stop(stale)
        stop(server)


def exercise():
    server = ("--server", "--bind=127.0.0.1", f"--save={work}/save.cfg")
    host = launch("server", *server)
    wait_for(host, "LISTENING")
    first = launch("mistake", "--probe", "--role=1", "--profile=" + "0"*32)
    wait_for(first, "ACCEPT 1")
    stop(first)
    human = launch("human", "--probe", "--role=0")
    wait_for(human, "STATE 1 0 (-3.0, -")
    assert "TUNED" not in host[1].read_text()
    duplicate = launch("duplicate", "--probe", "--role=0", "--profile=" + "f"*32)
    wait_for(duplicate, "ERROR Role taken")
    robot = launch("robot", "--probe", "--role=1")
    wait_for(robot, "STATE 3 3")
    wait_for(human, "STATE 3 3")
    stop(robot)
    wait_for(human, "STATE 1 3", 3)
    stranger = launch("stranger", "--probe", "--role=1", "--profile=" + "d"*32)
    wait_for(stranger, "ERROR Role taken")
    returning = launch("rejoin", "--probe", "--role=1")
    wait_for(returning, "STATE 3 3", 3)
    stop(returning)
    returning = launch("instant", "--probe", "--role=1")
    wait_for(returning, "STATE 3 3", 3)
    stop(human)
    stop(returning)
    stop(host)
    restarted = launch("restart", *server)
    wait_for(restarted, "tuned=3")
    for role in range(2):
        client = launch(f"resume{role}", "--probe", f"--role={role}")
        wait_for(client, f"ACCEPT {role} progress=3")
    wait_for(client, "STATE 3 3")


with tempfile.TemporaryDirectory() as directory:
    work = Path(directory)
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    try:
        if os.getenv("PREVIOUS_BUILD"):
            mixed_versions(os.environ["PREVIOUS_BUILD"])
        passage() if os.getenv("STORY") else exercise()
    finally:
        for item in processes:
            stop(item)
        for _, log in processes:
            for line in log.read_text().splitlines():
                if "ERROR:" in line:
                    raise AssertionError((log.name, log.read_text()[-1200:]))
