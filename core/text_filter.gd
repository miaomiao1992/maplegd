## What can be typed (user report, 2026-10-23: CW takes English and symbols only): printable ASCII, codes 32-126.
class_name TextFilter
extends RefCounted

const FIRST_PRINTABLE: int = 32
const LAST_PRINTABLE: int = 126


static func is_typable(code: int) -> bool:
	return code >= FIRST_PRINTABLE and code <= LAST_PRINTABLE


## [param text] without the characters that can't be typed.
static func keep_typable(text: String) -> String:
	var kept: String = ""
	for index: int in text.length():
		if is_typable(text.unicode_at(index)):
			kept += text[index]
	return kept


## Whether every character of [param text] can be typed.
static func is_all_typable(text: String) -> bool:
	for index: int in text.length():
		if not is_typable(text.unicode_at(index)):
			return false
	return true
