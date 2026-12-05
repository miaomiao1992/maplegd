## Palettes' shared rules (decomp/spec/items.md 10 "Palettes"): the five palette items, the type each maps to, why
## one can't be used on a Deco item (the client asks the same before sending) and the mode a use runs in. Three of
## them let the player pick the color in the picker window ([PalettePickerWindow]); the Mystery Palette's color is
## the server's roll and the Cleanser takes a dye off. The dyeing itself is the server's ([ServerPalettes]).
class_name Palettes
extends RefCounted

## The Premium Coloring Prism: Label items only (type 1).
const COLORING_PRISM: int = 5782000
const PALETTE_CLEANSER: int = 5782001
const MYSTERY_PALETTE: int = 5782002
## CW renamed 5782003 "Coloring Prism Pro" → "Premium Palette" in the 2026-11-18 build and gave `colorvar 1` to 139
## more cash equips with it (decomp/notes/builds/2026-11-18/data_items.md). Type 3: any dyeable Deco item.
const PREMIUM_PALETTE: int = 5782003
## The Weapon Effect Prism: a Deco weapon's effect (type 4), leaving the weapon's own dye alone.
const WEAPON_EFFECT_PRISM: int = 5782004
const RING_FAMILY: int = 111

## The palette type `CWvsContext__UsePaletteOnItem_q` maps each item to (items.md 10 "The picker window"). Types 1,
## 3 and 4 open the picker; 2 (the Cleanser) and 100 (the Mystery Palette) ask and send straight away.
const TYPES: Dictionary[int, int] = {
	COLORING_PRISM: 1,
	PALETTE_CLEANSER: 2,
	MYSTERY_PALETTE: 100,
	PREMIUM_PALETTE: 3,
	WEAPON_EFFECT_PRISM: 4,
}
## The types whose color the player picks.
const PICKER_TYPES: Array[int] = [1, 3, 4]

## The refusals, by palette, from the client's own `String/StringTable.img` (frozen CW v2.1.0):
## SID_GAMEMSG_COLORING_PRISM_CANT_USE, ..._ALL_CANT_USE, ..._EFFECT_CANT_USE. The Mystery Palette has no entry of
## its own and falls back to its type's SP 6197, the Cleanser to SP 6191. The texts' own wording calls the palettes
## "Palette", "Palette Pro" and "Weapon Effect Palette" rather than their item names.
const NOT_LABEL: String = (
	"Palette can only be used on untradable Special Label, Red Label, Black Label, and Master Label items that are "
	+ "not time-restricted."
)
const NOT_DECORATION: String = (
	"You can only use a Palette Pro can on untradable decoration items. They cannot be used on temporary items, "
	+ "Rings, Pet Equipment, or items that cannot use palettes."
)
const NOT_EFFECT_WEAPON: String = (
	"Weapon Effect Palettes can only be used on untradable decoration weapon items that include effects, and "
	+ "cannot be used on duration items or items that cannot have palettes applied."
)
## SP 6197.
const NOT_MYSTERY_LABEL: String = "The Mystery Palette can only be used on untradable Label items."
## SP 6191.
const NOT_DYED: String = (
	"The Palette Cleanser can be used only on items that have had their colors change with a Palette."
)
const REFUSALS: Dictionary[int, String] = {
	COLORING_PRISM: NOT_LABEL,
	PALETTE_CLEANSER: NOT_DYED,
	MYSTERY_PALETTE: NOT_MYSTERY_LABEL,
	PREMIUM_PALETTE: NOT_DECORATION,
	WEAPON_EFFECT_PRISM: NOT_EFFECT_WEAPON,
}


static func is_palette(item_id: int) -> bool:
	return TYPES.has(item_id)


## [param item_id]'s palette type (0 when it isn't a palette).
static func get_type(item_id: int) -> int:
	return TYPES.get(item_id, 0)


## Whether [param item_id] dyes an item (the Cleanser takes a dye off instead).
static func dyes(item_id: int) -> bool:
	return is_palette(item_id) and item_id != PALETTE_CLEANSER


## Whether [param item_id] opens the picker window, where the player chooses the color.
static func picks_color(item_id: int) -> bool:
	return get_type(item_id) in PICKER_TYPES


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
	# The Weapon Effect Prism dyes a weapon's effect. Whether the weapon has one ("items that include effects") is
	# not checked: the clone draws no item-effect layers.
	if palette_id == WEAPON_EFFECT_PRISM and not EquipSlots.is_weapon(item_id):
		return refusal
	if palette_id == PALETTE_CLEANSER and Dye.of(data).is_empty() and Dye.effect_of(data).is_empty():
		return refusal
	return ""
