#!/usr/bin/env python3
# Singularity - Quickshell
# ~/.config/quickshell/scripts/headset-dial.py
#
# The ChatMix dial of an Arctis Nova 7 for services/Channels.qml, heard
# rather than polled: the dongle sends a report (0x45, game, chat; each
# 0..100) on one of its HID interfaces as the dial turns. One line per
# change, on headsetcontrol's scale:
#
#   level     (0 all Game .. 128 all Chat, 64 even)
#
# Exits 1 with no such dongle (or none readable), 0 when it goes away.

import os
import select
import sys

VENDOR = 0x1038
# the Nova 7 family as headsetcontrol lists it (not the 7P, which has no dial)
PRODUCTS = {0x2202, 0x22A1, 0x227E, 0x2206, 0x2258, 0x229E, 0x22AD,
            0x223A, 0x22A9, 0x227A, 0x22A4, 0x22A5}
DIAL = 0x45


def nodes():
    for name in sorted(os.listdir("/sys/class/hidraw")):
        try:
            with open(f"/sys/class/hidraw/{name}/device/uevent") as f:
                hid = dict(line.rstrip("\n").split("=", 1) for line in f if "=" in line)
        except OSError:
            continue
        # HID_ID=0003:00001038:000022A1
        parts = hid.get("HID_ID", "").split(":")
        if len(parts) == 3 and int(parts[1], 16) == VENDOR and int(parts[2], 16) in PRODUCTS:
            yield "/dev/" + name


def level(game, chat):
    # headsetcontrol's map(): integer steps of 64/100 each way from 64
    return 64 - (game * 64 // 100 - chat * 64 // 100)


def main():
    fds = []
    for path in nodes():
        try:
            fds.append(os.open(path, os.O_RDONLY))
        except OSError:
            pass
    if not fds:
        sys.exit(1)
    last = None
    while True:
        ready, _, _ = select.select(fds, [], [])
        for fd in ready:
            try:
                d = os.read(fd, 64)
            except OSError:
                return
            if not d:
                return
            if len(d) >= 3 and d[0] == DIAL and d[1] <= 100 and d[2] <= 100:
                v = level(d[1], d[2])
                if v != last:
                    last = v
                    print(v, flush=True)


if __name__ == "__main__":
    main()
