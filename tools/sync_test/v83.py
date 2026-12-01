"""Memory layout of the GMS v83 client (GMSv83_4GB.exe / HeavenMS localhost builds, same code layout).

Sources: CWvsApp::CallUpdate 0x9F84D0, CVecCtrl::Update 0x9B19D0 / GetSnapshot 0x9B6205, CVecCtrlUser::Update
0x9CBEFB (input 0x9B7B4A), TSecType decoders 0x539338 (double) / 0x416563 (int), CUserLocal camera 0x437A31.
v83 has no update counter, so ticks are numbered by the next-update time (it advances by exactly 30 ms).
Movement values are TSecType-obfuscated: data XOR rotl(key, 5), with a checksum.
"""
from __future__ import annotations

import ctypes
import struct
from ctypes import wintypes

from .states import FrameState, TickState
from .process import RemoteProcess, kernel32

APP = 0xBE7B38                 # CWvsApp*
APP_UPDATE_TIME = 24           # time of the next update
USER_LOCAL = 0xBEBF98          # CUserLocal*
USER_VECTOR = 0x1134           # IWzVector2D* of the user's CVecCtrl (object base + 12)
USER_POSITION = 0x116C         # position other objects see (what mobs chase), ints; the previous frame's follows
USER_ALERT = 0x56C            # ms of the alert stance after taking damage (5000)
USER_FLASH = 0x1FA0            # int: counts updates spent invulnerable after a hit; dark when (++n & 3) < 2 (0x930B27)
USER_ACTION = 0x574            # int: attack action playing (-1 none; set by 0x92EDB2)
CONTEXT = 0xBE7918             # CWvsContext*
CONTEXT_RANDOM = 0x3534        # CRand32: the character's own generator (rolls basic attack actions)
USER_HIT_TIMER = 0x1EB8        # ZtlSecure<int>: ms of hit invulnerability (+-1500 after a hit / miss, 30 per update)
VECTOR_TO_BASE = -12
# Offsets from the CVecCtrl base.
X, Y, VX, VY = 32, 56, 80, 104  # TSecType<double>
PREVIOUS_X, PREVIOUS_Y = 128, 152
FOOTHOLD = 272                 # CStaticFoothold*
GROUP = 308                    # foothold group (kept while airborne); what chasing mobs compare
LADDER = 292                   # TSecType<CLadderOrRope*>
MOVE_ACTION = 328
INPUT_X, INPUT_Y = 336, 348    # TSecType<int>
JUMP_REQUEST = 360
IMPACT_REQUEST = 392           # knockback queued for the next update (CVecCtrl::SetImpactNext 0x7A6353)
IMPACT_X, IMPACT_Y = 400, 408  # the queued impulse, plain doubles
STATE_SIZE = 416
# Shape2D vector chain (camera).
CHAIN_ORIGIN_VECTOR = 28
CHAIN_MODIFIERS = 60
CHAIN_TIME = 88
CHAIN_ORIGIN = 96              # eased origin (ints)
CHAIN_RESULT = 112             # final position (ints)
LOOSE_LEVEL, LOOSE_PREVIOUS, LOOSE_TIME = 8, 16, 32
# CVecCtrlMob (vtable 0xB3E678; AI 0x9BCA2A).
MOB_VTABLE = 0xB3E678
MOB_ABILITY = 584              # 0 stop, 1 walk, 2 jump, 3 fly
MOB_HOME_GROUP = 588
MOB_TARGET = 592               # controller of the chased character, or 0
MOB_CHASE_MS = 600
MOB_RANDOM = 608               # CRand32 for chasing (and everything a jumper decides)
MOB_WANDER_RANDOM = 700        # CRand32 for a walker's wandering
# Every CRand32 record of the mob AI: chase/jumper, flying area, walker wander, flying chase x/y, flying
# foothold, position along it, height above it.
MOB_RANDOMS = {"random": 608, "area_random": 656, "wander_random": 700, "chase_x_random": 752,
               "chase_y_random": 796, "foothold_random": 856, "offset_random": 900, "height_random": 944}
MOB_DIRECTION = 1252           # walkers/jumpers: direction; flyers: destination x
MOB_FLYING = 1260              # flyers: heading for the destination
MOB_FLY_GROUP = 1264           # flyers: foothold group being roamed (-1 while chasing)
MOB_FLY_COUNTER = 1268
MOB_DECISION_TICKS = 1256
MOB_STATE_SIZE = 1272
# CMovePath (at vecctrl +0x1AC): elements are 24 bytes, linked through node - 12 (next) from the head.
MOVE_PATH = 0x1AC
PATH_HEAD = 28
PATH_START = 70                # start state (x, y, vx, vy shorts, action byte, foothold short), set when a chunk starts
PATH_TIME = 92                 # recorded time (simulated copy)
PATH_STEP, PATH_ELAPSED, PATH_LEFT = 120, 132, 144  # TSecType<int>: playback step, time into the head, time left
MAX_PATH_ELEMENTS = 64
# CMob (interface vtable 0xAF824C at +4).
CMOB_INTERFACE_VTABLE = 0xAF824C
CMOB_VEC_CTRL = 0x118          # CVecCtrlMob interface (base + 12)
CMOB_BODY_RECT = 0x40C         # current frame's lt/rb, then mirrored for facing right (0x6657DE)
CMOB_MULTI_RECTS = 0x42C       # ZArray<RECT>: current frame's extra body rects ("rect/<n>"), then mirrored at +0x430
MAX_MULTI_RECTS = 16
CMOB_POSITION = 0x510          # shown position and the previous frame's, ints
CMOB_MOVE_STATE = 0x130        # TSecType<int>: 1/2 move sent, 3 answered (no attack), 4 answered (attack allowed)
CMOB_SKILL = 0x144             # skill the server asked for (id, level), 0 when none
CMOB_MP = 0x190                # TSecType<int>
CMOB_BULLETS = 0xD0            # ZList head: projectiles in flight (start/end time, start x/y, end x/y, facing, layer, -, attack)
CMOB_DELAYED_ATTACKS = 0xE4    # ZList head: attacks waiting to land (time, type, rect or target, facing, attack)
ATTACK_RANDOM = 0xBEDD38       # global CRand32 picking mob attacks (and other client-side rolls)
CMOB_FACING = 0x3B4            # TSecType<int>: bit 0 set while facing left (0x663FE2)
CMOB_ACTION = 0x3C0            # TSecType<int>: current action (-1 none, 6-8 hit, 12-20 attack, 21-37 skill)
TICK_MS = 30
SEED = 0xBAADF00D
VEC_SHOE = 0x1A8               # CAttrShoe* of a CVecCtrl
SHOE_WALK_SPEED = 0x24         # ZtlSecure<double>: walk speed multiplier (1.0 at Speed 100 in v83, 1.2 with CW rules)
# Kaentake's optional Classic World rules ([config] cw_rules=1, src/cwrules.cpp): each rule's first patched site and
# its original v83 bytes. A rule counts as on when the bytes differ.
CW_RULES = {
    "walk_speed": (0x94D3D9, "b844e3ad00"),
    "ladder_reach": (0xA45B28, "836d080a8345100a"),
    "climb_step": (0x9CC6F9, "dc0d2837af00"),
    "down_jump": (0x94C67F, "8b45e885c074053b45e07525"),
    "fall_start": (0x9B36BC, "dd4630dc1de80daf00"),
    "seconds": (0x9B1A75, "dc0d100eaf00"),
    "projectile_aim": (0x66DD55, "8b450899f77d10"),
    "climb_knockback": (0x94B567, "7423"),
    "attack_speed": (0x765066, "558bec817d0c360e3d00"),
}


def _rotl(value: int, bits: int) -> int:
    return ((value << bits) | (value >> (32 - bits))) & 0xFFFFFFFF


def _rotr(value: int, bits: int) -> int:
    return ((value >> bits) | (value << (32 - bits))) & 0xFFFFFFFF


def secure_double(raw: bytes, offset: int) -> float:
    d0, d1, k0, k1, check = struct.unpack_from("<5I", raw, offset)
    acc = SEED
    for data, key in ((d0, k0), (d1, k1)):
        acc = (key + _rotr(acc ^ data, 5)) & 0xFFFFFFFF
    if acc != check:
        raise ValueError("TSecType checksum mismatch (read during a write)")
    return struct.unpack("<d", struct.pack("<2I", d0 ^ _rotl(k0, 5), d1 ^ _rotl(k1, 5)))[0]


def ztl_secure_int(process: RemoteProcess, address: int) -> int:
    """Decodes a ZtlSecure 4-byte value (holder whose third dword points at data[4], key byte, checksum)."""
    buffer = process.read(process.u32(address + 8), 5)
    key, out = buffer[4], bytearray(4)
    for i in range(4):
        if key == 0:
            key = 42
        out[i] = key ^ buffer[i]
        key = (key + buffer[i] + 42) & 0xFF
    return struct.unpack("<i", bytes(out))[0]


def ztl_secure_double(process: RemoteProcess, address: int) -> float:
    """Decodes a ZtlSecure<double> (holder whose third dword points at data[8], key byte, checksum)."""
    buffer = process.read(process.u32(address + 8), 9)
    key, out = buffer[8], bytearray(8)
    for i in range(8):
        if key == 0:
            key = 42
        out[i] = key ^ buffer[i]
        key = (key + buffer[i] + 42) & 0xFF
    return struct.unpack("<d", bytes(out))[0]


def secure_int(raw: bytes, offset: int) -> int:
    data, key, check = struct.unpack_from("<3I", raw, offset)
    if (key + _rotr(data ^ SEED, 5)) & 0xFFFFFFFF != check:
        raise ValueError("TSecType checksum mismatch (read during a write)")
    return struct.unpack("<i", struct.pack("<I", data ^ _rotl(key, 5)))[0]


class _MBI(ctypes.Structure):
    _fields_ = [("BaseAddress", ctypes.c_void_p), ("AllocationBase", ctypes.c_void_p),
                ("AllocationProtect", wintypes.DWORD), ("PartitionId", wintypes.WORD),
                ("RegionSize", ctypes.c_size_t), ("State", wintypes.DWORD), ("Protect", wintypes.DWORD),
                ("Type", wintypes.DWORD)]


kernel32.VirtualQueryEx.argtypes = (wintypes.HANDLE, ctypes.c_void_p, ctypes.POINTER(_MBI), ctypes.c_size_t)
kernel32.VirtualQueryEx.restype = ctypes.c_size_t


class V83Client:
    """Reads the local user's movement and the screen center from a running v83 client."""

    def __init__(self, process: RemoteProcess) -> None:
        self.process = process
        self._chain: int | None = None
        self.cw_rules = self.read_cw_rules()
        if self.cw_rules and len(self.cw_rules) != len(CW_RULES):
            missing = sorted(set(CW_RULES) - set(self.cw_rules))
            raise RuntimeError(f"the client has only some of Kaentake's CW rules (missing {', '.join(missing)}); "
                               "check the messages Kaentake showed at startup")
        # "gms-v83-cw": the v83 client with Kaentake's Classic World rules; the replay then runs the clone's CW rules.
        self.name = "gms-v83-cw" if self.cw_rules else "gms-v83"

    def read_cw_rules(self) -> list[str]:
        """Names of the Classic World rules Kaentake patched into the client (empty for a plain v83 client)."""
        return [name for name, (address, original) in CW_RULES.items()
                if self.process.read(address, len(original) // 2) != bytes.fromhex(original)]

    def walk_speed(self) -> float:
        """The character's shoe walk speed multiplier."""
        return ztl_secure_double(self.process, self.process.u32(self.vec_ctrl() + VEC_SHOE) + SHOE_WALK_SPEED)

    def update_time(self) -> int:
        return self.process.u32(self.process.u32(APP) + APP_UPDATE_TIME)

    def tick_count(self) -> int:
        return self.update_time() // TICK_MS

    def vec_ctrl(self) -> int:
        user = self.process.u32(USER_LOCAL)
        if not user:
            raise RuntimeError("no local user: log in and enter a map first")
        return self.process.u32(user + USER_VECTOR) + VECTOR_TO_BASE

    def read_tick(self) -> TickState | None:
        update_time = self.update_time()
        vec = self.vec_ctrl()
        raw = self.process.read(vec, STATE_SIZE)
        if self.update_time() != update_time or self.process.read(vec, STATE_SIZE) != raw:
            return None
        try:
            values = [secure_double(raw, offset) for offset in (X, Y, VX, VY, PREVIOUS_X, PREVIOUS_Y)]
            ladder = secure_int(raw, LADDER) & 0xFFFFFFFF
            input_x, input_y = secure_int(raw, INPUT_X), secure_int(raw, INPUT_Y)
        except ValueError:
            return None
        foothold, = struct.unpack_from("<I", raw, FOOTHOLD)
        move_action, = struct.unpack_from("<I", raw, MOVE_ACTION)
        jump, = struct.unpack_from("<I", raw, JUMP_REQUEST)
        state = TickState(update_time // TICK_MS, update_time, *values, foothold, ladder, move_action, input_x,
                          input_y, jump)
        user = self.process.u32(USER_LOCAL)
        shown = struct.unpack("<4i", self.process.read(user + USER_POSITION, 16))
        state.shown_position, state.shown_previous = list(shown[:2]), list(shown[2:])
        state.group = struct.unpack_from("<i", raw, GROUP)[0]
        state.alert = struct.unpack("<i", self.process.read(user + USER_ALERT, 4))[0]
        state.hit_timer = ztl_secure_int(self.process, user + USER_HIT_TIMER)
        state.attack_random = list(struct.unpack("<3I", self.process.read(ATTACK_RANDOM, 12)))
        state.user_action = struct.unpack("<i", self.process.read(user + USER_ACTION, 4))[0]
        state.flash_counter = struct.unpack("<i", self.process.read(user + USER_FLASH, 4))[0]
        state.character_random = list(struct.unpack(
            "<3I", self.process.read(self.process.u32(CONTEXT) + CONTEXT_RANDOM, 12)))
        state.impact = [struct.unpack_from("<i", raw, IMPACT_REQUEST)[0], *struct.unpack_from("<2d", raw, IMPACT_X)]
        try:
            state.walk_speed = self.walk_speed()
        except OSError:
            pass
        return state

    def find_mobs(self) -> list[int]:
        """Returns the addresses of every live mob controller (scans memory; takes a few seconds)."""
        mobs = []
        for address in self._scan(struct.pack("<I", MOB_VTABLE)):
            try:
                raw = self.process.read(address, MOB_STATE_SIZE)
                secure_double(raw, X)
            except (OSError, ValueError):
                continue
            ability, = struct.unpack_from("<i", raw, MOB_ABILITY)
            if 0 <= ability <= 3:
                mobs.append(address)
        return mobs

    def read_shown(self, owners: dict[int, int]) -> dict:
        """Drawn positions after the latest frame: the character's and each tracked mob's (current, previous)."""
        user = self.process.u32(USER_LOCAL)
        shown = {"user_shown": list(struct.unpack("<4i", self.process.read(user + USER_POSITION, 16)))}
        shown["mob_shown"] = {f"{address:#x}": list(struct.unpack("<4i", self.process.read(owner + CMOB_POSITION, 16)))
                              for address, owner in owners.items()}
        return shown

    def find_mob_owner(self, address: int) -> int | None:
        """Returns the CMob that owns the mob controller at [address] (scans memory), or None."""
        for hit in self._scan(struct.pack("<I", address + 12)):
            owner = hit - CMOB_VEC_CTRL
            try:
                if self.process.u32(owner + 4) == CMOB_INTERFACE_VTABLE:
                    return owner
            except OSError:
                continue
        return None

    def read_mob_body(self, owner: int) -> dict:
        """Returns a CMob's touch geometry: shown position, previous frame's, and both facings' frame rects."""
        position = struct.unpack("<4i", self.process.read(owner + CMOB_POSITION, 16))
        rects = struct.unpack("<8i", self.process.read(owner + CMOB_BODY_RECT, 32))
        body = {"shown": list(position[:2]), "shown_previous": list(position[2:]), "rect": list(rects[:4]),
                "rect_mirrored": list(rects[4:]),
                "simulated": f"{self.process.u32(owner + CMOB_VEC_CTRL + 4) - 12:#x}"}
        try:
            body["move_state"] = secure_int(self.process.read(owner + CMOB_MOVE_STATE, 12), 0)
            body["mp"] = secure_int(self.process.read(owner + CMOB_MP, 12), 0)
            body["action"] = secure_int(self.process.read(owner + CMOB_ACTION, 12), 0)
            body["facing_left"] = secure_int(self.process.read(owner + CMOB_FACING, 12), 0) & 1
        except ValueError:
            pass
        body["multi_rects"] = self._read_rects(owner + CMOB_MULTI_RECTS)
        body["skill"] = list(struct.unpack("<2i", self.process.read(owner + CMOB_SKILL, 8)))
        body["bullets"] = self._read_list(owner + CMOB_BULLETS, 10)
        body["delayed_attacks"] = self._read_list(owner + CMOB_DELAYED_ATTACKS, 8)
        return body

    def _read_rects(self, array: int) -> list[list[int]]:
        """Reads a ZArray of RECTs (count stored before the first element) as [left, top, right, bottom] lists."""
        data = self.process.u32(array)
        if not data:
            return []
        count = min(self.process.u32(data - 4), MAX_MULTI_RECTS)
        raw = self.process.read(data, count * 16)
        return [list(struct.unpack_from("<4i", raw, index * 16)) for index in range(count)]

    def _read_list(self, head: int, words: int) -> list[list[int]]:
        """Reads a ZList's entries (from its head pointer) as lists of [param words] ints."""
        entries = []
        node = self.process.u32(head)
        while node and len(entries) < 32:
            entries.append(list(struct.unpack(f"<{words}i", self.process.read(node, words * 4))))
            following = self.process.u32(node - 12)
            node = following + 16 if following else 0
        return entries

    def read_path(self, address: int) -> dict | None:
        """Returns a controller's movement path: its elements as [type, x, y, vx, vy, action, foothold,
        fall-start foothold, duration] and the playback timers, or None when read during a write."""
        raw = self.process.read(address + MOVE_PATH, 160)
        try:
            timers = [secure_int(raw, offset) for offset in (PATH_STEP, PATH_ELAPSED, PATH_LEFT)]
        except ValueError:
            return None
        elements = []
        node, = struct.unpack_from("<I", raw, PATH_HEAD)
        while node and len(elements) < MAX_PATH_ELEMENTS:
            data = self.process.read(node, 24)
            kind, = struct.unpack_from("<B", data, 0)
            x, y, vx, vy = struct.unpack_from("<4h", data, 2)
            action, = struct.unpack_from("<B", data, 10)
            foothold, fall_start, duration = struct.unpack_from("<3h", data, 12)
            elements.append([kind, x, y, vx, vy, action, foothold, fall_start, duration])
            following = self.process.u32(node - 12)
            node = following + 16 if following else 0
        start = list(struct.unpack_from("<4hBxh", raw, PATH_START))
        return {"elements": elements, "time": struct.unpack_from("<i", raw, PATH_TIME)[0], "step": timers[0],
                "elapsed": timers[1], "left": timers[2], "start": start}

    def read_mob(self, address: int, with_path: bool = False) -> dict | None:
        """Returns a mob controller's movement and AI state, or None when read during a write."""
        raw = self.process.read(address, MOB_STATE_SIZE)
        try:
            values = [secure_double(raw, offset) for offset in (X, Y, VX, VY, PREVIOUS_X, PREVIOUS_Y)]
            input_x = secure_int(raw, INPUT_X)
        except ValueError:
            return None
        ints = lambda offset, count=1: list(struct.unpack_from(f"<{count}I", raw, offset))
        return {
            "x": values[0], "y": values[1], "vx": values[2], "vy": values[3],
            "previous_x": values[4], "previous_y": values[5],
            "foothold": ints(FOOTHOLD)[0], "move_action": ints(MOVE_ACTION)[0], "input_x": input_x,
            "ability": ints(MOB_ABILITY)[0], "home_group": ints(MOB_HOME_GROUP)[0], "target": ints(MOB_TARGET)[0],
            "chase_ms": struct.unpack_from("<i", raw, MOB_CHASE_MS)[0],
            "random": ints(MOB_RANDOM, 3), "wander_random": ints(MOB_WANDER_RANDOM, 3),
            "randoms": {name: ints(offset, 3) for name, offset in MOB_RANDOMS.items()},
            "flying": struct.unpack_from("<i", raw, MOB_FLYING)[0],
            "fly_group": struct.unpack_from("<i", raw, MOB_FLY_GROUP)[0],
            "fly_counter": struct.unpack_from("<i", raw, MOB_FLY_COUNTER)[0],
            "direction": struct.unpack_from("<i", raw, MOB_DIRECTION)[0],
            "decision_ticks": struct.unpack_from("<i", raw, MOB_DECISION_TICKS)[0],
            "path": self.read_path(address) if with_path else None,
        }

    def _scan(self, needle: bytes):
        info = _MBI()
        address = 0
        while address < 0x7FFF0000:
            if not kernel32.VirtualQueryEx(self.process.handle, ctypes.c_void_p(address), ctypes.byref(info),
                                           ctypes.sizeof(info)):
                break
            base, size = info.BaseAddress or 0, info.RegionSize
            if info.State == 0x1000 and info.Protect & 0x66 and not info.Protect & 0x100:
                try:
                    data = self.process.read(base, size)
                except OSError:
                    data = b""
                pos = data.find(needle)
                while pos >= 0:
                    if pos % 4 == 0:
                        yield base + pos
                    pos = data.find(needle, pos + 4)
            address = base + size

    def camera_chain(self) -> int:
        """Finds the Shape2D chain of the screen center: the one whose origin is the user's vector and whose
        result sits 50 px above its eased origin. Takes a few seconds; the character should stand still."""
        if self._chain is not None:
            return self._chain
        vector = self.vec_ctrl() - VECTOR_TO_BASE
        needle = struct.pack("<I", vector)
        info = _MBI()
        address = 0
        while address < 0x7FFF0000:
            if not kernel32.VirtualQueryEx(self.process.handle, ctypes.c_void_p(address), ctypes.byref(info),
                                           ctypes.sizeof(info)):
                break
            base, size = info.BaseAddress or 0, info.RegionSize
            if info.State == 0x1000 and info.Protect & 0x66 and not info.Protect & 0x100:
                try:
                    data = self.process.read(base, size)
                except OSError:
                    data = b""
                pos = data.find(needle)
                while pos >= 0:
                    chain = base + pos - CHAIN_ORIGIN_VECTOR
                    if pos % 4 == 0 and self._looks_like_camera(chain):
                        self._chain = chain
                        return chain
                    pos = data.find(needle, pos + 4)
            address = base + size
        raise RuntimeError("camera chain not found")

    def _looks_like_camera(self, chain: int) -> bool:
        try:
            raw = self.process.read(chain, CHAIN_RESULT + 8)
        except OSError:
            return False
        local = struct.unpack_from("<2i", raw, 32)
        return local == (0, -50) and self._loose_state(chain) is not None

    def read_frame(self, tick: int) -> FrameState | None:
        chain = self.camera_chain()
        update_time = self.update_time()
        raw = self.process.read(chain, CHAIN_RESULT + 8)
        chain_time, = struct.unpack_from("<I", raw, CHAIN_TIME)
        origin = struct.unpack_from("<2i", raw, CHAIN_ORIGIN)
        center = struct.unpack_from("<2i", raw, CHAIN_RESULT)
        loose = self._loose_state(chain)
        if self.update_time() != update_time or self.process.read(chain, CHAIN_RESULT + 8) != raw:
            return None
        if loose is None or loose[2] != chain_time:
            return None
        return FrameState(chain_time, update_time, tick, origin, center, loose)

    def _loose_state(self, chain: int) -> tuple[float, float, int] | None:
        node = self.process.u32(chain + CHAIN_MODIFIERS)
        if not node:
            return None
        raw = self.process.read(self.process.u32(node), 36)
        level, started = struct.unpack_from("<ii", raw, LOOSE_LEVEL)
        if level != 100 or not started:
            return None
        px, py = struct.unpack_from("<2d", raw, LOOSE_PREVIOUS)
        t, = struct.unpack_from("<i", raw, LOOSE_TIME)
        return (px, py, t)

    def describe(self) -> str:
        lines = [f"client           {self.name} (CW rules: {', '.join(self.cw_rules) or 'none'})",
                 f"next update      {self.update_time()}", f"CVecCtrl         {self.vec_ctrl():#x}",
                 f"walk speed       {self.walk_speed()}", f"tick state       {self.read_tick()}"]
        chain = self.camera_chain()
        lines.append(f"camera chain     {chain:#x}")
        lines.append(f"frame            {self.read_frame(0)}")
        return "\n".join(lines)
