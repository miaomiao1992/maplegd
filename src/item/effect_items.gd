## Effect items' shared rules (cash 501xxxx; decomp/spec/ui-windows.md item keys, "501xxxx effects"): which items are
## effect items and the QuestEx record the active one is kept in. Turning one on is the server's ([ServerEffectItems]).
class_name EffectItems
extends RefCounted

const FAMILY: int = 501
const RECORD: int = 27038
const KEY: String = "itemid"


## Whether [param item_id] is an effect item.
static func is_effect_item(item_id: int) -> bool:
	@warning_ignore("integer_division")
	return item_id / 10000 == FAMILY
