## Whether the converted client data the game runs on is there (docs/converting-assets.md).
##
## Maple.GD ships no MapleStory content: every sprite, sound, font and client-derived table comes from
## converting a Classic World installation with tools/wz_converter. Without it nothing loads, so the game says
## so once, in one place, instead of failing resource by resource behind a black screen.
class_name AssetCheck

## A file the conversion always writes, so its absence means the root holds no converted client.
const LOGIN_MAP: String = "map/login.tres"
## An image the conversion always writes. Godot imports a .png into its own format and leaves a ".import"
## beside it; until that has happened the textures cannot be loaded, however complete the conversion is.
const LOGIN_IMAGE: String = "ui/Login.png"
## What to do about that.
const IMPORT: String = "Open the project in Godot once, or run: godot --headless --path src --import"
## Tables read straight out of the client's own data, rebuilt rather than shipped (src/.gitignore).
const SERVER_DATA: PackedStringArray = [
	"res://server/data/craft_recipes.json",
	"res://server/data/recurring_quest_groups.json",
]
## What to do about any of it.
const HOW: String = "See docs/converting-assets.md for converting the client's data and importing it."


## Why [param asset_root] cannot be played, or "" when it can. An empty root is the editor's "no assets
## wanted" and is never a problem.
static func asset_problem(asset_root: String) -> String:
	if asset_root.is_empty():
		return ""
	if not DirAccess.dir_exists_absolute(asset_root):
		return "The asset folder %s is not there." % asset_root
	if not ResourceLoader.exists(asset_root.path_join(LOGIN_MAP)):
		return "%s holds no converted client (no %s)." % [asset_root, LOGIN_MAP]
	var image: String = asset_root.path_join(LOGIN_IMAGE)
	# An exported build has no .png or .import beside it: the textures are already in the pack.
	if OS.has_feature("template") or not FileAccess.file_exists(image):
		return ""
	if not FileAccess.file_exists(image + ".import"):
		return "%s is converted but not imported yet.\n%s" % [asset_root, IMPORT]
	return ""


## The paths in [constant SERVER_DATA] that are missing, which a server needs before crafting and the
## recurring quests work.
static func missing_server_data() -> PackedStringArray:
	var missing := PackedStringArray()
	for path: String in SERVER_DATA:
		if not FileAccess.file_exists(path):
			missing.append(path)
	return missing


## The whole story for a player or a server operator: the problem, then what to do about it.
static func report(asset_root: String) -> String:
	var lines := PackedStringArray()
	var problem: String = asset_problem(asset_root)
	if not problem.is_empty():
		lines.append(problem)
	var missing: PackedStringArray = missing_server_data()
	if not missing.is_empty():
		lines.append("Missing server data: %s." % ", ".join(missing))
	if lines.is_empty():
		return ""
	lines.append(HOW)
	return "\n".join(lines)
