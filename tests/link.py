"""Bidirectional lossy UDP relay confined to a single local client/server pair."""
import heapq
import random
import select
import socket
import threading
import time


class Link(threading.Thread):
    def __init__(self, server_port):
        super().__init__(daemon=True)
        self.server = ("127.0.0.1", server_port)
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.sock.bind(("127.0.0.1", 0))
        self.port = self.sock.getsockname()[1]
        self.lost = 0

    def run(self):
        rng = random.Random(6214)
        queue = []
        client = None
        while True:
            while queue and queue[0][0] <= time.monotonic():
                _, data, target = heapq.heappop(queue)
                self.sock.sendto(data, target)
            if not select.select([self.sock], [], [], 0.003)[0]:
                continue
            data, sender = self.sock.recvfrom(65535)
            if sender != self.server:
                client = sender
            if rng.random() < 0.035:
                self.lost += 1
                continue
            destination = self.server if sender == client else client
            if destination:
                heapq.heappush(queue, (time.monotonic() + rng.uniform(.008, .035), data, destination))
