#!/usr/bin/env python3
"""Stands between two copies of the game and makes the connection worse, to test matches over a poor line.

    python3 tools/bad_line.py --listen 47900 --delay 60 --jitter 30 --loss 3

Then join 127.0.0.1:47900. The delay counts each way. It stops by itself after --seconds.
"""
import argparse, heapq, random, select, socket, time

p = argparse.ArgumentParser()
p.add_argument("--listen", type=int, default=47900)
p.add_argument("--to", type=int, default=47810)
p.add_argument("--delay", type=float, default=60, help="milliseconds each way")
p.add_argument("--jitter", type=float, default=30, help="up to this many milliseconds more")
p.add_argument("--loss", type=float, default=3, help="percent of packets that vanish")
p.add_argument("--seconds", type=float, default=100)
a = p.parse_args()

rng = random.Random(7)
front = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
front.bind(("127.0.0.1", a.listen))
ways = {}  # guest address -> the socket that speaks to the host for them
homes = {}
queue, n, lost, end = [], 0, 0, time.monotonic() + a.seconds
while time.monotonic() < end:
    wait = max(0.0, min(0.05, queue[0][0] - time.monotonic())) if queue else 0.05
    for s in select.select([front, *homes], [], [], wait)[0]:
        try:
            data, who = s.recvfrom(65535)
        except ConnectionError:
            continue
        if s is front:
            if who not in ways:
                ways[who] = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                ways[who].bind(("127.0.0.1", 0))
                homes[ways[who]] = who
            out, to = ways[who], ("127.0.0.1", a.to)
        else:
            out, to = front, homes[s]
        n += 1
        if rng.random() * 100 < a.loss:
            lost += 1
            continue
        heapq.heappush(queue, (time.monotonic() + (a.delay + rng.random() * a.jitter) / 1000, n, out, data, to))
    while queue and queue[0][0] <= time.monotonic():
        _, _, out, data, to = heapq.heappop(queue)
        try:
            out.sendto(data, to)
        except OSError:
            pass
print(f"{n} packets, {lost} lost on purpose")
