## Parties' shared wire values (social.md "Party"): a member's channel while offline and the Pick-Up Rights modes.
## The parties themselves live on the server ([ServerParties], [ServerParty]).
class_name Parties
extends RefCounted

## A member's channel while offline (as v83's party data).
const OFFLINE: int = -2
## The Pick-Up Rights modes (social.md "Party" 8; drops.md 20a): the top damage dealer first, any member, or the
## leader only. A new party has [constant LOOT_CONTRIBUTION].
const LOOT_CONTRIBUTION: int = 0
const LOOT_ALL: int = 1
const LOOT_LEADER: int = 2
const LOOT_MODE_COUNT: int = 3


## The mode the leader's Pick-Up Rights button asks for after [param mode]: Contribution, All, Party Leader, around.
static func get_next_loot_mode(mode: int) -> int:
	return posmod(mode + 1, LOOT_MODE_COUNT)


static func is_loot_mode(mode: int) -> bool:
	return mode >= 0 and mode < LOOT_MODE_COUNT
