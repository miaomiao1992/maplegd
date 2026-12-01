## The weapon type links of cash weapons, converted from "Character/Weapon/LinkCashWeaponData.img" as the client
## has it (avatar.md 33).
class_name CashWeaponLinkData
extends Resource

## Weapon type (30 one-handed sword … 47 claw) → the type whose folder a cash weapon without one draws ("weaponType";
## live CW: every listed type → 30, and 30 isn't listed).
@export var weapon_types: Dictionary = { }
## The table's "action" list: "<action>|<frame>" → the "<action>|<frame>" standing in for it (heal|0 → alert|1, …).
## Kept as data; where the client applies it isn't traced (avatar.md 33), so nothing reads it.
@export var frames: Dictionary = { }


## The type [param weapon_type] links to, or −1 when the table doesn't list it.
func get_linked_type(weapon_type: int) -> int:
	return int(weapon_types.get(weapon_type, -1))
