## The reset scrolls' shared rules (decomp/spec/items.md "Special consumables" 3): the AP Reset Scroll (cash
## 5050100) and the SP Reset Scroll (5051001), and when a character may use one (the client's checks). The reset
## itself is the server's ([ServerStatReset]).
class_name StatReset
extends RefCounted

const AP_RESET: int = 5050100
const SP_RESET: int = 5051001
const AP_RESET_LEVEL: int = 10


## Whether [param item_id] is one of the reset scrolls.
static func is_reset(item_id: int) -> bool:
	return item_id == AP_RESET or item_id == SP_RESET


## Whether [param stats] may use reset scroll [param item_id] (the client's checks, items.md 3).
static func can_use(stats: CharacterStats, item_id: int) -> bool:
	if item_id == AP_RESET:
		return stats.level >= AP_RESET_LEVEL and CharacterGrowth.can_reset_ap(stats)
	return item_id == SP_RESET and not CharacterGrowth.get_resettable_skills(stats).is_empty()
