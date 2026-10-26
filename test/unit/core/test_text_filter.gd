## TextFilter (core/text_filter.gd): only printable ASCII (32-126) can be typed, as in CW (English
## and symbols only; user report 2026-10-23).
extends "res://test/fixtures/cw_test.gd"


func test_printable_ascii_bounds() -> void:
	assert_false(TextFilter.is_typable(31))
	assert_true(TextFilter.is_typable(32), "space")
	assert_true(TextFilter.is_typable(126), "tilde")
	assert_false(TextFilter.is_typable(127), "delete")
	assert_false(TextFilter.is_typable(10), "newline")
	assert_false(TextFilter.is_typable(233), "e acute")


func test_keep_typable_drops_the_rest() -> void:
	assert_eq(TextFilter.keep_typable("Hi\tthere\n!"), "Hithere!")
	assert_eq(TextFilter.keep_typable("café 中文 ok"), "caf  ok")
	assert_eq(TextFilter.keep_typable(""), "")
	assert_eq(TextFilter.keep_typable("~!@#$%^&*()_+{}|:\"<>?"), "~!@#$%^&*()_+{}|:\"<>?")


func test_is_all_typable() -> void:
	assert_true(TextFilter.is_all_typable("Maple Story 123 !?"))
	assert_true(TextFilter.is_all_typable(""))
	assert_false(TextFilter.is_all_typable("tab\there"))
	assert_false(TextFilter.is_all_typable("über"))
