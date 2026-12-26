#!/usr/bin/env python3
"""Generates the site's icons, docs/favicon.ico and docs/images/lighthouse-*.png,
and avatar.png beside this, for the GitHub organization.

They are the lighthouse on Gull Island, from the first room of the tutorial's
adventure.  The largest is cut from that room's picture, beach.agp, as it is
drawn by the script which generated it, with AGI's pixels twice as wide as they
are high.  It is too detailed to be made smaller, so the others are redrawn
from it, a pixel at a time, in the same EGA colours.  The picture is part of
Questive and MIT licensed, and so are these.

    python3 extra/icon/lighthouse.py
    python3 extra/icon/lighthouse.py --preview icons.png  # also writes them enlarged
"""
import argparse
import importlib.util
import struct
import sys
import zlib
from pathlib import Path

DOCS = Path(__file__).resolve().parents[2] / 'docs'
ART = DOCS / 'tutorial/02-a-room-of-your-own/art'

sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location('beach', ART / 'beach.py')
beach = importlib.util.module_from_spec(spec)
spec.loader.exec_module(beach)

CLEAR = None
COLOURS = {'.': CLEAR, 'K': beach.BLACK, 'R': beach.RED, 'Y': beach.YELLOW, 'W': beach.WHITE,
           'D': beach.DARK_GREY, 'G': beach.GREEN}

# The left halves, as the lighthouse is symmetrical.
SMALL = """
    .......R
    .....RRR
    ...RRRRR
    .....KYY
    .....KYY
    ..KKKKKK
    ....DWWW
    ....DRRR
    ....DRRR
    ....DWWW
    ....DRRR
    ....DRRR
    ....DWWK
    ....DWWK
    ..GGGGGG
    GGGGGGGG
"""
MEDIUM = """
    ...............R
    .............RRR
    ...........RRRRR
    .........RRRRRRR
    .......RRRRRRRRR
    ..........KYYYYY
    ..........KYYYYY
    ..........KYYYYY
    ..........KYYYYY
    ....KKKKKKKKKKKK
    ........DWWWWWWW
    ........DWWWWWWW
    ........DRRRRRRR
    ........DRRRRRRR
    ........DRRRRRRR
    ........DWWWWWWW
    ........DWWWWWWW
    ........DWWWWWWW
    ........DRRRRRRR
    ........DRRRRRRR
    ........DRRRRRRR
    ........DWWWWWWW
    ........DWWWWWWW
    ........DWWWWKKK
    ........DWWWWKKK
    ........DWWWWKKK
    ........DWWWWKKK
    ........DWWWWKKK
    .....GGGGGGGGGGG
    ...GGGGGGGGGGGGG
    .GGGGGGGGGGGGGGG
    GGGGGGGGGGGGGGGG
"""


def drawn(text):
    return [[COLOURS[c] for c in row + row[::-1]] for row in text.split()]


def cut():
    """The lighthouse in the picture, on a piece of its headland."""
    size = 48
    left, right, top, bottom = 127, 144, 7, 45
    screen = beach.render((ART / 'beach.agp').read_bytes())
    icon = []
    for y in range(top, bottom + 1):
        # all that is behind it is sky
        row = [CLEAR if c == beach.LIGHT_CYAN else c for c in screen[y][left:right + 1] for _ in range(2)]
        margin = (size - len(row)) // 2
        icon.append([CLEAR] * margin + row + [CLEAR] * margin)
    for margin in (9, 6, 4, 2, 1, 0):
        icon.append([CLEAR] * margin + [beach.GREEN] * (size - 2 * margin) + [CLEAR] * margin)
    space = size - len(icon)
    return [[CLEAR] * size for _ in range(space - space // 2)] + icon + [[CLEAR] * size for _ in range(space // 2)]


def avatar(scale=20):
    """The lighthouse as it is in the picture, with the sky and headland around it."""
    left, top, size = 124, 4, 48
    screen = beach.render((ART / 'beach.agp').read_bytes())
    return [[c for c in screen[y][left:left + size // 2] for _ in range(2 * scale)]
            for y in range(top, top + size) for _ in range(scale)]


def png(pixels):
    def chunk(kind, body):
        return struct.pack('>I', len(body)) + kind + body + struct.pack('>I', zlib.crc32(kind + body))

    rows = b''.join(b'\0' + b''.join(bytes(4) if c is CLEAR else bytes([*beach.PALETTE[c], 255]) for c in row) for row in pixels)
    header = struct.pack('>IIBBBBB', len(pixels[0]), len(pixels), 8, 6, 0, 0, 0)
    return b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', header) + chunk(b'IDAT', zlib.compress(rows, 9)) + chunk(b'IEND', b'')


def ico(images):
    """An icon file of { size: PNG }."""
    entries, at = b'', 6 + 16 * len(images)
    for size, data in images.items():
        entries += struct.pack('<BBBBHHII', size, size, 0, 0, 1, 32, len(data), at)
        at += len(data)
    return struct.pack('<HHH', 0, 1, len(images)) + entries + b''.join(images.values())


def preview(icons):
    """Each at its own size and enlarged, on a light and on a dark background."""
    rows = []
    for background in (beach.WHITE, beach.BLACK):
        band = [[background] * 780 for _ in range(212)]
        x = 10
        for icon in icons:
            for scale in (1, 192 // len(icon)):
                for y in range(len(icon) * scale):
                    for dx in range(len(icon) * scale):
                        c = icon[y // scale][dx // scale]
                        if c is not CLEAR:
                            band[10 + y][x + dx] = c
                x += len(icon) * scale + 14
        rows += band
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--preview', type=Path, help='also write a PNG of them enlarged')
    args = parser.parse_args()
    icons = [drawn(SMALL), drawn(MEDIUM), cut()]
    images = {len(icon): png(icon) for icon in icons}
    for size, data in images.items():
        (DOCS / f'images/lighthouse-{size}.png').write_bytes(data)
    (DOCS / 'favicon.ico').write_bytes(ico(images))
    Path(__file__).with_name('avatar.png').write_bytes(png(avatar()))
    if args.preview:
        args.preview.write_bytes(png(preview(icons)))


if __name__ == '__main__':
    main()
