"""Minimal Win32 access to another process: finding its window, reading its memory and sending key input."""
from __future__ import annotations

import ctypes
import struct
import time
from ctypes import wintypes

PROCESS_VM_READ = 0x0010
PROCESS_QUERY_LIMITED_INFORMATION = 0x1000

INPUT_KEYBOARD = 1
KEYEVENTF_EXTENDEDKEY = 0x0001
KEYEVENTF_KEYUP = 0x0002
KEYEVENTF_SCANCODE = 0x0008

user32 = ctypes.WinDLL("user32", use_last_error=True)
user32.SetProcessDPIAware()
kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)

kernel32.OpenProcess.restype = wintypes.HANDLE
kernel32.OpenProcess.argtypes = (wintypes.DWORD, wintypes.BOOL, wintypes.DWORD)
kernel32.ReadProcessMemory.argtypes = (wintypes.HANDLE, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t,
                                       ctypes.POINTER(ctypes.c_size_t))
kernel32.CloseHandle.argtypes = (wintypes.HANDLE,)
user32.FindWindowW.restype = wintypes.HWND
user32.FindWindowW.argtypes = (wintypes.LPCWSTR, wintypes.LPCWSTR)
user32.GetWindowThreadProcessId.argtypes = (wintypes.HWND, ctypes.POINTER(wintypes.DWORD))
user32.SetForegroundWindow.argtypes = (wintypes.HWND,)
user32.GetForegroundWindow.restype = wintypes.HWND


class KEYBDINPUT(ctypes.Structure):
    _fields_ = (("wVk", wintypes.WORD), ("wScan", wintypes.WORD), ("dwFlags", wintypes.DWORD),
                ("time", wintypes.DWORD), ("dwExtraInfo", ctypes.c_size_t))


class _INPUTUNION(ctypes.Union):
    _fields_ = (("ki", KEYBDINPUT), ("padding", ctypes.c_byte * 32))


class INPUT(ctypes.Structure):
    _fields_ = (("type", wintypes.DWORD), ("union", _INPUTUNION))


# Key name -> (scan code, extended).
KEYS = {
    "left": (0x4B, True),
    "up": (0x48, True),
    "right": (0x4D, True),
    "down": (0x50, True),
    "jump": (0x38, False),  # Alt by default; see set_jump_key
    "attack": (0x1D, False),  # Ctrl
    "elixir": (0x51, True),  # Page Down: the test character's power elixir slot (heals fully)
}
# Keys the jump action can be bound to: name -> (scan code, extended).
JUMP_KEYS = {"alt": (0x38, False), "ctrl": (0x1D, False), "shift": (0x2A, False), "space": (0x39, False),
             "z": (0x2C, False), "x": (0x2D, False), "c": (0x2E, False), "a": (0x1E, False), "s": (0x1F, False),
             "d": (0x20, False)}


def set_jump_key(name: str) -> None:
    """Sends the "jump" key as [param name] (the character's key binding)."""
    KEYS["jump"] = JUMP_KEYS[name]


class RemoteProcess:
    """A process opened for reading, found through the title of its main window."""

    def __init__(self, window_title: str) -> None:
        self.window = user32.FindWindowW(None, window_title)
        if not self.window:
            raise RuntimeError(f'no window titled "{window_title}" is open')
        pid = wintypes.DWORD()
        user32.GetWindowThreadProcessId(self.window, ctypes.byref(pid))
        self.pid = pid.value
        self.handle = kernel32.OpenProcess(PROCESS_VM_READ | PROCESS_QUERY_LIMITED_INFORMATION, False, self.pid)
        if not self.handle:
            raise RuntimeError(f"cannot open process {self.pid} (error {ctypes.get_last_error()}); "
                               "run this with the same elevation as the client")

    def close(self) -> None:
        kernel32.CloseHandle(self.handle)

    def read(self, address: int, size: int) -> bytes:
        buffer = ctypes.create_string_buffer(size)
        read = ctypes.c_size_t()
        if not kernel32.ReadProcessMemory(self.handle, ctypes.c_void_p(address), buffer, size, ctypes.byref(read)) \
                or read.value != size:
            raise OSError(f"cannot read {size} bytes at {address:#x}")
        return buffer.raw

    def u32(self, address: int) -> int:
        return struct.unpack("<I", self.read(address, 4))[0]

    def focus(self, timeout: float = 10.0) -> bool:
        """Brings the window to the front, waiting for the user to click it if Windows refuses."""
        # Windows only lets the foreground thread hand over focus, so join its input queue for the request.
        foreground_thread = user32.GetWindowThreadProcessId(user32.GetForegroundWindow(), None)
        own_thread = kernel32.GetCurrentThreadId()
        attached = foreground_thread != own_thread and user32.AttachThreadInput(own_thread, foreground_thread, True)
        user32.ShowWindow(self.window, 9)  # SW_RESTORE
        user32.BringWindowToTop(self.window)
        user32.SetForegroundWindow(self.window)
        if attached:
            user32.AttachThreadInput(own_thread, foreground_thread, False)
        deadline = time.perf_counter() + timeout
        while not self.is_focused():
            if time.perf_counter() > deadline:
                return False
            time.sleep(0.05)
        return True

    def is_focused(self) -> bool:
        return user32.GetForegroundWindow() == self.window

    def client_rect(self) -> tuple[int, int, int, int]:
        """Returns the window's drawing area in screen pixels as (left, top, right, bottom)."""
        rect = wintypes.RECT()
        user32.GetClientRect(self.window, ctypes.byref(rect))
        origin = wintypes.POINT(0, 0)
        user32.ClientToScreen(self.window, ctypes.byref(origin))
        return origin.x, origin.y, origin.x + rect.right, origin.y + rect.bottom


SPI_GETKEYBOARDDELAY = 0x0016
SPI_GETKEYBOARDSPEED = 0x000A


def keyboard_repeat() -> tuple[int, float]:
    """Returns the user's key autorepeat as (delay before the first repeat in ms, ms between repeats)."""
    delay = wintypes.UINT()
    speed = wintypes.DWORD()
    user32.SystemParametersInfoW(SPI_GETKEYBOARDDELAY, 0, ctypes.byref(delay), 0)
    user32.SystemParametersInfoW(SPI_GETKEYBOARDSPEED, 0, ctypes.byref(speed), 0)
    # Delay 0..3 means 250..1000 ms; speed 0..31 means about 2.5..30 repeats per second.
    return 250 * (delay.value + 1), 1000.0 / (2.5 + speed.value * 27.5 / 31)


def send_key(name: str, down: bool) -> None:
    """Presses or releases a key system-wide; the focused window receives it."""
    scan, extended = KEYS[name]
    flags = KEYEVENTF_SCANCODE | (KEYEVENTF_EXTENDEDKEY if extended else 0) | (0 if down else KEYEVENTF_KEYUP)
    event = INPUT(type=INPUT_KEYBOARD, union=_INPUTUNION(ki=KEYBDINPUT(0, scan, flags, 0, 0)))
    if user32.SendInput(1, ctypes.byref(event), ctypes.sizeof(INPUT)) != 1:
        raise OSError(f"SendInput failed (error {ctypes.get_last_error()})")


KEYEVENTF_UNICODE = 0x0004
VK_RETURN = 0x0D


def _send_raw(vk: int, scan: int, flags: int) -> None:
    event = INPUT(type=INPUT_KEYBOARD, union=_INPUTUNION(ki=KEYBDINPUT(vk, scan, flags, 0, 0)))
    if user32.SendInput(1, ctypes.byref(event), ctypes.sizeof(INPUT)) != 1:
        raise OSError(f"SendInput failed (error {ctypes.get_last_error()})")


def _press_enter() -> None:
    for down in (True, False):
        _send_raw(VK_RETURN, 0x1C, 0 if down else KEYEVENTF_KEYUP)
    time.sleep(0.15)


def send_chat(text: str) -> None:
    """Opens the chat box, types [param text], sends it and closes the box again (v83 keeps it focused after
    sending, swallowing the arrow keys, until an empty Enter). Expects the chat box to be closed."""
    _press_enter()
    for character in text:
        for down in (True, False):
            _send_raw(0, ord(character), KEYEVENTF_UNICODE | (0 if down else KEYEVENTF_KEYUP))
        time.sleep(0.01)
    time.sleep(0.1)
    _press_enter()
    time.sleep(0.2)
    _press_enter()
