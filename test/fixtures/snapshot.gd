## Golden-file snapshots: pins a value (a packet, a table of rolls, a node tree)
## to a text file under res://test/fixtures/snapshots/. The first run writes
## the file and passes; later runs fail when the value changes.
##
## To accept a deliberate change, delete the file (or run with the
## environment variable UPDATE_SNAPSHOTS=1) and run the suite again.
extends RefCounted

const ROOT: String = "res://test/fixtures/snapshots"


## Asserts that [param value] matches the snapshot [param snapshot_name]
## ("folder/name", no extension) through [param test].
static func check(test: GutTest, snapshot_name: String, value: Variant) -> void:
	var text: String = var_to_str(value) + "\n"
	var path: String = "%s/%s.txt" % [ROOT, snapshot_name]
	var update: bool = OS.get_environment("UPDATE_SNAPSHOTS") == "1"
	if update or not FileAccess.file_exists(path):
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		test.pass_test("snapshot written: %s" % path)
		return
	var expected: String = FileAccess.get_file_as_string(path)
	if expected == text:
		test.pass_test("snapshot matches: %s" % snapshot_name)
		return
	test.fail_test("snapshot %s differs:\n%s" % [snapshot_name, first_difference(expected, text)])


## The first line where [param expected] and [param actual] differ, for the
## failure message.
static func first_difference(expected: String, actual: String) -> String:
	var old_lines: PackedStringArray = expected.split("\n")
	var new_lines: PackedStringArray = actual.split("\n")
	for index: int in maxi(old_lines.size(), new_lines.size()):
		var old_line: String = old_lines[index] if index < old_lines.size() else "<end>"
		var new_line: String = new_lines[index] if index < new_lines.size() else "<end>"
		if old_line != new_line:
			return "line %d\n  expected: %s\n  actual:   %s" % [
				index + 1,
				old_line.left(300),
				new_line.left(300),
			]
	return "(no line differs)"
