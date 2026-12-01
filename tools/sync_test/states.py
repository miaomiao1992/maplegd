"""What a recording holds per client update and per drawn frame."""
from __future__ import annotations

from dataclasses import asdict, dataclass


@dataclass
class TickState:
    tick: int
    update_time: int
    x: float
    y: float
    vx: float
    vy: float
    previous_x: float
    previous_y: float
    foothold: int
    ladder: int
    move_action: int
    input_x: int
    input_y: int
    jump_request: int

    def to_json(self) -> dict:
        data = asdict(self)
        for extra in ("shown_position", "shown_previous", "group", "hit_timer", "impact", "alert", "attack_random",
                      "user_action", "character_random", "flash_counter", "walk_speed"):
            if hasattr(self, extra):
                data[extra] = getattr(self, extra)
        return data


@dataclass
class FrameState:
    time: int
    update_time: int
    tick: int
    origin: tuple[int, int]
    center: tuple[int, int]
    loose: tuple[float, float, int] | None

    def to_json(self) -> dict:
        return asdict(self)
