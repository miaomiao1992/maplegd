"""Exports the character creation rules: Etc/MakeCharInfo.img's looks and Etc/ForbiddenName.img's names."""
from __future__ import annotations

from ..godot.tres import PackedStringArray, TresDocument
from .common import ExportContext

CREATION_RULES_SCRIPT = "res://login/creation_rules.gd"
MAKE_CHAR_INFO_IMAGE = "Etc/MakeCharInfo.img"
FORBIDDEN_NAME_IMAGE = "Etc/ForbiddenName.img"
# The login stage: a map image of its own, converted like a map under its own name (map id -1).
LOGIN_STAGE_IMAGE = "UI/MapLogin.img"
LOGIN_STAGE_ID = -1
LOGIN_STAGE_OUTPUT = "map/login.tres"
# MakeCharInfo's part lists and the names the clone uses for them; only race 0 (Explorer) is loaded.
PARTS = {"face": "face", "hair": "hair", "shirt": "top", "pants": "bottom", "shoes": "shoes", "weapon": "weapon"}
GENDERS = {"male": 0, "female": 1}


def _child(node, name: str):
    for child in node:
        if child.name == name:
            return child
    return None


def _ids(node) -> list[int]:
    children = sorted((child for child in node if child.name.isdigit()), key=lambda child: int(child.name))
    return [int(child.resolve().value) for child in children]


def export_creation_rules(context: ExportContext) -> str:
    """Writes ``login/creation_rules.tres``: the choosable genders, skins, each gender's looks (hair with its
    colors) and the forbidden names (lowercase)."""
    race = _child(context.wz.image(MAKE_CHAR_INFO_IMAGE), "0")
    info = _child(race, "info")
    document = TresDocument(CREATION_RULES_SCRIPT, "CreationRules")
    document.properties["choosable_gender"] = int(_child(info, "choosableGender").value)
    document.properties["skins"] = [int(_child(skin, "id").value) - 12000
                                    for skin in sorted(_child(info, "skin"), key=lambda c: int(c.name))]
    looks = {}
    for gender_name, gender in GENDERS.items():
        node = _child(race, gender_name)
        parts = {clone_name: _ids(_child(node, wz_name)) for wz_name, clone_name in PARTS.items()}
        # Each listed hair has its 8 colors under hair/color/<listed id> (the color is the id's last digit).
        colors = _child(_child(node, "hair"), "color")
        parts["hair_colors"] = {hair: _ids(_child(colors, str(hair))) for hair in parts["hair"]}
        looks[gender] = parts
    document.properties["looks"] = looks
    names = sorted({str(child.resolve().value).lower() for child in context.wz.image(FORBIDDEN_NAME_IMAGE)})
    document.properties["forbidden_names"] = PackedStringArray(names)
    return context.write(document, "login/creation_rules.tres")
