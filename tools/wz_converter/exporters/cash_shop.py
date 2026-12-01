"""Exports the Cash Shop's catalog (decomp/spec/login-and-channels.md "The Cash Shop window"): Etc/Commodity.img (every
commodity by SN), Etc/CashShopCategory.img (the tabs and their sub-tabs) and Etc/CashPackage.img (each package item's
commodity SNs)."""
from __future__ import annotations

from ..godot.tres import TresDocument, TypedArray
from ..wz import NodeKind
from .common import ExportContext, numbered_children

CASH_SHOP_SCRIPT = "res://item/data/cash_shop_data.gd"
COMMODITY_IMAGE = "Etc/Commodity.img"
CATEGORY_IMAGE = "Etc/CashShopCategory.img"
PACKAGE_IMAGE = "Etc/CashPackage.img"


def _ints(node) -> list[int]:
    return [int(child.resolve().value) for child in numbered_children(node.resolve())] if node is not None else []


def commodities(context: ExportContext) -> dict[int, dict]:
    """Every commodity by SN: its integer fields as the client reads them."""
    result = {}
    if not context.wz.has_image(COMMODITY_IMAGE):
        return result
    for entry in context.wz.image(COMMODITY_IMAGE):
        node = entry.resolve()
        values = {}
        for name, child in node.children.items():
            value = child.resolve()
            if value.kind is NodeKind.INT:
                values[name] = int(value.value)
            elif value.kind is NodeKind.STRING and str(value.value).lstrip("-").isdigit():
                values[name] = int(value.value)
        if "SN" in values:
            result[values["SN"]] = values
    return result


def packages(context: ExportContext) -> dict[int, list[int]]:
    """Each package item id (9100000-9109999) → the commodity SNs it holds."""
    result = {}
    if not context.wz.has_image(PACKAGE_IMAGE):
        return result
    for entry in context.wz.image(PACKAGE_IMAGE):
        if entry.name.isdigit():
            result[int(entry.name)] = _ints(entry.resolve().child("SN"))
    return result


def sold_item_ids(context: ExportContext) -> list[int]:
    """The item ids the shop sells: every on-sale commodity's and every SN its packages hold."""
    table = commodities(context)
    held = packages(context)
    ids = set()
    for values in table.values():
        if not values.get("OnSale", 0):
            continue
        item_id = values.get("ItemId", 0)
        ids.add(item_id)
        for sn in held.get(item_id, []):
            if sn in table:
                ids.add(table[sn].get("ItemId", 0))
    ids.discard(0)
    return sorted(ids)


def export_cash_shop(context: ExportContext) -> str | None:
    """Writes ``assets/etc/cash_shop.tres`` (CashShopData): the categories (each with its sub-tabs: name, the listed
    SNs, the category scopes), the commodities and the packages."""
    if not context.wz.has_image(CATEGORY_IMAGE):
        return None
    categories = []
    for category in numbered_children(context.wz.image(CATEGORY_IMAGE)):
        node = category.resolve()
        subs = []
        for sub in numbered_children(node):
            sub_node = sub.resolve()
            subs.append({"name": sub_node.get_string("name"), "sns": _ints(sub_node.child("commoditySN")),
                         "scope": _ints(sub_node.child("scope"))})
        categories.append({"name": node.get_string("name"), "subs": subs})
    document = TresDocument(CASH_SHOP_SCRIPT, "CashShopData")
    document.properties.update({
        "categories": TypedArray("Dictionary", categories),
        "commodities": commodities(context),
        "packages": {item_id: TypedArray("int", sns) for item_id, sns in packages(context).items()},
    })
    return context.write(document, "etc/cash_shop.tres")
