"""Named floors of the maps the scripts use, so a script can say where it starts and ``where`` can tell the user.

Each floor is a connected run of footholds (from the map's foothold chains): x range, y range of its surface.
"""
from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class Floor:
    name: str
    x_min: int
    x_max: int
    y_min: int
    y_max: int
    how_to_reach: str
    # Other (x_min, x_max, y_min, y_max) areas that count as this floor: small footholds over it that a script's
    # first walk drops off onto it.
    also: tuple[tuple[int, int, int, int], ...] = ()

    def holds(self, x: float, y: float) -> bool:
        # A few px of slack: the character stands on the surface, which slopes between the listed corners.
        areas = ((self.x_min, self.x_max, self.y_min, self.y_max), *self.also)
        return any(x0 - 2 <= x <= x1 + 2 and y0 - 3 <= y <= y1 + 3 for x0, x1, y0, y1 in areas)


# Perion (102000000), from assets_v83/map/map/102000000.tres.
FLOORS = {
    102000000: {
        "ground": Floor("the ground (the bottom of the map, the whole width)", -248, 3038, 1875, 1995,
                        "from the upper floor's right half: python -m sync_test play sync_test/scripts/go_ground.txt; "
                        "from its left half: python -m sync_test play sync_test/scripts/go_ground_from_upper.txt; "
                        "elsewhere drop down",
                        # The steps down either side of the stairs below the x 633 rope's platform.
                        also=((864, 1266, 1699, 1852),)),
        "upper": Floor("the upper wavy floor, left half (x 221-1472)", 221, 1472, 1247, 1317,
                       "from the ground: python -m sync_test play sync_test/scripts/go_upper_floor.txt"),
        "upper_right": Floor("the upper floor, right half (x 1540-2812; a login in Perion starts here)", 1540, 2812,
                             1235, 1295, ""),
    },
}


def floor_at(map_id: int, x: float, y: float) -> Floor | None:
    return next((floor for floor in FLOORS.get(map_id, {}).values() if floor.holds(x, y)), None)


def check_start(map_id: int, floor_key: str, x: float, y: float) -> None:
    """Raises with a plain explanation when (x, y) isn't on the floor a script starts on."""
    floors = FLOORS.get(map_id, {})
    if floor_key not in floors:
        raise ValueError(f"unknown floor {floor_key!r} for map {map_id} (known: {', '.join(floors) or 'none'})")
    wanted = floors[floor_key]
    if wanted.holds(x, y):
        return
    here = floor_at(map_id, x, y)
    where = here.name if here else "no listed floor"
    hint = f" To get there: {wanted.how_to_reach}." if wanted.how_to_reach else ""
    raise RuntimeError(f"the script starts on {wanted.name}, but the character is on {where} "
                       f"(x {x:.0f}, y {y:.0f}).{hint}")
