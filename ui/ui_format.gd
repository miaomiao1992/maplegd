## Number formats the UI shares.
class_name UiFormat
extends RefCounted


## [param value] with commas every three digits ("97,097"), as the client's FormatInt64Commas.
static func group_digits(value: int) -> String:
	var text: String = str(absi(value))
	var grouped: String = ""
	while text.length() > 3:
		grouped = "," + text.right(3) + grouped
		text = text.left(-3)
	return ("-" if value < 0 else "") + text + grouped
