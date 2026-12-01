"""Runs a movement script against the client while logging every update tick and drawn frame.

Scripts are sequential steps, one per line (``#`` starts a comment). Steps that wait on the character read its
live state, so a script can steer it to places regardless of small timing differences:

* ``press <key>`` / ``release <key>``: hold or let go of a key (``left right up down jump attack elixir``)
* ``tap <key> [ms]``: press, wait (default 60 ms), release
* ``jump``: ``tap jump``
* ``hold <key> <ms>``: hold a key for a while with keyboard autorepeat, like a person holding it
* ``repeat_on <key>`` / ``repeat_off <key>``: start / stop holding a key with autorepeat while later steps run
* ``wait <ms>``
* ``walk_to <x>``: hold the arrow toward x until the character reaches it, then let go
* ``run_to <x>``: like ``walk_to`` but keeps the arrow held afterwards
* ``step_to <x>``: stop within ``STEP_TOLERANCE`` px of x: walk close, let the slide end, then nudge with one-tick
  taps (``walk_to`` overshoots by the slide, ~17 px at 150 px/s)
* ``wait_ground`` / ``wait_air`` / ``wait_ladder``: until standing on a foothold / airborne / climbing
* ``wait_still``: until standing with no speed
* ``wait_falling``: until moving downwards
* ``release_all``
* ``log <text>``: progress message
* ``chat <text>``: type a chat line (e.g. a server command like ``!spawn 100100 3``)
* ``walk_to_mob <template id> <offset>``: like ``walk_to``, to [offset] px from a tracked mob of that template
* ``walk_beside_mob <template id> <dx>``: like ``walk_to_mob``, to the mob's x + dx (a fixed side of it)
* ``start_floor <floor>``: where the script must start (a key of ``floors.FLOORS``); checked before recording
* ``track_mobs <template id>``: start recording the mobs that appeared since the last scan, as that template
  (0 marks the mobs found as ones to ignore, e.g. leftovers before spawning)

Every wait gives up after ``TIMEOUT_MS`` and moves on, so one missed platform doesn't stall the run.
"""
from __future__ import annotations

import time
from dataclasses import dataclass
from pathlib import Path

from .states import TickState
from .v83 import V83Client
from .process import KEYS, RemoteProcess, keyboard_repeat, send_chat, send_key

TIMEOUT_MS = 8000
STEP_TOLERANCE = 2
STEP_RELEASE_DISTANCE = 25     # px from the target at which step_to lets go of a full-speed walk
STEP_TAP_MS = 30
WALK_TIMEOUT_MS = 60000


@dataclass
class Step:
    line: int
    command: str
    args: list[str]


def parse_script(path: Path) -> list[Step]:
    steps: list[Step] = []
    for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        words = raw.split("#", 1)[0].split()
        if not words:
            continue
        command, args = words[0], words[1:]
        known = {"press": 1, "release": 1, "tap": None, "jump": 0, "hold": 2, "repeat_on": 1, "repeat_off": 1, "wait": 1, "walk_to": 1, "run_to": 1,
                 "wait_ground": 0, "wait_air": 0, "wait_ladder": 0, "wait_still": 0, "wait_falling": 0,
                 "release_all": 0, "log": None, "chat": None, "track_mobs": 1, "walk_to_mob": 2,
                 "walk_beside_mob": 2, "start_floor": 1, "step_to": 1}
        if command not in known or (known[command] is not None and len(args) != known[command]) \
                or (command in ("press", "release", "tap", "hold", "repeat_on", "repeat_off")
                    and (not args or args[0] not in KEYS)):
            raise ValueError(f"{path}:{number}: cannot read {raw.strip()!r}")
        steps.append(Step(number, command, args))
    return steps


class Runner:
    """Executes steps against the live state; [method poll] is called continuously by the recorder."""

    def __init__(self, steps: list[Step], log, client=None, mobs: dict | None = None) -> None:
        self.client = client
        self.mobs = mobs if mobs is not None else {}
        self.mob_owners: dict[int, int] = {}
        self.steps = steps
        self.index = 0
        self.held: set[str] = set()
        self.sent: list[dict] = []
        self.log = log
        self._step_started = 0.0
        self._phase = 0
        self.repeat_delay, self.repeat_period = keyboard_repeat()
        self._repeating: dict[str, float] = {}

    @property
    def done(self) -> bool:
        return self.index >= len(self.steps)

    def key(self, name: str, down: bool, now_ms: float, tick: int) -> None:
        if down == (name in self.held):
            return
        send_key(name, down)
        (self.held.add if down else self.held.discard)(name)
        self.sent.append({"time_ms": round(now_ms, 2), "key": name, "down": down, "tick": tick})

    def release_all(self, now_ms: float = 0.0, tick: int = 0) -> None:
        self._repeating.clear()
        for name in list(self.held):
            self.key(name, False, now_ms, tick)

    def start_repeat(self, name: str, now_ms: float, tick: int) -> None:
        self.key(name, True, now_ms, tick)
        self._repeating[name] = now_ms + self.repeat_delay

    def stop_repeat(self, name: str, now_ms: float, tick: int) -> None:
        self._repeating.pop(name, None)
        self.key(name, False, now_ms, tick)

    def _service_repeats(self, now_ms: float, tick: int) -> None:
        for name, due in list(self._repeating.items()):
            if now_ms >= due:
                send_key(name, True)
                self.sent.append({"time_ms": round(now_ms, 2), "key": name, "down": True, "tick": tick,
                                  "repeat": True})
                self._repeating[name] = due + self.repeat_period

    def poll(self, now_ms: float, state: TickState | None) -> None:
        self._service_repeats(now_ms, state.tick if state else 0)
        while not self.done:
            step = self.steps[self.index]
            if self._phase == 0:
                self._step_started = now_ms
                self._phase = 1
            if not self._run(step, now_ms - self._step_started, now_ms, state):
                return
            self.index += 1
            self._phase = 0

    def _mob_x(self, template: int) -> float | None:
        """Drawn x of the first tracked mob of [template] (its CMob shown position when known)."""
        for address, owner in self.mob_owners.items():
            if self.mobs.get(address) == template:
                return float(self.client.read_mob_body(owner)["shown"][0])
        return next((m["x"] for a, t in self.mobs.items() if t == template
                     for m in [self.client.read_mob(a)] if m), None)

    def _run(self, step: Step, elapsed: float, now_ms: float, state: TickState | None) -> bool:
        """Advances one step; returns True when it has finished."""
        tick = state.tick if state else 0
        command, args = step.command, step.args
        if command in ("press", "release"):
            self.key(args[0], command == "press", now_ms, tick)
            return True
        if command in ("tap", "jump"):
            name = "jump" if command == "jump" else args[0]
            hold = int(args[1]) if command == "tap" and len(args) > 1 else 60
            if self._phase == 1:
                self.key(name, True, now_ms, tick)
                self._phase = 2
            if elapsed >= hold:
                self.key(name, False, now_ms, tick)
                return True
            return False
        if command == "wait":
            return elapsed >= int(args[0])
        if command in ("repeat_on", "repeat_off"):
            (self.start_repeat if command == "repeat_on" else self.stop_repeat)(args[0], now_ms, tick)
            return True
        if command == "hold":
            if self._phase == 1:
                self.start_repeat(args[0], now_ms, tick)
                self._phase = 2
            if elapsed >= int(args[1]):
                self.stop_repeat(args[0], now_ms, tick)
                return True
            return False
        if command == "release_all":
            self.release_all(now_ms, tick)
            return True
        if command == "chat":
            send_chat(" ".join(args))
            return True
        if command == "track_mobs":
            known = set(self.mobs)
            for address in self.client.find_mobs():
                if address not in known:
                    self.mobs[address] = int(args[0])
                    if int(args[0]) and hasattr(self.client, "find_mob_owner"):
                        owner = self.client.find_mob_owner(address)
                        if owner is not None:
                            self.mob_owners[address] = owner
            self.log(f"tracking {sum(1 for t in self.mobs.values() if t == int(args[0]))} mobs of {args[0]}")
            return True
        if command == "log":
            self.log(f"[{now_ms / 1000:6.1f}s] {' '.join(args)}")
            return True
        if command == "start_floor":
            return True
        if state is None:
            return False
        if command == "walk_beside_mob":
            template, dx = int(args[0]), int(args[1])
            mob_x = self._mob_x(template)
            if mob_x is None:
                self.log(f"line {step.line}: no tracked mob of {template}")
                return True
            self._mob_target = int(mob_x) + dx
            if self._phase == 2 and (self._mob_target > state.x) != (self._walk_direction == "right"):
                self.key(self._walk_direction, False, now_ms, tick)
                self._phase = 1
        if command == "walk_to_mob":
            # Re-aimed every poll at where the mob is drawn, so a wandering mob is caught when it pauses.
            template, offset = int(args[0]), int(args[1])
            mob_x = self._mob_x(template)
            if mob_x is None:
                self.log(f"line {step.line}: no tracked mob of {template}")
                return True
            self._mob_target = int(mob_x) + (offset if mob_x >= state.x else -offset) * -1
            if self._phase == 2 and (self._mob_target > state.x) != (self._walk_direction == "right"):
                self.key(self._walk_direction, False, now_ms, tick)
                self._phase = 1
        if command in ("walk_to", "run_to", "walk_to_mob", "walk_beside_mob"):
            target = self._mob_target if command in ("walk_to_mob", "walk_beside_mob") else int(args[0])
            direction = "right" if target > state.x else "left"
            if self._phase == 1:
                self._walk_direction = direction
                self.key("left" if direction == "right" else "right", False, now_ms, tick)
                self.key(direction, True, now_ms, tick)
                self._phase = 2
            reached = state.x >= target if self._walk_direction == "right" else state.x <= target
            if reached or elapsed > WALK_TIMEOUT_MS:
                if elapsed > WALK_TIMEOUT_MS:
                    self.log(f"line {step.line}: did not reach x={target} (at {state.x:.1f})")
                if command in ("walk_to", "walk_to_mob", "walk_beside_mob"):
                    self.key(self._walk_direction, False, now_ms, tick)
                return True
            return False
        if command == "step_to":
            return self._step_to(step, int(args[0]), elapsed, now_ms, state)
        conditions = {
            "wait_ground": state.foothold != 0,
            "wait_air": state.foothold == 0 and state.ladder == 0,
            "wait_ladder": state.ladder != 0,
            "wait_still": state.foothold != 0 and state.vx == 0.0 and state.vy == 0.0,
            "wait_falling": state.vy > 0.0,
        }
        if conditions[command]:
            return True
        if elapsed > TIMEOUT_MS:
            self.log(f"line {step.line}: {command} timed out at ({state.x:.1f}, {state.y:.1f})")
            return True
        return False


    def _step_to(self, step: Step, target: int, elapsed: float, now_ms: float, state: TickState) -> bool:
        """Phases: 1 decide, 2 walking, 3 tapping, 4 waiting for the stop."""
        tick = state.tick
        dx = target - state.x
        direction = "right" if dx > 0 else "left"
        if elapsed > WALK_TIMEOUT_MS:
            self.key("left", False, now_ms, tick)
            self.key("right", False, now_ms, tick)
            self.log(f"line {step.line}: did not stop at x={target} (at {state.x:.1f})")
            return True
        if self._phase == 1:
            if abs(dx) <= STEP_TOLERANCE:
                return True
            self._walk_direction = direction
            self.key(direction, True, now_ms, tick)
            self._tap_started = now_ms
            self._phase = 2 if abs(dx) > STEP_RELEASE_DISTANCE else 3
        elif self._phase == 2:
            if abs(dx) <= STEP_RELEASE_DISTANCE or direction != self._walk_direction:
                self.key(self._walk_direction, False, now_ms, tick)
                self._phase = 4
        elif self._phase == 3:
            if now_ms - self._tap_started >= STEP_TAP_MS:
                self.key(self._walk_direction, False, now_ms, tick)
                self._phase = 4
        elif self._phase == 4:
            if state.foothold != 0 and state.vx == 0.0:
                self._phase = 1
        return False


def record(client: V83Client, steps: list[Step], log=print, settle_ms: int = 1000) -> dict:
    """Runs the script and returns the recording."""
    process: RemoteProcess = client.process
    if not process.focus():
        raise RuntimeError("the client window must be in front; click it and retry")
    mobs: dict[int, int] = {}
    runner = Runner(steps, log, client, mobs)
    ticks: list[dict] = []
    frames: list[dict] = []
    latest: TickState | None = client.read_tick()
    last_tick = latest.tick if latest else client.tick_count()
    last_frame_time = -1
    start = time.perf_counter()
    finished_at = None
    try:
        while True:
            now_ms = (time.perf_counter() - start) * 1000.0
            if runner.done:
                finished_at = finished_at if finished_at is not None else now_ms
                if now_ms - finished_at > settle_ms:
                    break
            if not process.is_focused():
                raise RuntimeError("the client window lost focus; recording aborted")
            tick = client.tick_count()
            if tick != last_tick:
                state = client.read_tick()
                if state is not None:
                    entry = state.to_json()
                    if mobs:
                        entry["mobs"] = {}
                        for address in [a for a, template in mobs.items() if template]:
                            try:
                                mob = entry["mobs"][f"{address:#x}"] = client.read_mob(address, address in runner.mob_owners)
                                if mob is not None and address in runner.mob_owners:
                                    mob["body"] = client.read_mob_body(runner.mob_owners[address])
                            except OSError:
                                entry["mobs"][f"{address:#x}"] = None
                    ticks.append(entry)
                    last_tick = state.tick
                    latest = state
            runner.poll(now_ms, latest)
            frame = client.read_frame(last_tick)
            if frame is not None and frame.time != last_frame_time:
                entry = frame.to_json()
                if hasattr(client, "read_shown"):
                    # What the frame drew: the character and the tracked mobs (shown and previous positions).
                    entry.update(client.read_shown(runner.mob_owners))
                frames.append(entry)
                last_frame_time = frame.time
    finally:
        runner.release_all()
    return {"client": client.name, "cw_rules": client.cw_rules, "ticks": ticks, "frames": frames, "inputs": runner.sent,
            "mob_templates": {f"{address:#x}": template for address, template in mobs.items()}}
