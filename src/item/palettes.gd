## Palettes' shared rules (decomp/spec/items.md 10 "Palettes"): the Mystery Palette and the Palette Cleanser, and why
## one can't be used on a Deco item (the client asks the same before sending). The dyeing itself is the server's
## ([ServerPalettes]).
class_name Palettes
extends RefCounted

const MYSTERY_PALETTE: int = 5782002
const PALETTE_CLEANSER: int = 5782001
const RING_FAMILY: int = 111
## SP 6187 / 6181: the refusals.
const NOT_LABEL: String = "The Mystery Palette can only be used on untradable Label items."
const NOT_DYED: String = (
	"The Palette Cleanser can be used only on items that have had their colors change with a Palette."
)


static func is_palette(item_id: int) -> bool:
	return item_id == MYSTERY_PALETTE or item_id == PALETTE_CLEANSER


## Why [param palette_id] can't be used on the Deco entry [param entry] ("" when it can).
static func get_refusal(palette_id: int, entry: Array) -> String:
	var refusal: String = NOT_LABEL if palette_id == MYSTERY_PALETTE else NOT_DYED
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
	if palette_id == MYSTERY_PALETTE and int(item.info.get("colorvar", 0)) != 1:
		return refusal
	if palette_id == PALETTE_CLEANSER and Dye.of(data).is_empty():
		return refusal
	return ""
