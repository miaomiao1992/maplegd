## The EXP a character needs from each level to the next: Classic World's table (docs/roadmap/cw-systems.md §3,
## equal to v83 up to level 89). The client's built-in copy (decomp/notes/lifecycle/exp_table_cw.tsv) agrees up to
## level 96 and holds 2^31 for 97-99.
class_name ExpTableData
extends Resource

## EXP to the next level, from level 1; the last level has none (the cap).
@export var exp_to_next: PackedInt64Array = PackedInt64Array()


## The highest level a character can reach.
func get_max_level() -> int:
	return exp_to_next.size() + 1


## The EXP needed to go from [param level] to the next, or -1 at the cap.
func get_exp_to_next(level: int) -> int:
	return exp_to_next[level - 1] if level >= 1 and level <= exp_to_next.size() else -1
