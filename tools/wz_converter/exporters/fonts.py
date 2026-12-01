"""Exports the UI's text fonts as BMFont files Godot imports as fonts: the glyphs Windows GDI draws, as the client
gets them (decomp/spec/ui.md "Fonts": Arial, aliased in Classic World; a few texts, like the inventory's mesos,
are Tahoma)."""
from __future__ import annotations

import numpy as np
from PIL import Image

from ..gdi_font import GdiFont
from .common import ExportContext

# Latin-1, like the balloon glyphs, plus Windows-1252's extras (curly quotes, dashes, the ellipsis …): game texts use
# them ("Let’s" in quest text; the client draws them with GDI).
CP1252_EXTRAS = "€‚ƒ„…†‡ˆ‰Š‹ŒŽ‘’“”•–—˜™š›œžŸ"
GLYPH_RANGE = [*range(32, 256), *map(ord, CP1252_EXTRAS)]
GLYPH_PAD = 8
ATLAS_WIDTH = 256


def export_ui_font(context: ExportContext, face: str, size: int, bold: bool, quality: str, suffix: str = "") -> str:
    """Writes ``ui/fonts/<face>_<size>[_bold][suffix].fnt`` (face in lower case) and its atlas PNG: every Latin-1
    character drawn alone by GDI (``quality``: "nonantialiased" for Classic World) in white, its advance the plain
    text width (decomp/spec/ui.md 18), so a Godot Label sets text the way the client does."""
    name = f"{face.lower()}_{size}{'_bold' if bold else ''}{suffix}"
    font = GdiFont(face, -size, quality, bold=bold, canvas_width=96)
    metrics = font.metrics()
    glyphs = []
    try:
        for code in GLYPH_RANGE:
            char = chr(code)
            # A glyph with a negative A width is drawn from the pen and advances that much further (ui-drawing.md
            # "Glyph advance (negative A width)": every client text).
            overhang = font.overhang(char)
            advance = font.text_width(char) + overhang
            pixels = font.draw(char, (0, 0, 0), (255, 255, 255), GLYPH_PAD + overhang)
            coverage = 255 - pixels[:, :, 2].astype(np.int32)
            columns = np.nonzero(coverage.any(axis=0))[0]
            rows = np.nonzero(coverage.any(axis=1))[0]
            if columns.size == 0:
                glyphs.append((code, None, 0, 0, advance))
                continue
            left, right = int(columns[0]), int(columns[-1]) + 1
            # The client's glyph cache clips each glyph to its cell: ink reaching right of the advance (Arial 12's
            # "f" hook, on live CW screenshots) isn't drawn.
            right = min(right, GLYPH_PAD + advance + max(GLYPH_PAD - left, 0))
            top, bottom = int(rows[0]), int(rows[-1]) + 1
            rgba = np.full((bottom - top, right - left, 4), 255, dtype=np.uint8)
            rgba[:, :, 3] = coverage[top:bottom, left:right].clip(0, 255).astype(np.uint8)
            glyphs.append((code, rgba, left - GLYPH_PAD, top, advance))
    finally:
        font.close()
    placed, x, y, row_height = [], 0, 0, 0
    for code, rgba, x_offset, y_offset, advance in glyphs:
        if rgba is None:
            placed.append((code, 0, 0, 0, 0, 0, 0, advance))
            continue
        height, width = rgba.shape[:2]
        if x + width > ATLAS_WIDTH:
            x, y, row_height = 0, y + row_height + 1, 0
        placed.append((code, x, y, width, height, x_offset, y_offset, advance))
        x += width + 1
        row_height = max(row_height, height)
    atlas = np.zeros((y + row_height + 1, ATLAS_WIDTH, 4), dtype=np.uint8)
    for (code, rgba, *_), (_, gx, gy, width, height, *_rest) in zip(glyphs, placed):
        if rgba is not None:
            atlas[gy:gy + height, gx:gx + width] = rgba
    png = context.file_path(f"ui/fonts/{name}.png")
    png.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(atlas, "RGBA").save(png)
    context.written.append(png)
    lines = [
        f'info face="{face}" size={size} bold={int(bold)} italic=0 charset="" unicode=1 stretchH=100 '
        f'smooth=0 aa=1 padding=0,0,0,0 spacing=1,1',
        f"common lineHeight={metrics.tmHeight} base={metrics.tmAscent} scaleW={ATLAS_WIDTH} "
        f"scaleH={atlas.shape[0]} pages=1 packed=0",
        f'page id=0 file="{name}.png"',
        f"chars count={len(placed)}",
    ]
    for code, gx, gy, width, height, x_offset, y_offset, advance in placed:
        lines.append(f"char id={code} x={gx} y={gy} width={width} height={height} xoffset={x_offset} "
                     f"yoffset={y_offset} xadvance={advance} page=0 chnl=15")
    target = context.file_path(f"ui/fonts/{name}.fnt")
    target.write_text("\n".join(lines) + "\n", encoding="utf-8")
    context.written.append(target)
    return context.res_path(f"ui/fonts/{name}.fnt")
