"""Packs a resource's images into atlas pages (sprite sheets) so each converted resource writes one or a few PNGs
instead of one per frame.

Every image keeps its exact pixels. A 1-pixel border around each one repeats its edge pixels (like a standalone
texture's clamped edge), so even filtered or scaled drawing never samples a neighbor.
"""
from __future__ import annotations

import math
from dataclasses import dataclass

from PIL import Image

# Pages grow up to this size; a bigger image gets a page of its own.
MAX_PAGE_SIZE = 4096
# Edge pixels repeated around each image.
EXTRUDE = 1


@dataclass
class Placement:
    page: int
    x: int
    y: int
    width: int
    height: int


@dataclass
class _Shelf:
    y: int
    height: int
    x: int


def _extruded(image: Image.Image) -> Image.Image:
    """``image`` with its outermost rows and columns repeated ``EXTRUDE`` times around it."""
    width, height = image.size
    result = Image.new("RGBA", (width + 2 * EXTRUDE, height + 2 * EXTRUDE))
    result.paste(image, (EXTRUDE, EXTRUDE))
    if width == 0 or height == 0:
        return result
    for offset in range(EXTRUDE):
        result.paste(image.crop((0, 0, width, 1)), (EXTRUDE, offset))
        result.paste(image.crop((0, height - 1, width, height)), (EXTRUDE, EXTRUDE + height + offset))
    for offset in range(EXTRUDE):
        result.paste(result.crop((EXTRUDE, 0, EXTRUDE + 1, height + 2 * EXTRUDE)), (offset, 0))
        result.paste(result.crop((EXTRUDE + width - 1, 0, EXTRUDE + width, height + 2 * EXTRUDE)),
                     (EXTRUDE + width + offset, 0))
    return result


def pack(images: list[Image.Image]) -> tuple[list[Image.Image], list[Placement]]:
    """Packs ``images`` (in this order, deterministically) into pages; returns the pages and where each image went
    (the region of its own pixels, without the border)."""
    sizes = [(image.width + 2 * EXTRUDE, image.height + 2 * EXTRUDE) for image in images]
    area = sum(width * height for width, height in sizes)
    widest = max((width for width, _ in sizes), default=1)
    page_width = min(max(math.ceil(math.sqrt(area * 1.15)), widest), MAX_PAGE_SIZE)
    # Shelf packing, tallest first.
    order = sorted(range(len(images)), key=lambda index: (-sizes[index][1], -sizes[index][0], index))
    placements: list[Placement | None] = [None] * len(images)
    page_sizes: list[list[int]] = []
    shelves: list[_Shelf] = []
    page = -1
    for index in order:
        width, height = sizes[index]
        if width > page_width or height > MAX_PAGE_SIZE:
            # Too big for a shared page.
            page_sizes.append([width, height])
            placements[index] = Placement(len(page_sizes) - 1, EXTRUDE, EXTRUDE, images[index].width,
                                          images[index].height)
            continue
        shelf = next((shelf for shelf in shelves if shelf.height >= height and shelf.x + width <= page_width), None)
        if shelf is None:
            top = shelves[-1].y + shelves[-1].height if shelves else 0
            if page < 0 or top + height > MAX_PAGE_SIZE:
                page_sizes.append([0, 0])
                page = len(page_sizes) - 1
                shelves = []
                top = 0
            shelf = _Shelf(top, height, 0)
            shelves.append(shelf)
        placements[index] = Placement(page, shelf.x + EXTRUDE, shelf.y + EXTRUDE, images[index].width,
                                      images[index].height)
        shelf.x += width
        page_sizes[page][0] = max(page_sizes[page][0], shelf.x)
        page_sizes[page][1] = max(page_sizes[page][1], shelf.y + shelf.height)
    pages = [Image.new("RGBA", (max(width, 1), max(height, 1))) for width, height in page_sizes]
    for image, placement in zip(images, placements):
        pages[placement.page].paste(_extruded(image.convert("RGBA")), (placement.x - EXTRUDE, placement.y - EXTRUDE))
    return pages, placements
