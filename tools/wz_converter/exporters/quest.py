"""Exports Classic World's quests (Quest/QuestData/<id>.img: QuestInfo, Check/0|1, Act/0|1, Say; decomp/spec/quests.md
"Data") as one QuestData resource each, plus a QuestIndexData listing every quest and, per NPC, the quests it starts
or completes. Unreleased quests (a pack's pack_ignore) stay out like other content."""
from __future__ import annotations

import re

from ..godot.tres import TresDocument
from .common import ExportContext, to_variant

QUEST_SCRIPT = "res://quest/data/quest_data.gd"
INDEX_SCRIPT = "res://quest/data/quest_index_data.gd"
QUEST_DIR = "Quest/QuestData/"
CATEGORY_IMAGE = "Quest/QuestCategory.img"


def quest_ids(context: ExportContext) -> list[int]:
    """Every quest id the client has data for."""
    ids = []
    for path in context.wz.image_paths(QUEST_DIR):
        match = re.fullmatch(re.escape(QUEST_DIR) + r"(\d+)\.img", path)
        if match:
            ids.append(int(match.group(1)))
    return sorted(ids)


def _part(root, path: str) -> dict:
    node = root.child(path)
    value = to_variant(node) if node is not None else {}
    return value if isinstance(value, dict) else {}


def export_quest(context: ExportContext, quest_id: int) -> tuple[str, dict] | None:
    """Converts quest ``quest_id`` into ``assets/quest/<id>.tres``; returns its path and its start / complete NPCs."""
    path = f"{QUEST_DIR}{quest_id}.img"
    if not context.wz.has_image(path):
        return None
    root = context.wz.image(path)
    info = _part(root, "QuestInfo")
    start = _part(root, "Check/0")
    complete = _part(root, "Check/1")
    document = TresDocument(QUEST_SCRIPT, "QuestData")
    document.properties.update({
        "id": quest_id,
        "quest_name": str(info.get("name", "")),
        "info": info,
        "start_check": start,
        "complete_check": complete,
        "start_act": _part(root, "Act/0"),
        "complete_act": _part(root, "Act/1"),
        "say": _part(root, "Say"),
    })
    npcs = {"start": int(start.get("npc", 0) or 0), "complete": int(complete.get("npc", 0) or 0)}
    return context.write(document, f"quest/{quest_id}.tres"), npcs


def export_quests(context: ExportContext) -> str:
    """Converts every quest and writes ``assets/quest/index.tres``: the ids, the NPCs' quests and QuestCategory."""
    ids = []
    by_npc: dict[int, list[int]] = {}
    for quest_id in quest_ids(context):
        result = export_quest(context, quest_id)
        if result is None:
            continue
        ids.append(quest_id)
        for npc in set(result[1].values()):
            if npc:
                by_npc.setdefault(npc, []).append(quest_id)
    document = TresDocument(INDEX_SCRIPT, "QuestIndexData")
    category = to_variant(context.wz.image(CATEGORY_IMAGE)) if context.wz.has_image(CATEGORY_IMAGE) else {}
    document.properties.update({"quest_ids": ids, "npc_quests": by_npc,
                                "categories": category if isinstance(category, dict) else {}})
    return context.write(document, "quest/index.tres")
