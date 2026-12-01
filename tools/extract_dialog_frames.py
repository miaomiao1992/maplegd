"""Pulls one image per NPC dialog page out of CW screen recordings.

    python tools/extract_dialog_frames.py "C:/Users/user/Videos/cw scripts/606" [--fps 10]

For each video in the folder (or a single video), it samples frames with ffmpeg, finds the NPC dialog by its text
panel (the flat #F3F3F3 box CW's UtilDlgEx draws), waits until the panel's text has stopped changing (the text types
out letter by letter), and saves the whole dialog once per new page into <folder>/pages/<video name>/NN.png (each page's
cleanest frame: fully typed, the dialog fully open, the least text under the cursor), with an index.txt of the order
the pages showed in (a page shown again, like a menu returned to, is listed again). The mouse cursor and the game animating behind the dialog are ignored: only the text's
dark pixels inside the panel count.
"""

import argparse
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

VIDEO_SUFFIXES = {".mkv", ".mp4", ".mov", ".webm", ".avi"}
# The text panel's flat fill and how far a compressed video may stray from it.
PANEL_RGB = np.array([243, 243, 243])
PANEL_TOLERANCE = 6
# The panel is at least this big (1x UI; the 2x UI's is twice that).
PANEL_MIN_SIZE = (200, 60)
# The dialog around the panel: the portrait to the left, the frame and buttons around (1x UI pixels).
DIALOG_MARGIN = (160, 30, 30, 60)  # left, top, right, bottom
# Text pixels: darker than this on the panel (gray #333-ish text, blue/red highlights).
TEXT_LEVEL = 200
# The mouse cursor's outline is darker than any dialog text (text bottoms out near 80): its box, grown a little, is
# left out of the text.
CURSOR_LEVEL = 72
CURSOR_PAD = 8
CURSOR_SIZE = 32
# The text signature: 8 px cells over a fixed area from the panel's top-left (so a panel that grows lines up). Two
# frames show the same page when they differ in at most this share of their text cells (and a few cells of noise);
# a frame is still when at most STILL_CELLS differ (typing out changes a few cells a sample).
CELL = 8
SIGNATURE_SIZE = (344, 200)
PAGE_CHANGE = 0.1
NOISE_CELLS = 3
STILL_CELLS = 1
# A page is kept once its text has held still this many samples (it types out first).
STABLE_SAMPLES = 2


def find_panel(frame: np.ndarray):
    """The panel's bounding box (x0, y0, x1, y1) in [frame], or None."""
    near = np.all(np.abs(frame.astype(np.int16) - PANEL_RGB) <= PANEL_TOLERANCE, axis=2)
    rows = near.sum(axis=1)
    cols = near.sum(axis=0)
    ys = np.nonzero(rows >= PANEL_MIN_SIZE[0] * 0.6)[0]
    xs = np.nonzero(cols >= PANEL_MIN_SIZE[1] * 0.6)[0]
    if len(ys) < PANEL_MIN_SIZE[1] or len(xs) < PANEL_MIN_SIZE[0]:
        return None
    # The longest run of panel rows and columns (other light areas are smaller).
    return _longest_run(xs)[0], _longest_run(ys)[0], _longest_run(xs)[1], _longest_run(ys)[1]


def _longest_run(values: np.ndarray):
    best = (values[0], values[0])
    start = values[0]
    previous = values[0]
    for value in values[1:]:
        if value > previous + 3:
            if previous - start > best[1] - best[0]:
                best = (start, previous)
            start = value
        previous = value
    if previous - start > best[1] - best[0]:
        best = (start, previous)
    return int(best[0]), int(best[1]) + 1


def signature(frame: np.ndarray, panel):
    """The panel's text as a grid of booleans (a cell is on when it holds text pixels), and how much text the mouse
    cursor covers (its box's text pixels beyond the cursor's own outline; lower is a cleaner frame)."""
    x0, y0, x1, y1 = panel
    gray = frame[y0:y1, x0:x1].mean(axis=2)
    text = gray < TEXT_LEVEL
    covered = 0
    hidden = np.zeros(text.shape, dtype=bool)
    cursor_y, cursor_x = np.nonzero(gray < CURSOR_LEVEL)
    # The cursor is one small blob: the dark pixels near their median (a stray dark pixel elsewhere isn't it).
    if len(cursor_y):
        near = (np.abs(cursor_y - np.median(cursor_y)) <= CURSOR_SIZE) & (np.abs(cursor_x - np.median(cursor_x)) <= CURSOR_SIZE)
        cursor_y, cursor_x = cursor_y[near], cursor_x[near]
    if len(cursor_y):
        box = (
            slice(max(0, cursor_y.min() - CURSOR_PAD), cursor_y.max() + CURSOR_PAD),
            slice(max(0, cursor_x.min() - CURSOR_PAD), cursor_x.max() + CURSOR_PAD),
        )
        covered = int(text[box].sum()) - len(cursor_y)
        text[box] = False
        hidden[box] = True
    rows, cols = SIGNATURE_SIZE[1] // CELL, SIGNATURE_SIZE[0] // CELL

    def to_cells(pixels: np.ndarray) -> np.ndarray:
        area = np.zeros(SIGNATURE_SIZE[::-1], dtype=bool)
        h, w = min(pixels.shape[0], SIGNATURE_SIZE[1]), min(pixels.shape[1], SIGNATURE_SIZE[0])
        area[:h, :w] = pixels[:h, :w]
        return area[: rows * CELL, : cols * CELL].reshape(rows, CELL, cols, CELL).mean(axis=(1, 3))

    # 1 text, 0 blank, -1 under the cursor (unknown: left out of every comparison).
    cells = (to_cells(text) > 0.02).astype(np.int8)
    cells[to_cells(hidden) > 0] = -1
    return cells, covered


def _known(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    return (a >= 0) & (b >= 0)


def mismatches(a: np.ndarray, b: np.ndarray) -> int:
    """Cells that differ where both frames can see the panel."""
    return int(np.sum((a != b) & _known(a, b)))


def differs(a: np.ndarray, b: np.ndarray) -> bool:
    """Whether [a] and [b] show different pages."""
    allowed = max(NOISE_CELLS, PAGE_CHANGE * max(int((a == 1).sum()), int((b == 1).sum())))
    return a.shape != b.shape or mismatches(a, b) > allowed


def grows_from(new: np.ndarray, old: np.ndarray) -> bool:
    """Whether [new] is [old]'s page typed further. Text types out line by line, so every row [old] had finished stays
    the same, its last row only grows, and the rest is new below it."""
    if new.shape != old.shape:
        return False
    rows = np.nonzero((old == 1).any(axis=1))[0]
    if len(rows) == 0:
        return True
    last = rows[-1]
    if mismatches(new[:last], old[:last]) > NOISE_CELLS:
        return False
    had = (old[last] == 1) & (new[last] >= 0)
    return (not had.any() or np.mean(new[last][had] == 1) >= 0.9) and (new == 1).sum() >= (old == 1).sum()


class Page:
    def __init__(self, sig: np.ndarray, image: Image.Image, covered: int, height: int, time: float):
        self.sig = sig
        self.image = image
        self.covered = covered
        self.height = height
        self.time = time

    def matches(self, sig: np.ndarray) -> bool:
        return not differs(sig, self.sig) or grows_from(sig, self.sig)

    def offer(self, sig: np.ndarray, image: Image.Image, covered: int, height: int) -> None:
        """Keeps the better frame of this page: more of its text typed out, a fully opened dialog, or less text
        under the cursor."""
        more_text = grows_from(sig, self.sig) and (sig == 1).sum() > (self.sig == 1).sum()
        if more_text or height > self.height or (height == self.height and covered < self.covered):
            if more_text:
                self.sig = sig
            self.image, self.covered, self.height = image, covered, max(height, self.height)


def extract(video: Path, out_dir: Path, fps: int) -> int:
    out_dir.mkdir(parents=True, exist_ok=True)
    for old in out_dir.glob("*.png"):
        old.unlink()
    temp = Path(tempfile.mkdtemp(prefix="dialog_frames_"))
    try:
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-i", str(video), "-vf", f"fps={fps}", str(temp / "%05d.png")],
            check=True,
        )
        pages: list[Page] = []
        # The order the pages showed in: [page index, time]; a page shown again (a branch back to a menu) repeats.
        shown: list[list] = []
        previous = None
        previous_panel = None
        still = 0
        for index, path in enumerate(sorted(temp.glob("*.png"))):
            frame = np.asarray(Image.open(path).convert("RGB"))
            panel = find_panel(frame)
            if panel is None:
                previous, previous_panel, still = None, None, 0
                continue
            sig, covered = signature(frame, panel)
            # Still: the same text in a dialog of the same size (not one still opening or growing).
            steady = previous is not None and mismatches(sig, previous) <= STILL_CELLS and panel == previous_panel
            still = still + 1 if steady else 0
            previous, previous_panel = sig, panel
            if still < STABLE_SAMPLES - 1:
                continue
            x0, y0, x1, y1 = panel
            h, w = frame.shape[:2]
            box = (
                max(0, x0 - DIALOG_MARGIN[0]),
                max(0, y0 - DIALOG_MARGIN[1]),
                min(w, x1 + DIALOG_MARGIN[2]),
                min(h, y1 + DIALOG_MARGIN[3]),
            )
            image = Image.fromarray(frame).crop(box)
            current = shown[-1][0] if shown else -1
            if current >= 0 and pages[current].matches(sig):
                pages[current].offer(sig, image, covered, y1 - y0)
                continue
            # An earlier page shown again (back to a menu) matches as a whole, not as text still typing out.
            match = next((k for k, page in enumerate(pages) if not differs(sig, page.sig)), -1)
            if match < 0:
                pages.append(Page(sig, image, covered, y1 - y0, index / fps))
                match = len(pages) - 1
            else:
                pages[match].offer(sig, image, covered, y1 - y0)
            shown.append([match, index / fps])
        for number, page in enumerate(pages, 1):
            page.image.save(out_dir / f"{number:02d}.png")
        lines = [f"{page + 1:02d}.png\t{time:.1f}s" for page, time in shown]
        (out_dir / "index.txt").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
        return len(pages)
    finally:
        shutil.rmtree(temp, ignore_errors=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("source", help="a video, or a folder of videos")
    parser.add_argument("--fps", type=int, default=10, help="frames sampled per second (default 10)")
    args = parser.parse_args()
    source = Path(args.source)
    videos = [source] if source.is_file() else sorted(p for p in source.iterdir() if p.suffix.lower() in VIDEO_SUFFIXES)
    if not videos:
        sys.exit(f"No videos in {source}")
    root = (source.parent if source.is_file() else source) / "pages"
    for video in videos:
        count = extract(video, root / video.stem, args.fps)
        print(f"{video.name}: {count} pages -> {root / video.stem}")


if __name__ == "__main__":
    main()
