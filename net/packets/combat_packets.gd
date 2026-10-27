## Attacks and hits (combat.md): the client's attacks and the damage it took, and the hit results.
## The ops stay in [Packet], the op registry.
class_name CombatPackets
extends RefCounted

## UserHit's result (decomp/spec/combat.md): a hit, an avoided attack, a guarded one.
const HIT_RESULT_HIT: int = 1
const HIT_RESULT_MISS: int = 2
const HIT_RESULT_GUARD: int = 3


## An attack: [param targets] holds one entry per mob, {"id", "damage": Array[int] (one per line), "delays":
## Array[int] (ms after the attack starts)}; [param skill_id] at [param skill_level] (0 for none).
## An attack; a shot also names its ammunition, [param bullet] = [Use-tab slot, item id, count] (empty for none).
## [param soul_arrow]: the Soul Arrow skill a shot flew under (0 for none; items.md "Ammo" 5).
static func attack(
	op: int,
	skill_id: int,
	skill_level: int,
	targets: Array,
	bullet: Array = [],
	soul_arrow: int = 0,
) -> Dictionary:
	return {
		"op": op,
		"skill_id": skill_id,
		"skill_level": skill_level,
		"targets": targets,
		"bullet": bullet,
		"soul_arrow": soul_arrow,
	}


## [param result]: [constant HIT_RESULT_HIT], [constant HIT_RESULT_MISS] (avoided) or
## [constant HIT_RESULT_GUARD] (damage 0 for the last two).
## [param mob_id] / [param attack_index]: the mob object and its attack index (−1 for a touch), so the server can apply
## the attack's disease (buffs.md 9).
## [param reflect]: Invincible's reflected damage on the touching mob (combat.md 47; 0 without it).
static func user_hit(
	damage: int,
	result: int = HIT_RESULT_HIT,
	mob_id: int = 0,
	attack_index: int = -1,
	reflect: int = 0,
) -> Dictionary:
	return {
		"op": Packet.USER_HIT,
		"damage": damage,
		"result": result,
		"mob_id": mob_id,
		"attack": attack_index,
		"reflect": reflect,
	}
