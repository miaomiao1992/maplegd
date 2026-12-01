"""Exports Map/Physics.img as the project's PhysicsConstants resource."""
from __future__ import annotations

import re

from ..godot.tres import TresDocument
from .common import ExportContext

PHYSICS_SCRIPT = "res://physics/physics_constants.gd"
PHYSICS_IMAGE = "Map/Physics.img"


def _snake_case(name: str) -> str:
    return re.sub(r"(?<=[a-z0-9])([A-Z])", r"_\1", name).lower()


def export_physics(context: ExportContext) -> str:
    """Writes ``assets/physics/physics_constants.tres`` from the client's Physics.img."""
    root = context.wz.image(PHYSICS_IMAGE)
    document = TresDocument(PHYSICS_SCRIPT, "PhysicsConstants")
    for node in root:
        document.properties[_snake_case(node.name)] = float(node.value)
    return context.write(document, "physics/physics_constants.tres")
