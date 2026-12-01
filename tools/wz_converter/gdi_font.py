"""Rasterises text with Windows GDI, like the v83 client's Canvas.dll fonts (IWzFont), so the clone can draw
chat-balloon text with the same glyph shapes, spacing and smoothing as the client."""
from __future__ import annotations

import ctypes
from ctypes import wintypes
from dataclasses import dataclass

import numpy as np

gdi32 = ctypes.WinDLL("gdi32", use_last_error=True)
user32 = ctypes.WinDLL("user32", use_last_error=True)

FW_NORMAL = 400
FW_BOLD = 700
DEFAULT_CHARSET = 1
OUT_DEFAULT_PRECIS = 0
CLIP_DEFAULT_PRECIS = 0
DEFAULT_PITCH = 0
QUALITIES = {"default": 0, "draft": 1, "proof": 2, "nonantialiased": 3, "antialiased": 4, "cleartype": 5}
DIB_RGB_COLORS = 0
BI_RGB = 0
TRANSPARENT = 1


class BITMAPINFOHEADER(ctypes.Structure):
    _fields_ = [("biSize", wintypes.DWORD), ("biWidth", wintypes.LONG), ("biHeight", wintypes.LONG),
                ("biPlanes", wintypes.WORD), ("biBitCount", wintypes.WORD), ("biCompression", wintypes.DWORD),
                ("biSizeImage", wintypes.DWORD), ("biXPelsPerMeter", wintypes.LONG),
                ("biYPelsPerMeter", wintypes.LONG), ("biClrUsed", wintypes.DWORD),
                ("biClrImportant", wintypes.DWORD)]


class SIZE(ctypes.Structure):
    _fields_ = [("cx", wintypes.LONG), ("cy", wintypes.LONG)]


class ABC(ctypes.Structure):
    _fields_ = [("abcA", ctypes.c_int), ("abcB", wintypes.UINT), ("abcC", ctypes.c_int)]


class TEXTMETRICW(ctypes.Structure):
    _fields_ = [("tmHeight", wintypes.LONG), ("tmAscent", wintypes.LONG), ("tmDescent", wintypes.LONG),
                ("tmInternalLeading", wintypes.LONG), ("tmExternalLeading", wintypes.LONG),
                ("tmAveCharWidth", wintypes.LONG), ("tmMaxCharWidth", wintypes.LONG),
                ("tmWeight", wintypes.LONG), ("tmOverhang", wintypes.LONG),
                ("tmDigitizedAspectX", wintypes.LONG), ("tmDigitizedAspectY", wintypes.LONG),
                ("tmFirstChar", wintypes.WCHAR), ("tmLastChar", wintypes.WCHAR),
                ("tmDefaultChar", wintypes.WCHAR), ("tmBreakChar", wintypes.WCHAR),
                ("tmItalic", ctypes.c_byte), ("tmUnderlined", ctypes.c_byte), ("tmStruckOut", ctypes.c_byte),
                ("tmPitchAndFamily", ctypes.c_byte), ("tmCharSet", ctypes.c_byte)]


gdi32.CreateFontW.restype = wintypes.HANDLE
gdi32.CreateFontW.argtypes = [ctypes.c_int] * 5 + [wintypes.DWORD] * 8 + [wintypes.LPCWSTR]
gdi32.CreateCompatibleDC.restype = wintypes.HANDLE
gdi32.CreateDIBSection.restype = wintypes.HANDLE
gdi32.CreateDIBSection.argtypes = [wintypes.HANDLE, ctypes.POINTER(BITMAPINFOHEADER), wintypes.UINT,
                                   ctypes.POINTER(ctypes.c_void_p), wintypes.HANDLE, wintypes.DWORD]
gdi32.SelectObject.restype = wintypes.HANDLE
gdi32.SelectObject.argtypes = [wintypes.HANDLE, wintypes.HANDLE]
gdi32.DeleteObject.argtypes = [wintypes.HANDLE]
gdi32.DeleteDC.argtypes = [wintypes.HANDLE]
gdi32.SetTextColor.argtypes = [wintypes.HANDLE, wintypes.DWORD]
gdi32.SetBkMode.argtypes = [wintypes.HANDLE, ctypes.c_int]
gdi32.TextOutW.argtypes = [wintypes.HANDLE, ctypes.c_int, ctypes.c_int, wintypes.LPCWSTR, ctypes.c_int]
gdi32.GetTextExtentPoint32W.argtypes = [wintypes.HANDLE, wintypes.LPCWSTR, ctypes.c_int, ctypes.POINTER(SIZE)]
gdi32.GetTextMetricsW.argtypes = [wintypes.HANDLE, ctypes.POINTER(TEXTMETRICW)]
gdi32.GetCharABCWidthsW.argtypes = [wintypes.HANDLE, wintypes.UINT, wintypes.UINT, ctypes.POINTER(ABC)]


@dataclass
class GdiFont:
    """A GDI font selected into a memory DC with a 32-bit DIB to draw on."""

    face: str
    height: int
    quality: str = "default"
    bold: bool = False
    canvas_width: int = 1024
    canvas_height: int = 64

    def __post_init__(self) -> None:
        self.dc = gdi32.CreateCompatibleDC(None)
        self.font = gdi32.CreateFontW(self.height, 0, 0, 0, FW_BOLD if self.bold else FW_NORMAL, 0, 0, 0,
                                      DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
                                      QUALITIES[self.quality], DEFAULT_PITCH, self.face)
        header = BITMAPINFOHEADER(ctypes.sizeof(BITMAPINFOHEADER), self.canvas_width, -self.canvas_height, 1, 32,
                                  BI_RGB, 0, 0, 0, 0, 0)
        self._bits = ctypes.c_void_p()
        self.bitmap = gdi32.CreateDIBSection(self.dc, ctypes.byref(header), DIB_RGB_COLORS,
                                             ctypes.byref(self._bits), None, 0)
        gdi32.SelectObject(self.dc, self.bitmap)
        gdi32.SelectObject(self.dc, self.font)
        gdi32.SetBkMode(self.dc, TRANSPARENT)
        gdi32.SetTextColor(self.dc, 0x00FFFFFF)

    def metrics(self) -> TEXTMETRICW:
        metrics = TEXTMETRICW()
        gdi32.GetTextMetricsW(self.dc, ctypes.byref(metrics))
        return metrics

    def overhang(self, char: str) -> int:
        """How far ``char`` reaches left of its pen: −A of its ABC widths when A is negative, else 0. The client's
        glyph cache draws such a glyph from the pen and advances that much further (decomp/spec/ui-drawing.md
        "Glyph advance (negative A width)")."""
        abc = ABC()
        if not gdi32.GetCharABCWidthsW(self.dc, ord(char), ord(char), ctypes.byref(abc)):
            return 0
        return max(-abc.abcA, 0)

    def text_width(self, text: str) -> int:
        size = SIZE()
        gdi32.GetTextExtentPoint32W(self.dc, text, len(text), ctypes.byref(size))
        return size.cx

    def draw(self, text: str, color: tuple[int, int, int], background: tuple[int, int, int], x: int = 0
             ) -> np.ndarray:
        """Draws ``text`` in ``color`` on a ``background`` fill at (``x``, 0), like the client drawing onto a
        balloon, and returns the RGB pixels of one text line (tmHeight rows, the canvas' whole width)."""
        buffer = (ctypes.c_uint8 * (self.canvas_width * self.canvas_height * 4)).from_address(self._bits.value)
        pixels = np.frombuffer(buffer, dtype=np.uint8).reshape(self.canvas_height, self.canvas_width, 4)
        pixels[:, :, 0] = background[2]
        pixels[:, :, 1] = background[1]
        pixels[:, :, 2] = background[0]
        pixels[:, :, 3] = 0
        gdi32.SetTextColor(self.dc, color[0] | color[1] << 8 | color[2] << 16)
        gdi32.TextOutW(self.dc, x, 0, text, len(text))
        gdi32.SetTextColor(self.dc, 0x00FFFFFF)
        return pixels[:self.metrics().tmHeight, :, 2::-1].copy()

    def render(self, text: str) -> np.ndarray:
        """Draws ``text`` white on black at (0, 0) and returns the coverage (height × width × 3, 0-255 per
        channel: three values differ only with ClearType)."""
        buffer = (ctypes.c_uint8 * (self.canvas_width * self.canvas_height * 4)).from_address(self._bits.value)
        ctypes.memset(buffer, 0, len(buffer))
        gdi32.TextOutW(self.dc, 0, 0, text, len(text))
        pixels = np.frombuffer(buffer, dtype=np.uint8).reshape(self.canvas_height, self.canvas_width, 4)
        width = min(self.text_width(text) + 4, self.canvas_width)
        return pixels[:self.metrics().tmHeight, :width, 2::-1].copy()

    def close(self) -> None:
        gdi32.DeleteObject(self.font)
        gdi32.DeleteObject(self.bitmap)
        gdi32.DeleteDC(self.dc)
