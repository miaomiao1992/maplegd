## The EXP a character needs from each level to the next: Classic World's table (docs/roadmap/cw-systems.md §3 and
## the client's own 64-bit copy, decomp/spec/exp.md; equal to v83 up to level 89).
class_name ExpTableData
extends Resource

## Classic World's table, built by the data tools.
const PATH: String = "res://server/data/exp_table_cw.tres"

## EXP to the next level, from level 1; the last level has none (the cap).
@export var exp_to_next: PackedInt64Array = PackedInt64Array()


## The highest level a character can reach.
func get_max_level() -> int:
	return exp_to_next.size() + 1


## The EXP needed to go from [param level] to the next, or -1 at the cap.
func get_exp_to_next(level: int) -> int:
	return exp_to_next[level - 1] if level >= 1 and level <= exp_to_next.size() else -1
