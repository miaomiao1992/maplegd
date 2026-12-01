"""Compares the Godot movement and camera against a running v83 client.

Commands (run from ``tools``)::

    python -m sync_test probe                         # check the memory addresses against the running client
    python -m sync_test where                         # name the floor the character stands on
    python -m sync_test play <script>                 # play an input script without recording (e.g. to get somewhere)
    python -m sync_test record <script> <recording>   # play an input script into the client and record it
    python -m sync_test compare <recording>           # replay the recording in Godot and report differences

The character should stand still on the ground (no buffs, normal map) when recording starts.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

from .v83 import V83Client
from .process import JUMP_KEYS, RemoteProcess, set_jump_key
from .floors import check_start, floor_at
from .recorder import parse_script, record

PROJECT = Path(__file__).resolve().parents[2] / "src"
GODOT = Path.home() / "AppData/Roaming/Godot/app_userdata/Godots/versions/Godot_v4_8-beta1_win64_exe" \
    / "Godot_v4.8-beta1_win64_console.exe"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="sync_test", description=__doc__.splitlines()[0])
    parser.add_argument("--window", default="Kaentake", help="title of the client window (default: %(default)s)")
    parser.add_argument("--jump-key", choices=sorted(JUMP_KEYS), default="shift",
                        help="key the character jumps with (default: %(default)s)")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("probe")
    where_parser = commands.add_parser("where")
    where_parser.add_argument("--map", type=int, default=102000000, help="id of the map the character is in")
    play_parser = commands.add_parser("play")
    play_parser.add_argument("script", type=Path)
    play_parser.add_argument("--map", type=int, default=102000000, help="id of the map the character is in")
    shot_parser = commands.add_parser("screenshot")
    shot_parser.add_argument("image", type=Path)
    record_parser = commands.add_parser("record")
    record_parser.add_argument("script", type=Path)
    record_parser.add_argument("recording", type=Path)
    record_parser.add_argument("--map", type=int, default=102000000, help="id of the map the character is in")
    record_parser.add_argument("--mob-template", type=int, default=0, help="template id of the recorded mobs (v83)")
    compare_parser = commands.add_parser("compare")
    compare_parser.add_argument("recording", type=Path)
    compare_parser.add_argument("--godot", type=Path, default=GODOT)
    args = parser.parse_args(argv)

    if args.command == "compare":
        return subprocess.call([str(args.godot), "--headless", "--path", str(PROJECT), "--script",
                                "res://debug/sync_replay.gd", "--", str(args.recording.resolve())])

    set_jump_key(args.jump_key)
    process = RemoteProcess(args.window)
    try:
        client = V83Client(process)
        if args.command == "probe":
            print(client.describe())
            return 0
        if args.command == "screenshot":
            return _screenshot(process, client, args.image)
        if args.command == "where":
            state = _read_state(client)
            floor = floor_at(args.map, state.x, state.y) if state else None
            print(f"x {state.x:.0f}, y {state.y:.0f}: {floor.name if floor else 'not on a listed floor'}" if state
                  else "couldn't read the position; try again")
            return 0
        steps = parse_script(args.script)
        start = next((step for step in steps if step.command == "start_floor"), None)
        if start is not None:
            state = _read_state(client)
            if state is None:
                raise RuntimeError("couldn't read the position; try again")
            check_start(args.map, start.args[0], state.x, state.y)
        print(f"running {len(steps)} steps; keep the client window in front and don't touch the keyboard")
        result = record(client, steps)
        if args.command == "play":
            print("done (not recorded)")
            return 0
        result["map"] = args.map
        result["mob_template"] = args.mob_template
        result["script"] = args.script.read_text(encoding="utf-8")
        args.recording.parent.mkdir(parents=True, exist_ok=True)
        args.recording.write_text(json.dumps(result), encoding="utf-8")
        ticks = result["ticks"]
        missed = sum(b["tick"] - a["tick"] - 1 for a, b in zip(ticks, ticks[1:]))
        print(f"saved {len(ticks)} ticks ({missed} missed) and {len(result['frames'])} frames to {args.recording}")
        return 0
    finally:
        process.close()


def _read_state(client: V83Client):
    """The character's current state (retries reads that raced the client's writes), or None."""
    for _ in range(50):
        state = client.read_tick()
        if state is not None:
            return state
    return None


def _screenshot(process: RemoteProcess, client: V83Client, image: Path) -> int:
    """Saves the client's screen plus the screen center it was drawn with (``<image>.json``)."""
    from PIL import ImageGrab
    import time
    if not process.focus():
        raise RuntimeError("the client window must be in front")
    time.sleep(0.3)
    for _ in range(50):
        before = client.read_frame(0)
        picture = ImageGrab.grab(process.client_rect(), all_screens=True)
        after = client.read_frame(0)
        if before is not None and after is not None and before.center == after.center:
            break
    else:
        raise RuntimeError("the view kept moving; stand still and retry")
    image.parent.mkdir(parents=True, exist_ok=True)
    picture.save(image)
    image.with_suffix(".json").write_text(json.dumps({"center": before.center, "time": before.time}))
    print(f"saved {picture.size[0]}x{picture.size[1]} screen with center {before.center} to {image}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
