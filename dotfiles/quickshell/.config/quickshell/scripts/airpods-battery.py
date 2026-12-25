#!/usr/bin/env python3
# Singularity - Quickshell
# ~/.config/quickshell/scripts/airpods-battery.py <MAC>
#
# AirPods battery levels for services/BtBattery.qml, over Apple's AAP on
# L2CAP PSM 0x1001 (no Battery1 over A2DP). One line per update:
#
#   left \t right \t case     (0..100, or -1 when that part isn't reporting)
#
# A channel can open and then stay silent, so one with no battery report
# within REPORT_WAIT seconds is closed and opened again. Exits when the
# channel can't be opened FAILURES times in a row (not an Apple accessory);
# BtBattery stops it when the device disconnects.

import socket
import sys
import time

PSM = 0x1001
HANDSHAKE = bytes.fromhex("00000400010002000000000000000000")
NOTIFY = bytes.fromhex("040004000f00ffffffff")
BATTERY = bytes.fromhex("040004000400")

# component byte -> column; status 0x04 means the part isn't reporting
PARTS = {0x04: 0, 0x02: 1, 0x08: 2}
DISCONNECTED = 0x04

REPORT_WAIT = 3
FAILURES = 6
RETRY_MIN, RETRY_MAX = 2, 30


def levels(packet):
    out = [-1, -1, -1]
    for i in range(packet[6]):
        p = packet[7 + i * 5: 12 + i * 5]
        if len(p) < 5 or p[0] not in PARTS or p[3] == DISCONNECTED:
            continue
        out[PARTS[p[0]]] = min(p[2], 100)
    return out


def listen(s):
    """Print each report until the channel closes or stays silent; whether any came."""
    s.send(HANDSHAKE)
    asked = reported = False
    deadline = time.monotonic() + REPORT_WAIT
    while True:
        s.settimeout(None if reported else max(0.1, deadline - time.monotonic()))
        try:
            d = s.recv(1024)
        except OSError:
            return reported
        if not d:
            return reported
        # asking before the handshake is answered can go unheard
        if not asked:
            s.send(NOTIFY)
            asked = True
        if d.startswith(BATTERY) and len(d) >= 7:
            print("\t".join(map(str, levels(d))), flush=True)
            reported = True


def main():
    mac = sys.argv[1]
    failed = 0
    wait = RETRY_MIN
    while failed < FAILURES:
        reported = False
        with socket.socket(socket.AF_BLUETOOTH, socket.SOCK_SEQPACKET, socket.BTPROTO_L2CAP) as s:
            try:
                s.connect((mac, PSM))
                failed = 0
                reported = listen(s)
            except OSError:
                failed += 1
        if reported:
            wait = RETRY_MIN
        time.sleep(wait)
        wait = min(wait * 2, RETRY_MAX)
    sys.exit(1)


main()
