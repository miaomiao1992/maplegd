## The server's half of beauty (items.md "Beauty, crates and stamps"): changing a character's hair, face or skin (the
## character's own [constant Packet.APPEARANCE], the others' new look), the direct cosmetic coupons (Consume
## 2542000-2542006 hair, 2897000-2897007 face: "spec/cosmetic" is the style; hair needs a matching gender, the same
## style is refused) and the salon coupons the scripts take ([BeautySalonScript]).
class_name ServerBeauty
extends RefCounted


## Sets [param session]'s appearance to [param appearance] and shows it to everyone.
static func set_appearance(session: ClientSession, appearance: Dictionary) -> void:
	var character: ServerCharacter = session.character
	character.appearance = appearance.duplicate()
	session.send_to_client(Packet.appearance_changed(character.appearance))
	if session.field != null:
		session.field.broadcast_others(session, Packet.user_look(character.id, character.get_look()))


## The look a cosmetic item gives [param character] ({} when it can't: no style, the wrong gender, the same style).
static func get_cosmetic_look(character: ServerCharacter, item: ItemData) -> Dictionary:
	var style: int = int(item.spec.get("cosmetic", 0))
	if style <= 0:
		return { }
	@warning_ignore("integer_division")
	var is_hair: bool = style / 10000 == 3
	var key: String = "hair" if is_hair else "face"
	if is_hair and get_style_gender(style) != -1 and get_style_gender(style) != character.stats.gender:
		return { }
	if int(character.appearance.get(key, 0)) == style:
		return { }
	var changed: Dictionary = character.appearance.duplicate()
	changed[key] = style
	return changed


## A hair or face's gender from its id (3x0xx / 2x0xx male, 3x1xx / 2x1xx female), -1 for the unisex 32xxx / 22xxx.
static func get_style_gender(style: int) -> int:
	@warning_ignore("integer_division")
	var digit: int = style / 1000 % 10
	return digit if digit <= 1 else -1


## Whether [param item] is a direct cosmetic coupon.
static func is_cosmetic(item: ItemData) -> bool:
	return item != null and int(item.spec.get("cosmetic", 0)) > 0
