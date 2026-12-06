#!/usr/bin/env python3
"""Run a Questive game on Sierra's AGI interpreter under GR-DOS in headless
QEMU, and save an authentic screenshot.

    extra/screen/capture.py GAME_DIR INTERP_DIR GR_DOS_IMAGE OUT.png

GAME_DIR is the directory qvc wrote (qvc island.qv -o GAME_DIR).
INTERP_DIR holds the interpreter files of an AGI 2 game you own (SIERRA.COM,
AGI, AGIDATA.OVL, *.OVL, HGC_FONT); they are not part of Questive and are not
committed here.  GR_DOS_IMAGE is a bootable GR-DOS 1.44 MB floppy image.

The game goes on a second floppy, B:, booted from a copy of GR-DOS in A:.
OUT.png is the screen as QEMU dumps it: AGI's 320x200 EGA mode, doubled to
640x400.

Needs qemu-system-i386, mtools and Pillow.  No display is needed: QEMU runs
with -display none and the screen is read with the monitor's screendump
command.
"""

import glob
import os
import shutil
import socket
import subprocess
import sys
import tempfile
import time

from PIL import Image

INTERP = ["SIERRA.COM", "AGI", "AGIDATA.OVL", "HGC_FONT"]

KEYS = {" ": "spc", ":": "shift-semicolon", "\n": "ret"}


def keyname(ch):
    if ch in KEYS:
        return KEYS[ch]
    if ch.isupper():
        return "shift-" + ch.lower()
    return ch


def make_floppy(path, game, interp):
    subprocess.run(["mformat", "-C", "-f", "1440", "-i", path, "::"], check=True)
    files = sorted(glob.glob(os.path.join(game, "*")))
    for name in INTERP:
        files.append(os.path.join(interp, name))
    files += sorted(glob.glob(os.path.join(interp, "*.OVL")))
    files = [f for f in dict.fromkeys(files) if os.path.isfile(f)]
    subprocess.run(["mcopy", "-i", path] + files + ["::"], check=True)


def main(game, interp, image, out):
    work = tempfile.mkdtemp()
    try:
        sock = os.path.join(work, "mon")
        # Boot a copy, so the GR-DOS image is never written to.
        boot = os.path.join(work, "a.img")
        shutil.copyfile(image, boot)
        disk = os.path.join(work, "b.img")
        make_floppy(disk, game, interp)
        qemu = subprocess.Popen([
            "qemu-system-i386", "-display", "none", "-m", "4", "-nic", "none",
            "-drive", f"file={boot},if=floppy,index=0,format=raw",
            "-drive", f"file={disk},if=floppy,index=1,format=raw",
            "-boot", "a", "-vga", "std",
            "-monitor", f"unix:{sock},server,nowait",
        ])
        try:
            for _ in range(50):
                if os.path.exists(sock):
                    break
                time.sleep(0.1)
            mon = socket.socket(socket.AF_UNIX)
            mon.connect(sock)

            def cmd(line):
                mon.sendall((line + "\n").encode())
                time.sleep(0.05)

            time.sleep(8)  # boot, and let AUTOEXEC.BAT finish
            for line in ["b:", "sierra"]:
                for ch in line + "\n":
                    cmd("sendkey " + keyname(ch))
                time.sleep(2)
            time.sleep(8)  # load the game, draw the picture and the message
            ppm = os.path.join(work, "screen.ppm")
            cmd("screendump " + ppm)
            time.sleep(1)
            img = Image.open(ppm).convert("RGB")
            img.save(out, optimize=True)
            print(f"wrote {out} ({img.size[0]}x{img.size[1]})")
        finally:
            qemu.kill()
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    if len(sys.argv) != 5:
        sys.exit(f"usage: {sys.argv[0]} GAME_DIR INTERP_DIR GR_DOS_IMAGE OUT.png")
    main(*sys.argv[1:])
