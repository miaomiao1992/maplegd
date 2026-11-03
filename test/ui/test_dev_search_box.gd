## The dev tools' search box (ui/dev_search_box.gd): every match from 2 characters, the list following its edit, and
## each match's index icon (the user, 2026-11-03).
extends "res://test/fixtures/cw_test.gd"


func _make(categories: Array[String]) -> DevSearchBox:
	var holder: Control = add_child_autofree(Control.new())
	var box := DevSearchBox.new()
	box.categories = categories
	box.build()
	holder.add_child(box)
	box.size = Vector2(240, 30)
	return box


func test_matches_show_from_two_characters_without_a_cap() -> void:
	var box: DevSearchBox = _make(["items", "equips"])
	var list: ItemList = box.get_node(^"Matches")
	box.call(&"_on_text_changed", "p")
	assert_false(list.visible, "one character: nothing yet")
	box.call(&"_on_text_changed", "po")
	assert_gt(list.item_count, 12, "no cap")


func test_the_list_follows_its_edit() -> void:
	var box: DevSearchBox = _make(["items"])
	box.call(&"_on_text_changed", "potion")
	await wait_process_frames(1)
	var list: ItemList = box.get_node(^"Matches")
	(box.get_parent() as Control).position += Vector2(50, 40)
	await wait_process_frames(2)
	var edit: LineEdit = box.get_node(^"Edit")
	assert_eq(list.global_position, edit.global_position + Vector2(0, edit.size.y))


func test_index_icons() -> void:
	var item: Array = DevSearchBox.load_index("items")[0]
	assert_not_null(DevSearchBox.make_icon(item[2]), "a region")
	var face: Array = DevSearchBox.load_index("faces")[0]
	var composed: Texture2D = DevSearchBox.make_icon(face[2])
	assert_not_null(composed, "layers")
	assert_null(DevSearchBox.make_icon(null), "none")
