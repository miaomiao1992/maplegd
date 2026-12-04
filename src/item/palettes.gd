## Palettes' shared rules (decomp/spec/items.md 10 "Palettes"): the Mystery Palette, the Premium Palette and the
## Palette Cleanser, and why one can't be used on a Deco item (the client asks the same before sending). The dyeing
## itself is the server's ([ServerPalettes]).
class_name Palettes
extends RefCounted

const MYSTERY_PALETTE: int = 5782002
## CW renamed 5782003 "Coloring Prism Pro" → "Premium Palette" in the 2026-11-18 build and gave `colorvar 1` to 139
## more cash equips with it (decomp/notes/builds/2026-11-18/data_items.md). Live it is a choose-your-color prism
## (its description and `UI/ColoringPrism.img/ColoringPrism`, palette type 3); the clone dyes at random like the
## Mystery Palette until that window is built.
const PREMIUM_PALETTE: int = 5782003
const PALETTE_CLEANSER: int = 5782001
const RING_FAMILY: int = 111
## The refusals, by palette, from the client's own StringTable (`String/StringTable.img`, frozen CW v2.1.0): the
## Mystery Palette's SID_GAMEMSG_COLORING_PRISM_CANT_USE, the Premium Palette's ..._ALL_CANT_USE (which names
## decoration items, not the Starlight badge: that string belongs to the Coloring Prism 5782000) and the
## Cleanser's SP 6181. The client's own wording calls both of the latter "Palette Pro".
const NOT_LABEL: String = "The Mystery Palette can only be used on untradable Label items."
const NOT_DECORATION: String = (
	"You can only use a Palette Pro can on untradable decoration items. They cannot be used on temporary items, "
	+ "Rings, Pet Equipment, or items that cannot use palettes."
)
const NOT_DYED: String = (
	"The Palette Cleanser can be used only on items that have had their colors change with a Palette."
)
const REFUSALS: Dictionary[int, String] = {
	MYSTERY_PALETTE: NOT_LABEL,
	PREMIUM_PALETTE: NOT_DECORATION,
	PALETTE_CLEANSER: NOT_DYED,
}


static func is_palette(item_id: int) -> bool:
	return REFUSALS.has(item_id)


## Whether [param item_id] dyes an item (the Cleanser takes a dye off instead).
static func dyes(item_id: int) -> bool:
	return item_id == MYSTERY_PALETTE or item_id == PREMIUM_PALETTE


## Why [param palette_id] can't be used on the Deco entry [param entry] ("" when it can).
static func get_refusal(palette_id: int, entry: Array) -> String:
	var refusal: String = str(REFUSALS.get(palette_id, NOT_DYED))
	if entry.is_empty():
		return refusal
	var item_id: int = int(entry[0])
	var item: ItemData = Assets.item(item_id)
	var data: Dictionary = entry[2] if entry.size() > 2 and entry[2] is Dictionary else { }
	if (
		item == null or item_id < 1000000 or item_id >= 2000000 or int(item.info.get("cash", 0)) == 0
		or EquipSlots.get_slot(item_id) == EquipSlots.PET_EQUIP or EquipSlots.get_family(item_id) == RING_FAMILY
		or int(item.info.get("noPrism", 0)) != 0 or int(item.info.get("noTradeLimitCash", 0)) != 0
		or bool(data.get(Crates.EXCHANGEABLE_KEY, false)) or int(data.get(CashShopRules.EXPIRE_KEY, 0)) > 0
	):
		return refusal
	# Only a `colorvar` item can be dyed at all ("items that cannot use palettes"); every CW `colorvar` is 1.
	if dyes(palette_id) and int(item.info.get("colorvar", 0)) != 1:
		return refusal
	if palette_id == PALETTE_CLEANSER and Dye.of(data).is_empty():
		return refusal
	return ""
