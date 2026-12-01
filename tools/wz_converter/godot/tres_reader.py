"""Reader for the Godot 4 text resources (.tres) the converter writes, for tools that summarize converted data.

Values come back as plain Python: dicts, lists, ints, floats, strings, None and booleans. ``SubResource("x")`` and
``ExtResource("x")`` become :class:`Ref`, ``Array[T]([...])`` the list, and any other constructor (``Vector2i(1, 2)``,
``Rect2(...)``, ``PackedStringArray(...)``) a :class:`Call` with its arguments.
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field
from pathlib import Path


@dataclass(frozen=True)
class Ref:
    """A ``SubResource("id")`` (kind "sub") or ``ExtResource("id")`` (kind "ext")."""

    kind: str
    id: str


@dataclass(frozen=True)
class Call:
    """A constructor literal such as ``Vector2i(1, 2)``: its name and arguments."""

    name: str
    args: tuple


@dataclass
class TresFile:
    """A parsed resource file: its ext resources (id -> (type, path)), sub-resources (id -> (type, properties)) and
    the root ``[resource]`` properties."""

    script_class: str = ""
    ext: dict[str, tuple[str, str]] = field(default_factory=dict)
    subs: dict[str, tuple[str, dict]] = field(default_factory=dict)
    resource: dict = field(default_factory=dict)

    def sub(self, value) -> dict | None:
        """The properties of the sub-resource ``value`` refers to, or None."""
        if isinstance(value, Ref) and value.kind == "sub" and value.id in self.subs:
            return self.subs[value.id][1]
        return None

    def ext_path(self, value) -> str | None:
        """The path of the ext resource ``value`` refers to, or None."""
        if isinstance(value, Ref) and value.kind == "ext" and value.id in self.ext:
            return self.ext[value.id][1]
        return None


_HEADER = re.compile(r'^\[(\w+)((?:\s+\w+=(?:"[^"]*"|\S+))*)\s*\]$')
_ATTRIBUTE = re.compile(r'(\w+)=("[^"]*"|[^\s\]]+)')
_KEY = re.compile(r"([\w/:.]+)\s*=\s*")
_NUMBER = re.compile(r"-?(?:\d+\.?\d*(?:e[-+]?\d+)?|inf|nan)")
_IDENTIFIER = re.compile(r"[A-Za-z_]\w*")


class _Parser:
    def __init__(self, text: str) -> None:
        self.text = text
        self.pos = 0

    def skip(self) -> None:
        text = self.text
        while self.pos < len(text) and text[self.pos] in " \t\r\n":
            self.pos += 1

    def expect(self, char: str) -> None:
        self.skip()
        if self.text[self.pos] != char:
            raise ValueError(f"expected {char!r} at {self.pos}, got {self.text[self.pos:self.pos + 20]!r}")
        self.pos += 1

    def string(self) -> str:
        # At the opening quote.
        self.pos += 1
        parts = []
        text = self.text
        start = self.pos
        while True:
            char = text[self.pos]
            if char == '"':
                parts.append(text[start:self.pos])
                self.pos += 1
                return "".join(parts)
            if char == "\\":
                parts.append(text[start:self.pos])
                escaped = text[self.pos + 1]
                parts.append({"n": "\n", "t": "\t", "r": "\r"}.get(escaped, escaped))
                self.pos += 2
                start = self.pos
                continue
            self.pos += 1

    def items(self, closing: str) -> list:
        values = []
        self.skip()
        if self.text[self.pos] == closing:
            self.pos += 1
            return values
        while True:
            values.append(self.value())
            self.skip()
            char = self.text[self.pos]
            self.pos += 1
            if char == closing:
                return values
            if char != ",":
                raise ValueError(f"expected ',' or {closing!r} at {self.pos - 1}")
            self.skip()
            if self.text[self.pos] == closing:
                self.pos += 1
                return values

    def value(self):
        self.skip()
        text = self.text
        char = text[self.pos]
        if char == '"':
            return self.string()
        if char == "&" and text[self.pos + 1] == '"':
            self.pos += 1
            return self.string()
        if char == "{":
            self.pos += 1
            result = {}
            self.skip()
            if text[self.pos] == "}":
                self.pos += 1
                return result
            while True:
                key = self.value()
                self.expect(":")
                result[key if not isinstance(key, list) else tuple(key)] = self.value()
                self.skip()
                char = text[self.pos]
                self.pos += 1
                if char == "}":
                    return result
                if char != ",":
                    raise ValueError(f"expected ',' or '}}' at {self.pos - 1}")
                self.skip()
                if text[self.pos] == "}":
                    self.pos += 1
                    return result
        if char == "[":
            self.pos += 1
            return self.items("]")
        number = _NUMBER.match(text, self.pos)
        if number and (char.isdigit() or char == "-"):
            self.pos = number.end()
            token = number.group()
            if token in ("inf", "-inf", "nan"):
                return float(token)
            return float(token) if any(c in token for c in ".e") else int(token)
        identifier = _IDENTIFIER.match(text, self.pos)
        if identifier is None:
            raise ValueError(f"unexpected {text[self.pos:self.pos + 20]!r} at {self.pos}")
        name = identifier.group()
        self.pos = identifier.end()
        if name in ("true", "false"):
            return name == "true"
        if name == "null":
            return None
        if name in ("inf", "nan"):
            return float(name)
        # Typed collections: Array[T]([...]), Dictionary[K, V]({...}).
        if self.pos < len(text) and text[self.pos] == "[":
            depth = 0
            while True:
                if text[self.pos] == "[":
                    depth += 1
                elif text[self.pos] == "]":
                    depth -= 1
                    if depth == 0:
                        self.pos += 1
                        break
                self.pos += 1
            self.expect("(")
            args = self.items(")")
            return args[0] if args else ([] if name == "Array" else {})
        self.skip()
        if self.pos < len(text) and text[self.pos] == "(":
            self.pos += 1
            args = self.items(")")
            if name in ("SubResource", "ExtResource") and args:
                return Ref("sub" if name == "SubResource" else "ext", str(args[0]))
            if name.startswith("Packed") and name.endswith("Array"):
                return args
            return Call(name, tuple(args))
        return Call(name, ())


def parse(text: str) -> TresFile:
    """Parses the text of a .tres file."""
    result = TresFile()
    parser = _Parser(text)
    section: dict | None = None
    while True:
        parser.skip()
        if parser.pos >= len(text):
            return result
        if text[parser.pos] == "[":
            end = text.index("\n", parser.pos) if "\n" in text[parser.pos:] else len(text)
            header = text[parser.pos:end].strip()
            match = _HEADER.match(header)
            if match is None:
                raise ValueError(f"bad section header {header!r}")
            parser.pos = end
            kind = match.group(1)
            attributes = {key: value.strip('"') for key, value in _ATTRIBUTE.findall(match.group(2))}
            if kind == "gd_resource":
                result.script_class = attributes.get("script_class", "")
                section = None
            elif kind == "ext_resource":
                result.ext[attributes.get("id", "")] = (attributes.get("type", ""), attributes.get("path", ""))
                section = None
            elif kind == "sub_resource":
                section = {}
                result.subs[attributes.get("id", "")] = (attributes.get("type", ""), section)
            elif kind == "resource":
                section = result.resource
            else:
                section = None
            continue
        key = _KEY.match(text, parser.pos)
        if key is None:
            raise ValueError(f"expected a property at {parser.pos}: {text[parser.pos:parser.pos + 40]!r}")
        parser.pos = key.end()
        value = parser.value()
        if section is not None:
            section[key.group(1)] = value


def read(path: Path) -> TresFile:
    """Parses the .tres file at ``path``."""
    return parse(path.read_text(encoding="utf-8"))
