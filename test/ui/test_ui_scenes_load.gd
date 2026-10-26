## Smoke test for every saved Classic World UI scene (res://ui/cw/*.tscn): it
## loads, enters the tree without errors, lays out and frees cleanly, and its
## empty (no data) look is pinned as a visual summary.
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
const SCENE_DIR: String = "res://ui/cw"
## Scenes that slide or fade in by the clock: seconds to wait until they rest
## (login notices 100-150 ms, the board 120 ms, the fade notices 1000 ms).
const SETTLE_SECONDS: Dictionary[String, float] = {
	"LoginCharSelect": 0.3,
	"LoginNotice": 0.3,
	"LoginStatusDialog": 0.3,
	"QuestCompleteNotice": 1.3,
	"RequestNotice": 1.3,
}
## Items masked out of the snapshots (by their top-left corner): the title's
## saved login ID and its "Save login ID" check, read from user://login.cfg;
## the quest window's animated row icons (x 11), whose frames follow the clock
## (ui/quest_window.gd draws them at Time.get_ticks_msec()).
const MASKS: Dictionary[String, Array] = {
	"LoginTitle": [Rect2i(446, 239, 1, 1), Rect2i(420, 325, 1, 1)],
	"QuestWindow": [Rect2i(11, 60, 1, 400)],
}


static func scene_names() -> Array[String]:
	var names: Array[String] = []
	for file: String in ResourceLoader.list_directory(SCENE_DIR):
		if file.ends_with(".tscn"):
			names.append(file.get_basename())
	names.sort()
	return names


## The scene through its window's own factory when the factory sets what the
## scene's _ready needs (a variant flag, a model); else the bare scene.
static func make_scene(scene_name: String, packed: PackedScene) -> Node:
	match scene_name:
		"BeautyPreviewDialog":
			return BeautyResultDialog.create(0, "Preview", [], [], true)
		"HousePasswordSetDialog":
			return HousePasswordDialog.create(true)
		"LoginNewChar":
			# It rolls the look and the stats with the global generator.
			seed(1)
			return packed.instantiate()
		"LoginNotice":
			return LoginNotice.create("pleaseEnterAccountInformation")
		"LoginStatusDialog":
			return LoginStatusDialog.create("Connecting")
		"QuestWindow":
			return QuestWindow.create(ClientQuests.new())
	return packed.instantiate()


var scene_params: Array[String] = scene_names()


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


func test_every_scene_is_listed() -> void:
	# Pins the scene set: a scene added or removed shows up here.
	assert_snapshot("ui/scene_list", "\n".join(scene_params))


func test_scene_loads_and_frees(scene_name: String = use_parameters(scene_params)) -> void:
	var packed := load("%s/%s.tscn" % [SCENE_DIR, scene_name]) as PackedScene
	assert_not_null(packed, "%s loads" % scene_name)
	if packed == null:
		return
	var screen: Control = add_child_autofree(UiFixtures.make_screen())
	var window: Node = make_scene(scene_name, packed)
	assert_not_null(window, "%s instantiates" % scene_name)
	screen.add_child(window)
	await wait_process_frames(2)
	assert_true(window.is_inside_tree(), "%s is in the tree" % scene_name)
	if SETTLE_SECONDS.has(scene_name):
		await wait_seconds(SETTLE_SECONDS[scene_name])
	var canvas := window as CanvasItem
	if canvas != null:
		var control := window as Control
		var size_line: String = ""
		if control != null:
			size_line = "size %dx%d\n" % [roundi(control.size.x), roundi(control.size.y)]
		var masks: Array[Rect2i] = []
		masks.assign(MASKS.get(scene_name, []))
		assert_snapshot("ui/scenes/" + scene_name, size_line + UiHelpers.summarize(canvas, masks))
	window.queue_free()
	await wait_process_frames(1)
	assert_false(is_instance_valid(window), "%s freed" % scene_name)
