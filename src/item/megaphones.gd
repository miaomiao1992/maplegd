## Megaphones' shared rules and wire codes (social.md "Megaphones and notices"): the kinds by item id, the Double
## Item Megaphones, the longest line, the event maps where super and item megaphones are refused, and which items
## are megaphones. Sending the lines is the server's ([ServerMegaphones]).
class_name Megaphones
extends RefCounted

## itemId % 10: 0 megaphone, 1 super megaphone, 6 item megaphone.
const KIND_MEGAPHONE: int = 0
const KIND_SUPER: int = 1
const KIND_ITEM: int = 6
## The Double Item Megaphones: two lines, two links.
const DOUBLE_ITEM: Array[int] = [5070016, 5070116]
const MAX_LENGTH: int = 60
## Super and item megaphones are silently refused here for non-GMs.
const EVENT_MAP_FIRST: int = 90000000
const EVENT_MAP_LAST: int = 99999999
const MEGAPHONE_FAMILY: int = 507


## Whether [param item_id] is a megaphone the clone handles.
static func is_megaphone(item_id: int) -> bool:
	@warning_ignore("integer_division")
	return item_id / 10000 == MEGAPHONE_FAMILY and item_id % 10 in [KIND_MEGAPHONE, KIND_SUPER, KIND_ITEM]
