## NewItemMark (ui/new_item_mark.gd; ui-windows.md inventory rule 6): which inventory change marks a slot, how the
## mark follows its item, and what clears it.
extends GutTest

const USE: int = ItemData.Tab.USE
const POTION: int = 2000000
const APPLE: int = 2010000


func _change(mark: NewItemMark, before: Dictionary, after: Dictionary) -> void:
	var changed: Array = []
	for slot: int in before.keys() + after.keys():
		if slot not in changed and before.get(slot, []) != after.get(slot, []):
			changed.append(slot)
	mark.note(USE, before, after, changed)


func test_a_gain_marks_its_slot_and_replaces_the_old_mark() -> void:
	var mark := NewItemMark.new()
	_change(mark, { }, { 1: [POTION, 5] })
	assert_eq([mark.tab, mark.slot], [USE, 1], "a new stack")
	_change(mark, { 1: [POTION, 5] }, { 1: [POTION, 5], 3: [APPLE, 1] })
	assert_eq(mark.slot, 3, "the next gain takes the mark")
	_change(mark, { 1: [POTION, 5], 3: [APPLE, 1] }, { 1: [POTION, 8], 3: [APPLE, 1] })
	assert_eq(mark.slot, 1, "a merge into a stack counts")


func test_the_mark_follows_a_move_and_goes_when_the_stack_shrinks() -> void:
	var mark := NewItemMark.new()
	_change(mark, { }, { 1: [POTION, 5] })
	_change(mark, { 1: [POTION, 5] }, { 4: [POTION, 5] })
	assert_eq(mark.slot, 4, "moved with its item")
	_change(mark, { 4: [POTION, 5], 2: [APPLE, 1] }, { 4: [APPLE, 1], 2: [POTION, 5] })
	assert_eq(mark.slot, 2, "a swap carries it along")
	_change(mark, { 2: [POTION, 5] }, { 2: [POTION, 4] })
	assert_false(mark.is_marked(), "used one: the stack shrank")


func test_removal_and_equipping_clear_it_and_other_slots_do_not() -> void:
	var mark := NewItemMark.new()
	_change(mark, { }, { 1: [POTION, 5] })
	_change(mark, { 1: [POTION, 5], 2: [APPLE, 2] }, { 1: [POTION, 5], 2: [APPLE, 1] })
	assert_eq(mark.slot, 1, "another stack shrinking leaves it")
	_change(mark, { 1: [POTION, 5] }, { })
	assert_false(mark.is_marked(), "dropped")
	_change(mark, { }, { 1: [1302000, 1] })
	_change(mark, { 1: [1302000, 1] }, { -11: [1302000, 1] })
	assert_false(mark.is_marked(), "equipped")
	_change(mark, { 5: [APPLE, 1] }, { 5: [APPLE, 1], -11: [1302000, 1] })
	assert_false(mark.is_marked(), "never on a worn slot")


## Taking an equip off or swapping two is no gain: the worn one counts (the user, 2026-10-29).
func test_unequipping_or_swapping_marks_nothing() -> void:
	var mark := NewItemMark.new()
	_change(mark, { -11: [1302000, 1] }, { 3: [1302000, 1] })
	assert_false(mark.is_marked(), "taken off")
	_change(mark, { -11: [1302000, 1], 3: [1322005, 1] }, { -11: [1322005, 1], 3: [1302000, 1] })
	assert_false(mark.is_marked(), "swapped")
