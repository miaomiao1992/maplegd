## Headless check of portals on Classic World's Henesys: a local teleport (h_west → h_east) and a map change
## through west00 to Henesys Hunting Ground I and back, logging positions, the fade and timings.
##
## Run with: godot --headless --path <project> res://debug/portal_test.tscn
extends Node

const HENESYS: int = 10001000
const HUNTING_GROUND: int = 10001010

var _field: Field
var _step: int = 0
var _step_started_ms: float = 0.0
var _elapsed_ms: float = 0.0


func _ready() -> void:
	_field = Field.new()
	_field.asset_root = "res://assets_cw"
	_field.show_debug = false
	_field.map_id = HENESYS
	add_child(_field)


func _process(delta: float) -> void:
	_elapsed_ms += delta * 1000.0
	var since_ms: float = _elapsed_ms - _step_started_ms
	match _step:
		0:
			# Up does nothing for the first 750 ms (game time) in a map.
			if _field.time_ms > Field.ENTER_GRACE_MS + 50:
				_enter("h_west", false)
				_next()
		1:
			if since_ms > 300.0:
				_log("after the local teleport")
				_enter("west00", false)
				_next()
		2:
			var brightness: float = (_field.get(&"_screen_fade") as ScreenFade).get_brightness() / 255.0
			if int(since_ms) % 150 < 20:
				print("  %4d ms: map %d, brightness %.2f" % [since_ms, _field.map_id, brightness])
			if _field.map_id == HUNTING_GROUND and since_ms > 1400.0 \
					and _field.time_ms - _field.get(&"_entered_ms") > Field.ENTER_GRACE_MS + 50:
				_log("after the map change")
				_enter("east00", false)
				_next()
		3:
			if _field.map_id == HENESYS and since_ms > 1400.0:
				_log("back in Henesys")
				get_tree().quit()
	if _elapsed_ms > 15000.0:
		print("timed out at step %d" % _step)
		get_tree().quit()


## Stands the character on portal [param portal_name] and uses it like pressing up (or touching it).
func _enter(portal_name: String, touched: bool) -> void:
	var portal: PortalData = _field.portals.find_named(portal_name)
	var player: Player = _field.player
	var below: Array = _field.space.find_foothold_below(portal.x, portal.y - 5)
	player.controller.place(portal.x, int(below[1]), 0.0, 0.0, 0, below[0])
	player.call(&"_track", player.controller)
	print(
		"enter %s (type %d) at %s -> map %d portal %s"
		% [portal_name, portal.type, Vector2i(portal.x, portal.y), portal.target_map, portal.target_portal_name]
	)
	_field.call(&"_on_portal_entered", portal, touched)


func _log(label: String) -> void:
	var controller: MovementController = _field.player.controller
	print(
		"%s: map %d, character at %s (foothold %s)"
		% [label, _field.map_id, Vector2i(int(controller.x), int(controller.y)), controller.foothold != null]
	)


func _next() -> void:
	_step += 1
	_step_started_ms = _elapsed_ms
