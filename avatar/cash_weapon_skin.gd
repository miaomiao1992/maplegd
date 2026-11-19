## Which frames a cash weapon (170xxxx) draws over the worn weapon (avatar.md 33; CActionMan::LoadPartAction): its
## folder named after the weapon's type; a cash weapon without that folder, or whose folder lacks the action, takes
## the type "LinkCashWeaponData.img" links ([CashWeaponLinkData]; 30 in live CW) unless its
## "exceptLinkCashWeaponData" is set. No folder either way draws no weapon at all.
class_name CashWeaponSkin
extends RefCounted

## The item family (id / 10000) of cash weapons.
const FAMILY: int = 170
## A cash weapon with this info draws only its own weapon type folders.
const EXCEPT_LINK_KEY: String = "exceptLinkCashWeaponData"
## A frame piece whose name starts with this is an effect piece (avatar.md 33a), switched by the character's Effects
## Settings; the weapon pieces ("weapon", "weaponL", …) always draw.
const EFFECT_PIECE_PREFIX: String = "effect"


## Whether [param item_id] is a cash weapon: drawn over the worn weapon, never a weapon of its own.
static func is_skin(item_id: int) -> bool:
	@warning_ignore("integer_division")
	return item_id / 10000 == FAMILY


## The weapon type code of weapon [param weapon_id] (30 one-handed sword, 31 axe, 32 blunt weapon, 33 dagger, 37
## wand, 38 staff, 40–42 two-handed sword / axe / blunt weapon, 43 spear, 44 polearm, 45 bow, 46 crossbow, 47 claw).
static func get_weapon_type(weapon_id: int) -> int:
	@warning_ignore("integer_division")
	return weapon_id / 10000 % 100


## Whether [param skin] never takes a linked folder.
static func is_link_excepted(skin: AvatarPartData) -> bool:
	return int(skin.info.get(EXCEPT_LINK_KEY, 0)) != 0


## Whether frame piece [param piece_name] of a cash weapon is an effect piece.
static func is_effect_piece(piece_name: StringName) -> bool:
	return String(piece_name).begins_with(EFFECT_PIECE_PREFIX)


## Whether a character with Effects Settings [param options] ([EffectOptions]) draws a cash weapon's effect pieces
## (avatar.md 33a; CActionMan::LoadPartAction): Jump Effects decides for a [param jumping] frame (the action is jump,
## or the piece comes from the jump action), Default Effects for every other.
static func shows_effect_pieces(options: int, jumping: bool) -> bool:
	return EffectOptions.is_on(options, EffectOptions.Flag.WP_JUMP if jumping else EffectOptions.Flag.WP_NORMAL)


## The frames [param skin] draws for [param action] over a weapon of type [param weapon_type]; empty when it draws
## nothing.
static func get_frames(skin: AvatarPartData, weapon_type: int, action: StringName, links: CashWeaponLinkData) -> Array:
	var frames: Array = skin.get_type_frames(weapon_type, action)
	if not frames.is_empty() or links == null or is_link_excepted(skin):
		return frames
	var linked: int = links.get_linked_type(weapon_type)
	return skin.get_type_frames(linked, action) if linked >= 0 else []
