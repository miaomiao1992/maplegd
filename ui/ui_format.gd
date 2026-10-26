## Number formats the UI shares.
class_name UiFormat
extends RefCounted


## [param value] with commas every three digits ("97,097"), as the client's FormatInt64Commas.
## Deprecated: use [method TextFormat.group_digits].
static func group_digits(value: int) -> String:
	return TextFormat.group_digits(value)
