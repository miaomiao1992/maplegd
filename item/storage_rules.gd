## Storage's shared rules (decomp/spec/npcs.md "Storage"): a new storage's slots, Portable Storage and its NPC, and
## the citizens' put discount. The storage itself is the server's ([ServerStorage]).
class_name StorageRules
extends RefCounted

## Slots a new storage has (docs/roadmap/cw-systems.md 13: 50 per the Mr. Lee page; the 5-slot coupons up to 150
## aren't modeled).
const DEFAULT_SLOTS: int = 50
## Portable Storage (cash 5450000, "unlimited for 30 days": never used up; items.md "Portable Storage"): the
## storage window from its NPC 9090000 (no fee). Its 1-hour "useCooldown" starts when the window closes (M, per SP
## 6263) and is kept in real time on the character, so a relog doesn't reset it.
const PORTABLE_STORAGE: int = 5450000
const PORTABLE_STORAGE_NPC: int = 9090000


## The put discount (percent) keeper [param npc] gives a character with citizenship record [param citizenship].
static func get_citizen_discount(npc: NpcData, citizenship: String) -> int:
	var town: int = int(npc.info.get("citizenshipTown", 0))
	if town == 0 or Citizenship.get_active_town(citizenship) != town:
		return 0
	return Citizenship.get_storage_discount(Citizenship.get_active_grade(citizenship))
