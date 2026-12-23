#!/usr/bin/env python3
# Singularity - Quickshell
# ~/.config/quickshell/scripts/viz-capture.py <app> [title]
#
# One app's sound for services/Visualizer.qml's cava: raw s16le 44.1 kHz
# stereo on stdout, from the app's running output streams (matched on
# their binary, application or node name). Each is recorded, and the one
# passed on is the stream named after the title (a browser's stream per
# tab) while it makes sound, else the one that made sound last, so
# switching to a muted or silent tab keeps the bars of the tab still
# playing. Streams are looked for again every two seconds, in the
# background, so a slow answer doesn't hold up the sound. Never falls back
# to another app, so a paused player stays silent.

import ctypes
import json
import os
import select
import signal
import subprocess
import sys
import time
from array import array

app = sys.argv[1].lower()
title = sys.argv[2].lower() if len(sys.argv) > 2 else ""

CHUNK = 4096    # bytes read at a time: about 23 ms
LOUD = 64       # a sample past this (of 32767) is sound
HOLD = 1.0      # seconds a stream counts as sounding after its last sound
RESCAN = 2.0
SCAN_LIMIT = 5.0  # seconds before a scan is given up
POLL = 0.25


def die_with_parent():
    ctypes.CDLL(None).prctl(1, signal.SIGTERM)  # PR_SET_PDEATHSIG


class Scan:
    """a pw-dump under way, its output gathered as it comes"""

    def __init__(self, now):
        self.started = now
        self.data = bytearray()
        self.proc = subprocess.Popen(["pw-dump"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                     preexec_fn=die_with_parent)
        self.fd = self.proc.stdout.fileno()

    def read(self):
        """takes what has come; True once that was the last of it"""
        part = os.read(self.fd, 1 << 16)
        self.data += part
        return not part


def running_streams(dump):
    """serial -> its name, for the app's running streams in pw-dump's
    output; None when it isn't whole"""
    try:
        nodes = json.loads(dump)
    except ValueError:
        return None
    found = {}
    for o in nodes:
        info = o.get("info") or {}
        p = info.get("props") or {}
        if p.get("media.class") != "Stream/Output/Audio" or info.get("state") != "running":
            continue
        names = (p.get("application.process.binary"), p.get("application.name"), p.get("node.name"))
        if any(app in str(n).lower() for n in names if n):
            found[p.get("object.serial")] = str(p.get("media.name") or "")
    return found


class Tap:
    def __init__(self, serial, name):
        self.name = name
        self.loud_at = 0.0
        self.rest = b""  # a frame cut short by the last read
        self.proc = subprocess.Popen(
            ["pw-record", "--target", str(serial), "--format", "s16", "--rate", "44100", "--channels", "2",
             "-P", "{ node.dont-fallback = true node.dont-reconnect = true node.name = singularity-viz }",
             "--raw", "-"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, preexec_fn=die_with_parent)
        self.fd = self.proc.stdout.fileno()

    @property
    def titled(self):
        return bool(title) and title in self.name.lower()


leaving = []  # processes told to stop, not yet gone


def stop(source):
    """ends a Tap's or Scan's process without waiting for it"""
    source.proc.terminate()
    source.proc.stdout.close()
    leaving.append(source.proc)


def pick(taps, now, last):
    """the tap to pass on: the titled one while sounding, else the one that
    sounded last; in silence, the last one passed on, so a pause in the
    sound doesn't flip back to a paused tab"""
    sounding = [t for t in taps if now - t.loud_at < HOLD]
    titled = [t for t in sounding if t.titled]
    if titled:
        return titled[0]
    if sounding:
        return max(sounding, key=lambda t: t.loud_at)
    if last in taps:
        return last
    return next((t for t in taps if t.titled), taps[0] if taps else None)


def update(taps, streams):
    """a tap for each running stream, and none for the rest"""
    for serial in [s for s in taps if s not in streams]:
        stop(taps.pop(serial))
    for serial, name in streams.items():
        if serial in taps:
            taps[serial].name = name
        else:
            taps[serial] = Tap(serial, name)


die_with_parent()
taps = {}
scan = None
scanned = -RESCAN  # when the last scan started
chosen = None
try:
    while True:
        now = time.monotonic()
        leaving[:] = [p for p in leaving if p.poll() is None]
        if scan and now - scan.started > SCAN_LIMIT:
            stop(scan)
            scan = None
        if not scan and now - scanned >= RESCAN:
            scanned = now
            scan = Scan(now)
        by_fd = {t.fd: (s, t) for s, t in taps.items()}
        ready = select.select([*by_fd, *([scan.fd] if scan else [])], [], [], POLL)[0]
        now = time.monotonic()
        chosen = pick(list(taps.values()), now, chosen)
        for fd in ready:
            if fd not in by_fd:  # the scan's, dealt with after the sound
                continue
            serial, tap = by_fd[fd]
            data = os.read(fd, CHUNK)
            if not data:  # its stream went away
                stop(taps.pop(serial))
                continue
            data = tap.rest + data
            cut = len(data) // 4 * 4  # whole stereo frames, so a switch keeps them aligned
            data, tap.rest = data[:cut], data[cut:]
            samples = array("h", data)
            if samples and max(max(samples), -min(samples)) > LOUD:
                tap.loud_at = now
            if tap is chosen:
                sys.stdout.buffer.write(data)
                sys.stdout.buffer.flush()
        if scan and scan.fd in ready and scan.read():
            streams = running_streams(scan.data)
            stop(scan)
            scan = None
            if streams is not None:  # a failed scan leaves the taps as they are
                update(taps, streams)
except (BrokenPipeError, KeyboardInterrupt):
    pass
finally:
    for source in [*taps.values(), *([scan] if scan else [])]:
        stop(source)
    for proc in leaving:
        try:
            proc.wait(1)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
