#!/usr/bin/env python3
"""Draws every Keyrate icon SVG: white keycaps on an orange to red tile, one blue key (the one you miss)."""
import pathlib, sys
root = pathlib.Path(__file__).resolve().parent.parent

KEYS = [(161, 250), (345, 250), (529, 250), (713, 250), (253, 442), (621, 442)]

def cap(x, y, w, h, face, lip, r=34, d=26):
    return (f'<rect x="{x}" y="{y+d}" width="{w}" height="{h}" rx="{r}" fill="{lip}"/>'
            f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{face}"/>')

def glyph():
    keys = ''.join(cap(x, y, 150, 150, '#fff', '#c9301f') for x, y in KEYS)
    keys += cap(345, 634, 518, 100, '#fff', '#c9301f')
    # the missed key: blue, a little bigger, lifted
    return keys + cap(425, 432, 174, 174, '#0074d9', '#00427c', 40, 34)

def svg(body, tile=None):
    bg = ''
    if tile is not None:
        bg = ('<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ff9a2e"/>'
              '<stop offset="1" stop-color="#ff4136"/></linearGradient></defs>'
              f'<rect x="{tile[0]}" y="{tile[0]}" width="{tile[1]}" height="{tile[1]}" rx="{tile[2]}" fill="url(#g)"/>')
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">{bg}{body}</svg>'

rounded = svg(glyph(), (0, 1024, 228))
for p in ('web/icon.svg', 'web/favicon.svg', 'web/brand/icon-tile.svg'):
    (root / p).write_text(rounded)
if len(sys.argv) > 1:  # sources for the PNGs, rendered by scripts/icon.swift
    out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    (out / 'rounded.svg').write_text(rounded)
    (out / 'square.svg').write_text(svg(glyph(), (0, 1024, 0)))
    (out / 'glyph.svg').write_text(svg(glyph()))
    # the Mac tile sits on Apple's 824 point grid
    (out / 'mac.svg').write_text(svg(f'<g transform="translate(100 100) scale(.8047)">{glyph()}</g>', (100, 824, 186)))
