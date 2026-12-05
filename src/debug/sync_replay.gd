## Replays a recording of the v83 client (tools/sync_test) through the Godot movement and camera, tick for
## tick, and reports where they differ, under v83's rules. Recordings made with Kaentake's Classic World rules
## ("client": "gms-v83-cw", tools/sync_test/v83.py CW_RULES) replay under the clone's Classic World rules instead,
## still with the v83 data.
##
## The recording holds the client's state after every update and the screen center of every frame. The replay
## starts from the first recorded state, feeds each tick the directions the client sampled in it (and a jump
## wherever the client left the ground upwards), and compares positions, speeds and the camera.
##
## Run with: godot --headless --path <project> --script res://debug/sync_replay.gd -- <recording.json>
extends SceneTree

## Largest difference treated as equal (the client works in doubles too, so this is only float noise).
const EPSILON: float = 1e-6
const V83_ASSETS: String = "res://assets_v83"
## Recordings of the plain v83 client.
const V83_CLIENT: String = "gms-v83"
## Recordings of the v83 client with Kaentake's Classic World rules (cw_rules=1), replayed under the CW rules.
const V83_CW_RULES_CLIENT: String = "gms-v83-cw"
## Loaded directly so the replay works before the editor has registered the class.
const FieldViewScript: GDScript = preload("res://field/field_view.gd")
## Length of one mob simulation step (tentative: mobs seem to be simulated in 90 ms steps).
const MOB_STEP_MS: int = 90
## Longest stretch of mob ticks searched for the next recorded mob state.
const MAX_MOB_CHUNK_TICKS: int = 60
## The client's update interval.
const TICK_MS: int = 30
## Frames further apart than this are treated as a gap in the recording.
const MAX_FRAME_GAP_MS: int = 200
## The client's attack generator (0xBEDD38) is shared with other code that draws from it 30-60 times a tick
## before mobs update, so attack decisions are tried after up to this many leading draws.
const MAX_LEADING_DRAWS: int = 64
## Mob action of the death animation ("die1"), during which the drawn copy stops.
const DIE_ACTION: int = 9
## Ticks replayed to tell the movement-path phase apart after resyncing to the client.
const PHASE_TRIAL_TICKS: int = 40
## Mob generators, given fixed seeds before the recorded ones are applied so that generators a recording
## leaves out (e.g. the flyer ones in older recordings) draw the same values on every run.
const MOB_GENERATORS: PackedStringArray = [
	"random",
	"wander_random",
	"area_random",
	"chase_x_random",
	"chase_y_random",
	"foothold_random",
	"offset_random",
	"height_random",
]

var _report: PackedStringArray = []
## Ticks before which a down-jump was pressed (two ticks before its take-off; v83).
var _down_jump_presses: Dictionary = { }
## Touches that dealt damage, by tick number: the knockback impulse queued at the end of the tick (Vector2,
## zero for none).
var _knockbacks: Dictionary = { }
## Extra body rects of each template's frames by their bounds, for recordings without them (null when frames
## with the same bounds differ), by template id.
var _frame_parts: Dictionary = { }
## Touches that only the extra body rects made.
var _part_touches: int = 0


func _process(_delta: float) -> bool:
	_run()
	return true


## Runs the whole replay (in the first frame, once the autoloads exist).
func _run() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.is_empty():
		push_error("Pass the recording: -- <recording.json>")
		return
	var recording: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arguments[0]))
	var client: String = recording.get("client", "")
	if client != V83_CLIENT and client != V83_CW_RULES_CLIENT:
		push_error("Only v83 recordings can be replayed.")
		return
	Assets.root = V83_ASSETS
	ClientRules.client = ClientRules.Client.CLASSIC_WORLD if client == V83_CW_RULES_CLIENT else ClientRules.Client.V83
	if ClientRules.classic_world:
		_report.append("rules: Classic World (client rules: %s)" % ", ".join(recording.get("cw_rules", [])))
	ScreenResolution.use(ScreenResolution.V83_RESOLUTION)
	var map: MapData = Assets.map(int(recording.get("map", 104040000)))
	if map == null:
		push_error("Convert the map first (wz_converter --asset-root assets_v83).")
		return
	var space := PhysicalSpace.new(map, Assets.physics_constants())
	var ticks: Array = recording["ticks"]
	_down_jump_presses = _find_down_jump_presses(ticks)
	_knockbacks = _find_mob_touches(ticks, recording)
	var movement: Dictionary = _replay_movement(space, ticks, 0)
	# v83 snaps to its sent movement every MOVE_PATH_INTERVAL_MS; the phase isn't recorded, so try each.
	var best_phase: int = 0
	for phase_ms: int in range(TICK_MS, PlayerMovementController.MOVE_PATH_INTERVAL_MS + TICK_MS, TICK_MS):
		if movement["divergence"] < 0:
			break
		var attempt: Dictionary = _replay_movement(space, ticks, phase_ms)
		if attempt["divergence"] < 0 or attempt["divergence"] > movement["divergence"]:
			movement = attempt
			best_phase = phase_ms
	_report.append("movement-path phase: %d ms" % best_phase)
	_report.append_array(movement["lines"])
	var godot_ticks: Dictionary = movement["states"]
	_replay_camera(space, map, ticks, recording["frames"], godot_ticks)
	_replay_mobs(space, ticks, recording, godot_ticks)
	_replay_mob_playback(space, ticks)
	_replay_mob_chunks(space, ticks, recording)
	_replay_mob_attacks(ticks, recording, space)
	_replay_character_attacks(ticks, recording)
	_replay_hit_flash(ticks)
	var output: String = arguments[0].get_basename() + ".report.txt"
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string("\n".join(_report) + "\n")
	print("\n".join(_report.slice(0, 60)))
	print("full report: ", output)


## Replays the touch tests from the recorded geometry: a tick tests the positions drawn after the tick before.
## Whether a touch hits is decided by the server's stats, so misses are taken from the recording. Returns the
## knockback queued per tick and reports touches that differ from the client's.
func _find_mob_touches(ticks: Array, recording: Dictionary) -> Dictionary:
	var knockbacks: Dictionary = { }
	if not ticks[0].has("hit_timer"):
		return knockbacks
	var templates: Dictionary = recording.get("mob_templates", { })
	var body_attack := BodyAttack.new()
	body_attack.timer_ms = int(ticks[0]["hit_timer"])
	var touches: int = 0
	var mismatches: int = 0
	for index: int in range(1, ticks.size()):
		var before: Dictionary = ticks[index - 1]
		var target: Dictionary = ticks[index]
		var recorded_touch: bool = (
			absi(int(target["hit_timer"])) == BodyAttack.INVULNERABLE_MS \
					- BodyAttack.TIMER_STEP_MS
			and absi(int(before["hit_timer"])) != BodyAttack.INVULNERABLE_MS
		)
		if absi(int(target["hit_timer"])) == BodyAttack.INVULNERABLE_MS:
			# A mob attack landed after this tick's touch test (they are processed after the character); its
			# landing is checked with the attacks, here it only knocks back like the client.
			body_attack.update()
			body_attack.timer_ms = int(target["hit_timer"])
			if int(target["hit_timer"]) > 0:
				knockbacks[int(target["tick"])] = Vector2(target["impact"][1], target["impact"][2]) \
						if target["impact"][0] != 0 else Vector2.ZERO
			continue
		if int(target["tick"]) != int(before["tick"]) + 1 or before.get("mobs", { }).is_empty():
			# The geometry the client tested is missing: follow the client.
			body_attack.timer_ms = int(target["hit_timer"])
			if recorded_touch:
				knockbacks[int(target["tick"])] = Vector2(target["impact"][1], target["impact"][2]) \
						if target["impact"][0] != 0 else Vector2.ZERO
			continue
		var touched: Dictionary = { }
		if body_attack.is_vulnerable() and MoveAction.get_action(int(before["move_action"])) != MoveAction.DEAD:
			touched = _touched_mob(before, templates)
		if not touched.is_empty():
			touches += 1
			var hit: bool = int(target["hit_timer"]) > 0
			body_attack.start_invulnerability(hit)
			var shown := Vector2i(before["shown_position"][0], before["shown_position"][1])
			var shown_previous := Vector2i(before["shown_previous"][0], before["shown_previous"][1])
			var knockback: Vector2 = BodyAttack.get_knockback(
				shown,
				shown_previous,
				Vector2i(touched["shown"][0], touched["shown"][1]),
				Vector2i(touched["shown_previous"][0], touched["shown_previous"][1]),
			)
			if hit:
				knockbacks[int(target["tick"])] = knockback
		if touched.is_empty() == recorded_touch:
			mismatches += 1
			if mismatches <= 10:
				_report.append(
					"mob touch differs at tick %d: client %s, godot %s"
					% [target["tick"], recorded_touch, not touched.is_empty()]
				)
			# Follow the client from here, so one difference doesn't derail the movement replay.
			knockbacks.erase(int(target["tick"]))
			body_attack.timer_ms = 0
			if recorded_touch:
				body_attack.timer_ms = int(target["hit_timer"]) + BodyAttack.TIMER_STEP_MS * signi(
					int(target["hit_timer"])
				)
				if int(target["hit_timer"]) > 0:
					knockbacks[int(target["tick"])] = Vector2(target["impact"][1], target["impact"][2]) \
							if target["impact"][0] != 0 else Vector2.ZERO
		body_attack.update()
	_report.append(
		"mob touches: %d (%d differ from the client, %d by extra body rects)" % [touches, mismatches, _part_touches]
	)
	return knockbacks


## Whether a recorded mob faced left (CMob +0x3B4): recorded directly, or during an attack the facing of its
## latest attack, otherwise the facing of its drawn movement.
static func _mob_facing_left(mob: Dictionary) -> bool:
	var body: Dictionary = mob.get("body", { })
	if body.has("facing_left"):
		return int(body["facing_left"]) != 0
	if int(body.get("action", -1)) >= MobAttacks.ATTACK_ACTION:
		var entries: Array = body.get("delayed_attacks", []) + body.get("bullets", [])
		if not entries.is_empty():
			var latest: Array = entries.back()
			return int(latest[6]) != 0
	return MoveAction.is_facing_left(int(mob["move_action"]))


## Returns the recorded body of the first mob the character in [param state] touches, or an empty dictionary.
func _touched_mob(state: Dictionary, templates: Dictionary) -> Dictionary:
	var area: Rect2i = BodyAttack.get_character_area(
		int(state["move_action"]),
		Vector2i(state["shown_position"][0], state["shown_position"][1]),
		Vector2i(state["shown_previous"][0], state["shown_previous"][1]),
	)
	var mobs: Dictionary = state.get("mobs", { })
	for key: String in mobs:
		var mob: Variant = mobs[key]
		if mob == null or not mob.has("body"):
			continue
		var data: MobData = Assets.mob(int(templates.get(key, 0)))
		if data == null or int(data.get_info("bodyAttack", 0)) == 0:
			continue
		var body: Dictionary = mob["body"]
		var bounds: Array = body["rect"]
		var shown := Vector2i(body["shown"][0], body["shown"][1])
		var shown_previous := Vector2i(body["shown_previous"][0], body["shown_previous"][1])
		var body_rect := Rect2i(bounds[0], bounds[1], bounds[2] - bounds[0], bounds[3] - bounds[1])
		for part: Rect2i in _recorded_parts(body, data, body_rect):
			if (
				part.has_area()
				and BodyAttack.touches(
					area,
					BodyAttack.get_mob_part_area(part, _mob_facing_left(mob), shown, shown_previous),
				)
			):
				_part_touches += 1
				return body
		if (
			body_rect.has_area()
			and BodyAttack.touches(
				area,
				BodyAttack.get_mob_area(body_rect, _mob_facing_left(mob), shown, shown_previous),
			)
		):
			return body
	return { }


## Returns a recorded mob's extra body rects (facing left): recorded ones (CMob +0x42C), or else those of the
## template frames with the recorded bounds.
func _recorded_parts(body: Dictionary, data: MobData, body_rect: Rect2i) -> Array[Rect2i]:
	var parts: Array[Rect2i] = []
	if body.has("multi_rects"):
		for rect: Array in body["multi_rects"]:
			parts.append(Rect2i(rect[0], rect[1], rect[2] - rect[0], rect[3] - rect[1]))
		return parts
	if not _frame_parts.has(data.id):
		var by_bounds: Dictionary = { }
		for action: StringName in data.animations:
			for frame: SpriteData in (data.animations[action] as SpriteAnimationData).frames:
				if not frame.properties.has("lt") or not frame.properties.has("rb"):
					continue
				var top_left: Vector2i = frame.get_property("lt")
				var key := Rect2i(top_left, (frame.get_property("rb") as Vector2i) - top_left)
				var frame_parts: Array[Rect2i] = BodyAttack.get_frame_parts(frame)
				if by_bounds.has(key) and by_bounds[key] != frame_parts:
					by_bounds[key] = null
				elif not by_bounds.has(key):
					by_bounds[key] = frame_parts
		_frame_parts[data.id] = by_bounds
	var found: Variant = (_frame_parts[data.id] as Dictionary).get(body_rect, parts)
	return found if found != null else parts


## Runs the movement from the recording's first state; returns the Godot state per client tick number
## ("states"), the first diverging tick ("divergence", -1 if none) and the report lines.
func _replay_movement(space: PhysicalSpace, ticks: Array, move_path_phase_ms: int) -> Dictionary:
	var lines: PackedStringArray = []
	var first: Dictionary = ticks[0]
	var controller := PlayerMovementController.new(space)
	controller.attributes = _shoe_of(first)
	var below: Array = space.find_foothold_below(roundi(first["x"]), roundi(first["y"]) - 1)
	var on_foothold: Foothold = below[0] if first["foothold"] != 0 else null
	controller.place(
		roundi(first["x"]),
		roundi(first["y"]),
		first["vx"],
		first["vy"],
		first["move_action"],
		on_foothold,
	)
	controller.x = first["x"]
	controller.y = first["y"]
	if on_foothold != null:
		controller.foothold_distance = on_foothold.distance_of(controller.x, controller.y)
	controller.previous_x = first["previous_x"]
	controller.previous_y = first["previous_y"]
	controller.move_action = first["move_action"]
	controller.move_path_elapsed_ms = move_path_phase_ms

	var states: Dictionary = { int(first["tick"]): _state_of(controller) }
	var compared: int = 0
	var first_divergence: int = -1
	var worst := Vector4.ZERO
	var action_mismatches: int = 0
	var previous: Dictionary = first
	lines.append("== movement: %d recorded ticks from tick %d ==" % [ticks.size(), first["tick"]])
	var ambiguous_gaps: int = 0
	var resyncs: int = 0
	for index: int in range(1, ticks.size()):
		var target: Dictionary = ticks[index]
		controller.attributes = _shoe_of(previous)
		# Leaving the ground upwards is a jump, unless it was a down-jump or a knockback queued the tick before.
		var jumped: bool = (
			_left_ground_upwards(previous, target) and not _down_jump_presses.has(int(target["tick"]) - 1)
		) \
				and not _knockbacks.has(int(target["tick"]) - 1)
		var tick: int = int(target["tick"])
		# Ticks the recorder missed hide when an input changed or the jump happened: try every timing and keep
		# the one that reproduces the client's state.
		var best: PlayerMovementController = null
		var best_states: Dictionary = { }
		var plans: Array = _plans(previous, target, tick - int(previous["tick"]), jumped)
		for plan: Array in plans:
			var trial: PlayerMovementController = _clone(space, controller)
			var trial_states: Dictionary = _run_plan(trial, plan, int(previous["tick"]))
			if best == null or _matches(trial_states[tick], target):
				best = trial
				best_states = trial_states
				if _matches(trial_states[tick], target):
					break
		if plans.size() > 1:
			ambiguous_gaps += 1
		controller = best
		states.merge(best_states, true)
		if not _matches(best_states[tick], target) and tick - int(previous["tick"]) > 1:
			# Something the recording can't show happened while ticks were missed (e.g. a hit while the recorder
			# was scanning memory): carry on from the client's state.
			controller = _restore_player(space, target, _move_path_phase_by_trial(space, ticks, index))
			states[tick] = _state_of(controller)
			resyncs += 1
		var ours: Dictionary = states[tick]
		var delta: Vector4 = _difference(ours, target)
		worst = worst.max(delta)
		if ours["move_action"] != int(target["move_action"]):
			action_mismatches += 1
			if action_mismatches <= 10:
				lines.append(
					"move action differs at tick %d: client %d, godot %d (input %d/%d, foothold %s)"
					% [
						tick,
						target["move_action"],
						ours["move_action"],
						target["input_x"],
						target["input_y"],
						target["foothold"] != 0,
					]
				)
		compared += 1
		if first_divergence < 0 and not _matches(ours, target):
			first_divergence = tick
			lines.append(
				"first divergence at tick %d (%d ticks in), input %d/%d%s"
				% [tick, tick - int(first["tick"]), target["input_x"], target["input_y"], " + jump" if jumped else ""]
			)
			lines.append(
				"  client: pos (%.6f, %.6f) v (%.6f, %.6f) foothold %s ladder %s"
				% [target["x"], target["y"], target["vx"], target["vy"], target["foothold"] != 0, target["ladder"] != 0]
			)
			lines.append(
				"  godot:  pos (%.6f, %.6f) v (%.6f, %.6f) foothold %s ladder %s"
				% [ours["x"], ours["y"], ours["vx"], ours["vy"], ours["on_foothold"], ours["on_ladder"]]
			)
		previous = target
	lines.append(
		"compared %d ticks (%d with an ambiguous input or jump timing, resolved by search)" % [compared, ambiguous_gaps]
	)
	if resyncs > 0:
		lines.append("resynced to the client after %d gaps hiding events" % resyncs)
	lines.append(
		"max |dx| %.9f |dy| %.9f |dvx| %.9f |dvy| %.9f; move-action mismatches %d"
		% [worst.x, worst.y, worst.z, worst.w, action_mismatches]
	)
	lines.append("movement: %s" % ("IDENTICAL" if first_divergence < 0 else "DIVERGED"))
	return { "states": states, "divergence": first_divergence, "lines": lines }


## Replays the camera over the recorded frames. Each frame is computed from the client's easing state of the
## previous recorded frame, so frames the recorder missed (the client draws a few hundred per second) don't
## matter; a free-running replay from the first frame is reported alongside for information.
func _replay_camera(space: PhysicalSpace, map: MapData, ticks: Array, frames: Array, states: Dictionary) -> void:
	_report.append("== camera: %d recorded frames ==" % frames.size())
	var first_tick: Dictionary = ticks[0]
	var synced: RefCounted = FieldViewScript.new(map.info, space)
	var free_running: RefCounted = FieldViewScript.new(map.info, space)
	var free_started: bool = false
	var compared: int = 0
	var mismatches: int = 0
	var free_mismatches: int = 0
	var worst_state_error: float = 0.0
	var first_mismatch: String = ""
	var previous_loose: Variant = null
	var previous_time: int = 0
	# Some modified clients (e.g. HeavenMS localhost builds) don't clip the view to the map: compare unclipped
	# when the client's center ever leaves the view rect.
	var view_rect: Rect2i = synced.get(&"view_rect")
	var unclipped: bool = false
	for frame: Dictionary in frames:
		var center := Vector2i(frame["center"][0], frame["center"][1])
		if center.x < view_rect.position.x or center.x > view_rect.end.x or center.y < view_rect.position.y \
				or center.y > view_rect.end.y:
			unclipped = true
			break
	if unclipped:
		var open := Rect2i(-0x3FFFFFFF, -0x3FFFFFFF, 0x7FFFFFFE, 0x7FFFFFFE)
		synced.set(&"view_rect", open)
		free_running.set(&"view_rect", open)
		_report.append("the client does not clip its view to the map; compared unclipped")
	for frame: Dictionary in frames:
		var loose: Variant = frame["loose"]
		@warning_ignore("integer_division")
		var tick: int = int(first_tick["tick"]) + (int(frame["update_time"]) - int(first_tick["update_time"])) / TICK_MS
		# After frames the recorder missed (e.g. while it scanned memory) the easing state before is unknown.
		var after_gap: bool = int(frame["time"]) - previous_time > MAX_FRAME_GAP_MS
		previous_time = int(frame["time"])
		if previous_loose == null or loose == null or not states.has(tick) or after_gap:
			previous_loose = loose
			continue
		if not free_started:
			free_started = true
			(
				free_running.get(&"easing") as LooseEasing
			).set_state(previous_loose[0], previous_loose[1], int(previous_loose[2]))
		var state: Dictionary = states[tick]
		var blend: float = (int(frame["update_time"]) - int(frame["time"])) / float(TICK_MS)
		var drawn := Vector2i(
			MovementController.round_half_up((state["previous_x"] - state["x"]) * blend + state["x"]),
			MovementController.round_half_up((state["previous_y"] - state["y"]) * blend + state["y"]),
		)
		var easing: LooseEasing = synced.get(&"easing")
		easing.set_state(previous_loose[0], previous_loose[1], int(previous_loose[2]))
		var center: Vector2i = synced.call(&"update", drawn, int(frame["time"]))
		var origin: Vector2i = synced.get(&"eased_origin")
		worst_state_error = maxf(
			worst_state_error,
			maxf(absf(easing.get(&"_x") - loose[0]), absf(easing.get(&"_y") - loose[1])),
		)
		var client_origin := Vector2i(frame["origin"][0], frame["origin"][1])
		var client_center := Vector2i(frame["center"][0], frame["center"][1])
		compared += 1
		if origin != client_origin or center != client_center:
			mismatches += 1
			if first_mismatch.is_empty():
				first_mismatch = "first mismatch at frame time %d (tick %d): client origin %s center %s, godot origin %s center %s (drawn %s)" \
						% [frame["time"], tick, client_origin, client_center, origin, center, drawn]
		free_running.call(&"update", drawn, int(frame["time"]))
		if free_running.get(&"eased_origin") != client_origin:
			free_mismatches += 1
		previous_loose = loose
	_report.append("view rect (godot) %s" % synced.get(&"view_rect"))
	if not first_mismatch.is_empty():
		_report.append(first_mismatch)
	_report.append(
		"compared %d frames; mismatches %d; largest easing-state difference %.9f"
		% [compared, mismatches, worst_state_error]
	)
	_report.append(
		"free-running from the first frame (sensitive to frames the recorder missed): %d mismatches" % free_mismatches
	)
	_report.append("camera: %s" % ("IDENTICAL" if mismatches == 0 else "DIVERGED"))


## Finds down-jumps (a take-off at the down-jump hop speed) and returns the ticks their key presses came
## before: a down-jump leaves the ground on the second tick after the press. A take-off on a movement-path
## snap tick has the hop speed rounded to whole px/s.
func _find_down_jump_presses(ticks: Array) -> Dictionary:
	var presses: Dictionary = { }
	var constants: PhysicsConstants = Assets.physics_constants()
	var hop: float = -constants.jump_speed * MovementController.DOWN_JUMP_FACTOR + constants.gravity_acc * TICK_MS / 1000.0
	var snapped_hop: int = MovementController.round_half_up(hop)
	for index: int in range(1, ticks.size()):
		var before: Dictionary = ticks[index - 1]
		var after: Dictionary = ticks[index]
		var hop_speed: bool = absf(after["vy"] - hop) < 1e-6 or after["vy"] == snapped_hop
		if before["foothold"] != 0 and after["foothold"] == 0 and after["ladder"] == 0 and hop_speed:
			presses[int(after["tick"]) - 1] = true
	return presses


## Replays every recorded mob from its first recorded state (position, decision state and v83 generator
## states) and compares positions, speeds, directions, decision timers and generator states every tick.
func _replay_mobs(space: PhysicalSpace, ticks: Array, recording: Dictionary, player_states: Dictionary) -> void:
	var templates: Dictionary = recording.get("mob_templates", { })
	if templates.is_empty() and ticks[0].has("mobs"):
		for key: String in ticks[0]["mobs"]:
			templates[key] = int(recording.get("mob_template", 0))
	if templates.is_empty():
		return
	_report.append("== mobs: %d recorded ==" % templates.size())
	var all_identical: bool = true
	for key: String in templates:
		var mob_data: MobData = Assets.mob(int(templates[key])) if int(templates[key]) != 0 else null
		if mob_data == null:
			if int(templates[key]) != 0:
				_report.append("mob %s: template %d not converted/imported; not compared" % [key, templates[key]])
				all_identical = false
			continue
		var start: int = -1
		for index: int in ticks.size():
			if ticks[index].get("mobs", { }).get(key) != null:
				start = index
				break
		if start < 0:
			continue
		if not _runs_ai_here(ticks, key, start):
			_report.append(
				"mob %s (%d): never ran its AI in this client (controlled elsewhere); skipped" % [key, templates[key]]
			)
			continue
		var first: Dictionary = ticks[start]["mobs"][key]
		var controller := _new_mob_controller(space)
		controller.setup(int(first["ability"]), int(first["home_group"]), mob_data.create_movement_attributes())
		controller.ai_elapsed_ms = 0
		var below: Array = space.find_foothold_below(roundi(first["x"]), roundi(first["y"]) - 1)
		controller.place(
			roundi(first["x"]),
			roundi(first["y"]),
			first["vx"],
			first["vy"],
			first["move_action"],
			below[0] if first["foothold"] != 0 else null,
		)
		controller.x = first["x"]
		controller.y = first["y"]
		if controller.foothold != null:
			controller.foothold_distance = controller.foothold.distance_of(controller.x, controller.y)
		controller.previous_x = first["previous_x"]
		controller.previous_y = first["previous_y"]
		controller.move_action = first["move_action"]
		controller.input_x = first["input_x"]
		controller.direction = first["direction"]
		controller.decision_ticks = first["decision_ticks"]
		controller.chase_ms = first["chase_ms"]
		var generators: Dictionary = first.get(
			"randoms",
			{ "random": first["random"], "wander_random": first["wander_random"] },
		)
		for generator: String in generators:
			var seeds: Array = generators[generator]
			controller.set(generator, CRand32.new(seeds[0], seeds[1], seeds[2]))
		if int(first["ability"]) == MobMovementController.MoveAbility.FLY:
			controller.fly_destination = Vector2i(first["direction"], first["decision_ticks"])
			controller.fly_heading = first.get("flying", 0) != 0
			controller.fly_group = first.get("fly_group", -1)
			controller.fly_counter = first.get("fly_counter", 0)
		# The controlling client simulates mobs ahead in chunks (sending each chunk as a movement path), so the
		# recorded state jumps several ticks at a time: advance Godot until it reaches each new state.
		# Stands in for the chased player: placed where the replayed player was when each chunk was computed.
		var chased := MovementController.new(space)
		var first_player: Variant = player_states.get(int(ticks[start]["tick"]))
		if first_player != null:
			chased.x = first_player["x"]
			chased.y = first_player["y"]
			chased.group = first_player["group"]
		if int(first["target"]) != 0:
			# Already chasing when the recording starts: keep its chase state instead of provoking it again.
			controller.target = chased
			controller.chase_ms = first["chase_ms"]
		var compared: int = 0
		var chunk_sizes: Dictionary = { }
		var divergence: String = ""
		var last: Dictionary = first
		var stopped_at: int = -1
		for index: int in range(start + 1, ticks.size()):
			if _acts_here(ticks[index], key):
				# An action restarts the AI copy from the drawn one; the chunk replay covers it from here.
				stopped_at = int(ticks[index]["tick"])
				break
			var recorded: Variant = ticks[index].get("mobs", { }).get(key)
			if recorded == null or _same_mob_state(recorded, last):
				continue
			last = recorded
			var player: Variant = player_states.get(int(ticks[index]["tick"]))
			if player != null:
				chased.group = ticks[index].get("group", player["group"])
				# Mobs chase the position the client shows for the character (CUserLocal +0x116C, rounded).
				var shown: Variant = ticks[index].get("shown_position")
				chased.x = shown[0] if shown != null else MovementController.round_half_up(player["x"])
				chased.y = shown[1] if shown != null else MovementController.round_half_up(player["y"])
			if int(recorded["target"]) != 0 and controller.target == null:
				controller.set_target(chased)
			elif int(recorded["target"]) == 0 and controller.target != null:
				controller.set_target(null)
			var steps: int = 0
			# Provoking alone (set_target) can be the whole change, with no AI step.
			var matched: bool = _mob_matches(controller, recorded)
			while not matched and steps < MAX_MOB_CHUNK_TICKS:
				controller.work(MOB_STEP_MS)
				steps += 1
				if _mob_matches(controller, recorded):
					matched = true
					break
			if not matched:
				divergence = "change at tick %d not reached within %d ticks: client pos (%.4f, %.4f) dir %d timer %d, godot pos (%.4f, %.4f) dir %d timer %d" \
						% [
					ticks[index]["tick"],
					MAX_MOB_CHUNK_TICKS,
					recorded["x"],
					recorded["y"],
					recorded["direction"],
					recorded["decision_ticks"],
					controller.x,
					controller.y,
					controller.direction,
					controller.decision_ticks,
				]
				break
			compared += 1
			chunk_sizes[steps] = chunk_sizes.get(steps, 0) + 1
		_report.append(
			"mob %s (%d): matched %d state changes (ticks per change: %s)%s%s"
			% [
				key,
				templates[key],
				compared,
				chunk_sizes,
				"" if stopped_at < 0 else " until its first action at tick %d" % stopped_at,
				"" if divergence.is_empty() else "; diverged: " + divergence,
			]
		)
		all_identical = all_identical and divergence.is_empty()
	_report.append("mobs: %s" % ("IDENTICAL" if all_identical else "DIVERGED"))


## A mob controller whose generators start from fixed seeds (see [constant MOB_GENERATORS]).
func _new_mob_controller(space: PhysicalSpace) -> MobMovementController:
	var controller := MobMovementController.new(space)
	for index: int in MOB_GENERATORS.size():
		controller.set(MOB_GENERATORS[index], CRand32.new(0x1000 + index, 0x2000 + index, 0x3000 + index))
	return controller


## True when the drawn copy belonging to the AI copy [param key] starts an action at [param tick].
func _acts_here(tick: Dictionary, key: String) -> bool:
	for mob: Variant in tick.get("mobs", { }).values():
		if mob != null and mob.has("body") and mob["body"].get("simulated") == key \
				and int(mob["body"].get("action", -1)) >= 0:
			return true
	return false


## True when the mob's generators or decision timer ever change, i.e. this client ran its AI.
## Replays the drawn copies of the mobs: each chunk the client sent is played back from the elements and start
## state it recorded, and the drawn position is compared tick by tick.
func _replay_mob_playback(space: PhysicalSpace, ticks: Array) -> void:
	var keys: Array = []
	for tick: Dictionary in ticks:
		for key: String in tick.get("mobs", { }):
			var mob: Variant = tick["mobs"][key]
			if mob != null and mob.get("path") != null and not keys.has(key):
				keys.append(key)
	if keys.is_empty():
		return
	_report.append("== mob playback: %d drawn copies ==" % keys.size())
	var all_identical: bool = true
	for key: String in keys:
		var controller: MovementController = null
		var chunks: int = 0
		var compared: int = 0
		var mismatches: int = 0
		var worst: float = 0.0
		var previous: Dictionary = { }
		var last_tick: int = -1
		for tick: Dictionary in ticks:
			var mob: Variant = tick.get("mobs", { }).get(key)
			if mob == null or mob.get("path") == null:
				previous = { }
				continue
			# Ticks the recorder missed still played the path.
			var elapsed_ticks: int = int(tick["tick"]) - last_tick if last_tick >= 0 else 1
			last_tick = int(tick["tick"])
			var recorded_path: Dictionary = mob["path"]
			if int(mob.get("body", { }).get("action", -1)) == DIE_ACTION:
				# A dying mob stops where it is.
				controller = null
				previous = { }
				continue
			var contiguous: bool = not previous.is_empty() and int(previous["tick"]) == int(tick["tick"]) - 1
			var started: bool = contiguous and previous["path"]["elements"].is_empty() \
					and not recorded_path["elements"].is_empty()
			# An action sends a chunk while the old one plays and steps it in the same tick: the time left grows.
			var acted: bool = contiguous and int(previous.get("body", { }).get("action", -1)) < 0 \
					and int(mob.get("body", { }).get("action", -1)) >= 0
			if acted and int(mob["body"].get("action", -1)) < MobData.HIT_ACTION:
				controller = null
			elif acted:
				chunks += 1
				controller = MovementController.new(space)
				controller.x = mob["x"]
				controller.y = mob["y"]
				controller.vx = mob["vx"]
				controller.vy = mob["vy"]
				controller.move_action = int(mob["move_action"])
				controller.path = _recorded_path(recorded_path)
				if controller.path.elements.is_empty():
					controller = null
					previous = mob.duplicate()
					previous["tick"] = tick["tick"]
					continue
				var head: MovePath.Element = controller.path.elements[0]
				controller.path.start_x = head.x
				controller.path.start_y = head.y
				controller.path.start_vx = head.vx
				controller.path.start_vy = head.vy
				var playing: Array = previous["path"]["elements"]
				if int(previous["foothold"]) == 0 and not playing.is_empty():
					# In the air the fall goes on: the playback continues from the element that just finished.
					controller.path.start_x = int(playing[0][1])
					controller.path.start_y = int(playing[0][2])
					controller.path.start_vx = int(playing[0][3])
					controller.path.start_vy = int(playing[0][4])
				elif MobData.is_hit_action(int(mob["body"]["action"])) and int(previous["foothold"]) != 0:
					# A knockback starts with its impact (the truncated drawn position and the push speed), which the
					# first step already played.
					var push: float = (
						(-1.0 if MoveAction.is_facing_left(int(tick["move_action"])) else 1.0)
						* float(MobMovementController.HIT_KNOCKBACKS[1][0])
					)
					var on: Foothold = space.get_foothold(
						int((playing
								if not playing.is_empty()
								else recorded_path["elements"])[0][6])
					)
					# The AI copy restarts from the truncated drawn position snapped onto its foothold.
					var start := Vector2(int(float(previous["x"])), int(float(previous["y"])))
					if on != null:
						var along: float = clampf(on.distance_of(start.x, start.y), 0.0, on.length)
						start = Vector2(on.x1 + on.direction_x * along, on.y1 + on.direction_y * along)
					controller.path.start_x = int(start.x)
					controller.path.start_y = int(start.y)
					controller.path.start_vx = int(on.direction_x * push) if on != null else int(push)
					controller.path.start_vy = int(on.direction_y * push) if on != null else 0
			elif controller != null and not started:
				for _step: int in elapsed_ticks:
					controller.play_path()
				var delta: float = maxf(absf(controller.x - float(mob["x"])), absf(controller.y - float(mob["y"])))
				compared += 1
				worst = maxf(worst, delta)
				if delta > EPSILON:
					mismatches += 1
					if mismatches <= 5:
						_report.append(
							"  %s tick %d: client (%.6f, %.6f), godot (%.6f, %.6f)"
							% [key, tick["tick"], mob["x"], mob["y"], controller.x, controller.y]
						)
			if started:
				chunks += 1
				controller = MovementController.new(space)
				controller.x = mob["x"]
				controller.y = mob["y"]
				controller.vx = mob["vx"]
				controller.vy = mob["vy"]
				controller.move_action = int(mob["move_action"])
				controller.path = _recorded_path(recorded_path)
				# The chunk starts from the drawn copy's state before it was handed over, truncated (0x68B16F); this
				# tick's recorded state already includes the first step.
				var handed: Dictionary = previous if contiguous else mob
				controller.path.start_x = int(float(handed["x"]))
				controller.path.start_y = int(float(handed["y"]))
				controller.path.start_vx = int(float(handed["vx"]))
				controller.path.start_vy = int(float(handed["vy"]))
			previous = mob.duplicate()
			previous["tick"] = tick["tick"]
		_report.append(
			"mob %s: %d chunks, %d ticks compared, %d differ, largest difference %.9f"
			% [key, chunks, compared, mismatches, worst]
		)
		all_identical = all_identical and mismatches == 0 and compared > 0
	_report.append("mob playback: %s" % ("IDENTICAL" if all_identical else "DIVERGED"))


## Returns a recorded playback path (elements and timers).
static func _recorded_path(recorded: Dictionary) -> MovePath:
	var path := MovePath.new()
	for values: Array in recorded["elements"]:
		var element := MovePath.Element.new()
		element.kind = values[0]
		element.x = values[1]
		element.y = values[2]
		element.vx = values[3]
		element.vy = values[4]
		element.action = values[5]
		element.foothold = values[6]
		element.fall_start = values[7]
		element.duration = values[8]
		path.elements.append(element)
	path.left_ms = int(recorded["left"])
	path.elapsed_ms = int(recorded["elapsed"])
	return path


## Re-simulates every chunk the client sent and compares the path elements the drawn copy got. A regular move
## continues the AI copy from its recorded state (with what it held back from the last send); an action
## restarts it from the drawn copy, holds it for the action and steps the new path once in the same tick.
## The chased character is stood in for at the position the client showed for it.
func _replay_mob_chunks(space: PhysicalSpace, ticks: Array, recording: Dictionary) -> void:
	var templates: Dictionary = recording.get("mob_templates", { })
	var all_identical: bool = true
	var reported: bool = false
	for key: String in templates:
		var mob_data: MobData = Assets.mob(int(templates[key])) if int(templates[key]) != 0 else null
		if mob_data == null:
			continue
		var chunks: int = 0
		var mismatches: int = 0
		var last_foothold: int = -1
		var carried: MobMovementController = null
		for index: int in range(1, ticks.size()):
			var tick: Dictionary = ticks[index]
			var before: Dictionary = ticks[index - 1]
			var mob: Variant = tick.get("mobs", { }).get(key)
			var previous: Variant = before.get("mobs", { }).get(key)
			if mob == null or mob.get("path") == null:
				continue
			var elements: Array = mob["path"]["elements"]
			if previous == null or previous.get("path") == null or int(before["tick"]) != int(tick["tick"]) - 1:
				carried = null
				if not elements.is_empty():
					last_foothold = maxi(int(elements.back()[6]), 0)
				continue
			var body: Dictionary = mob["body"]
			var acted: bool = int(previous["body"].get("action", -1)) < 0 and int(body.get("action", -1)) >= 0
			var hit: bool = acted and MobData.is_hit_action(int(body["action"]))
			var started: bool = previous["path"]["elements"].is_empty() and not elements.is_empty()
			var simulated_before: Variant = before.get("mobs", { }).get(body["simulated"])
			if (acted or started) and last_foothold >= 0 and simulated_before != null:
				chunks += 1
				if not reported:
					_report.append("== mob chunks ==")
					reported = true
				var controller := _new_mob_controller(space)
				if carried != null and not acted:
					# The AI copy as the last (matching) chunk left it.
					controller = carried
				else:
					controller.setup(
						int(simulated_before["ability"]),
						int(simulated_before["home_group"]),
						mob_data.create_movement_attributes(),
					)
					for generator: String in simulated_before["randoms"]:
						var seeds: Array = simulated_before["randoms"][generator]
						controller.set(generator, CRand32.new(seeds[0], seeds[1], seeds[2]))
				# Mobs update after the character, which has already refreshed where it is shown this tick.
				var chased := MovementController.new(space)
				chased.x = tick["shown_position"][0]
				chased.y = tick["shown_position"][1]
				chased.group = int(tick.get("group", 0))
				var copy := MovePath.new()
				if acted:
					var duration: int = mob_data.get_action_duration(MobData.get_action_name(int(body["action"])))
					# The drawn copy stands on the foothold of the element it plays (or the last one it played).
					var playing: Array = previous["path"]["elements"]
					var standing_on: int = maxi(int(playing[0][6]), 0) if not playing.is_empty() else last_foothold
					var drawn_path: MovePath = _recorded_path(previous["path"])
					var ability: int = int(simulated_before["ability"])
					var start: MovePath.Element = drawn_path.rebase(
						float(previous["x"]),
						float(previous["y"]),
						float(previous["vx"]),
						float(previous["vy"]),
						int(previous["move_action"]),
						standing_on,
						ability == MobMovementController.MoveAbility.WALK
						or ability == MobMovementController.MoveAbility.JUMP,
					)
					var hold_ms: int = duration - drawn_path.get_time_left()
					controller.chase_ms = int(simulated_before["chase_ms"])
					controller.begin_chunk(
						start.x,
						start.y,
						start.vx,
						start.vy,
						start.action,
						space.get_foothold(start.foothold) if start.foothold > 0 else null,
					)
					controller.set_target(chased)
					if hold_ms >= MobMovementController.MIN_HOLD_MS:
						if hit:
							# Pushed the way the character faces (0x668B83 passes its facing to 0x66B6FC).
							var away: float = -1.0 if MoveAction.is_facing_left(int(tick["move_action"])) else 1.0
							controller.knock_back(
								hold_ms,
								away * float(MobMovementController.HIT_KNOCKBACKS[1][0]),
								float(MobMovementController.HIT_KNOCKBACKS[1][1]),
							)
						else:
							controller.hold_still(hold_ms)
					controller.simulate_chunk()
					# A drawn copy in the air keeps playing up to its landing, so the chunk follows those elements.
					copy = drawn_path
					controller.path.send_to(copy, controller.move_ability == MobMovementController.MoveAbility.FLY)
					if hit:
						# The hit then provokes the mob, which draws a new chase time (0x668B83 → 0x66B562).
						controller.set_target(chased)
					copy.advance({ "x": 0.0, "y": 0.0, "vx": 0.0, "vy": 0.0, "foothold": 0, "action": 0 })
				else:
					if controller != carried:
						_restore_mob(space, controller, simulated_before)
						controller.path = MovePath.new()
					if int(simulated_before["target"]) != 0 and controller == carried and carried.target == null:
						# Provoked since the last chunk (also by a miss): the chase starts over at once.
						controller.set_target(chased)
					controller.target = chased if int(simulated_before["target"]) != 0 else null
					controller.simulate_chunk()
					controller.path.send_to(copy, controller.move_ability == MobMovementController.MoveAbility.FLY)
				carried = controller
				var ours: Array = []
				for element: MovePath.Element in copy.elements:
					ours.append(
						[
							element.kind,
							element.x,
							element.y,
							element.vx,
							element.vy,
							element.action,
							element.foothold,
							element.fall_start,
							element.duration,
						]
					)
				var theirs: Array = []
				for values: Array in elements:
					theirs.append(
						values.map(
							func(value: Variant) -> int:
								return int(value),
						)
					)
				if JSON.stringify(ours) != JSON.stringify(theirs):
					carried = null
					mismatches += 1
					if mismatches <= 3:
						_report.append("  %s tick %d%s:" % [key, tick["tick"], " (action)" if acted else ""])
						_report.append("    client %s" % JSON.stringify(theirs))
						_report.append("    godot  %s" % JSON.stringify(ours))
			if not elements.is_empty():
				last_foothold = maxi(int(elements.back()[6]), 0)
		if chunks > 0:
			_report.append("mob %s (%d): %d chunks re-simulated, %d differ" % [key, templates[key], chunks, mismatches])
			all_identical = all_identical and mismatches == 0
	if reported:
		_report.append("mob chunks: %s" % ("IDENTICAL" if all_identical else "DIVERGED"))


## Replays the drawn mobs' attacks from the recorded geometry: each tick the client could attack (it moved, the
## server allowed attacks and it was chasing) the decision is made from the positions drawn after the tick
## before, and compared with whether and which way the client attacked; started attacks must queue the same
## landing time and area, land on the same tick with the same outcome, and end on the same tick.
func _replay_mob_attacks(ticks: Array, recording: Dictionary, space: PhysicalSpace) -> void:
	var templates: Dictionary = recording.get("mob_templates", { })
	var frames: Array = recording.get("frames", [])
	var frame_times: Array = frames.map(
		func(frame: Dictionary) -> int:
			return int(frame["time"]),
	)
	var reported: bool = false
	var all_identical: bool = true
	for key: String in templates:
		var data: MobData = Assets.mob(int(templates[key]))
		if data == null or (data.attacks.is_empty() and data.skills.is_empty()):
			continue
		var skills_used: int = 0
		var decisions: int = 0
		var started: int = 0
		var landed: int = 0
		var mismatches: Array[String] = []
		var queued: Array = []
		var flying: Array[MobAttacks.Bullet] = []
		var projectile_hits: int = 0
		var action_end_tick: int = -1
		# Area attack cooldown and column draws, as the mob's own MobAttacks keeps them.
		var mob_attacks := MobAttacks.new()
		# Leading draws of the shared generator before the decisions that matched the client.
		var leading_draws: Dictionary = { }
		for index: int in range(1, ticks.size()):
			var before: Dictionary = ticks[index - 1]
			var tick: Dictionary = ticks[index]
			if int(tick["tick"]) != int(before["tick"]) + 1:
				continue
			var mob: Variant = tick.get("mobs", { }).get(key)
			var previous: Variant = before.get("mobs", { }).get(key)
			if mob == null or previous == null or not mob.has("body") or not previous.has("body"):
				continue
			var body: Dictionary = mob["body"]
			var previous_body: Dictionary = previous["body"]
			var now: int = int(tick["update_time"]) - TICK_MS
			var drawn: Dictionary = _drawn_before(frames, frame_times, now, before, key, previous_body)
			# The character's update (earlier in the same tick) refreshed where it is shown.
			var user_at := Vector2i(tick["shown_position"][0], tick["shown_position"][1])
			var user_before := Vector2i(tick["shown_previous"][0], tick["shown_previous"][1])
			var mob_at := Vector2i(drawn["mob"][0], drawn["mob"][1])
			# Mob attacks are processed after the character's update, whose touch test may have just hit it.
			var touched_now: bool = absi(int(tick["hit_timer"])) == BodyAttack.INVULNERABLE_MS - BodyAttack.TIMER_STEP_MS
			# The character's update has also counted its hit timer down by then.
			var vulnerable: bool = absi(int(before["hit_timer"])) <= BodyAttack.TIMER_STEP_MS and not touched_now
			# Landing: queued attacks that are due this tick. The first that hits makes the character invulnerable, so
			# the client shows one hit for all of them (an area attack lands several columns at once).
			var due: int = 0
			var any_hit: bool = false
			for entry: Array in queued.duplicate():
				if now - int(entry[0]) < 0:
					continue
				queued.erase(entry)
				var user_area: Rect2i = BodyAttack.get_character_area(int(before["move_action"]), user_at, user_before)
				var queued_attack: MobAttackData = data.attacks[int(entry[2])]
				# Targeted attacks can't be dodged; only range attacks check jumpAttack.
				any_hit = (
					any_hit or queued_attack.type == MobAttackData.Type.TARGETED
					or user_area.intersects(entry[1]) \
							and (
						queued_attack.type != MobAttackData.Type.RANGE
						or not queued_attack.jump_attack or int(tick["foothold"]) != 0
					)
				)
				due += 1
			if due > 0:
				landed += due
				# A miss (avoided by the character's stats) still landed.
				var client_hit: bool = absi(int(tick["hit_timer"])) == BodyAttack.INVULNERABLE_MS
				if (any_hit and vulnerable) != client_hit:
					mismatches.append(
						"tick %d: attack landing hit %s, client %s" % [tick["tick"], any_hit and vulnerable, client_hit]
					)
			# Projectiles: a hit while the character's body contains the point it has reached.
			var swept: Rect2i = BodyAttack.get_character_area(int(before["move_action"]), user_at, user_before)
			var bullet_hit: bool = false
			for bullet: MobAttacks.Bullet in flying.duplicate():
				if now - bullet.end_ms >= 0:
					flying.erase(bullet)
				elif now - bullet.start_ms >= 0:
					if bullet.shown_ms < 0:
						bullet.shown_ms = now
					# The projectile is where its layer was drawn last (the time of the last frame).
					var point: Array[float] = bullet.position_at(int(drawn["time"]))
					bullet_hit = bullet_hit or swept.has_point(Vector2i(int(point[0]), int(point[1])))
			if bullet_hit and vulnerable:
				projectile_hits += 1
				if absi(int(tick["hit_timer"])) != BodyAttack.INVULNERABLE_MS:
					mismatches.append("tick %d: projectile should hit" % tick["tick"])
			# Action end.
			if action_end_tick == int(tick["tick"]) and int(body["action"]) != -1:
				mismatches.append("tick %d: action should have ended, client %d" % [tick["tick"], body["action"]])
			if action_end_tick > 0 and int(body["action"]) == -1 and int(previous_body["action"]) >= 0 \
					and action_end_tick != int(tick["tick"]):
				mismatches.append("tick %d: action ended, expected tick %d" % [tick["tick"], action_end_tick])
			# Every action that starts ends after its frames (rounded up to ticks).
			if int(previous_body["action"]) == -1 and int(body["action"]) >= MobAttacks.ATTACK_ACTION:
				action_end_tick = int(tick["tick"]) + _action_ticks(
					data.get_animation(MobData.get_action_name(int(body["action"])))
				) - 1
			# Skills: the server's answer may have just asked for one (between ticks); any skill action must be one of
			# the template's, and a skill already pending while the mob could act must be used.
			if int(previous_body["action"]) == -1 and int(body["action"]) >= MobData.SKILL_ACTION:
				skills_used += 1
				var known: bool = false
				for entry: MobSkillEntry in data.skills:
					known = known or MobData.SKILL_ACTION + entry.action - 1 == int(body["action"])
				if not known:
					mismatches.append("tick %d: skill action %d not in the template" % [tick["tick"], body["action"]])
				continue
			# Decision: a skill the server asked for first, then an attack.
			if int(previous_body["action"]) != -1 or int(previous_body.get("move_state", 0)) != 4:
				continue
			if int(previous["foothold"]) == 0 and int(previous["ability"]) != MobMovementController.MoveAbility.FLY:
				continue
			var pending_skill: int = int(previous_body.get("skill", [0, 0])[0])
			var skill_entry: MobSkillEntry = null
			for entry: MobSkillEntry in data.skills:
				if pending_skill != 0 and entry.skill_id == pending_skill:
					skill_entry = entry
			if skill_entry != null:
				mismatches.append(
					"tick %d: should use skill %d, client action %d" % [tick["tick"], pending_skill, body["action"]]
				)
				continue
			var simulated: Variant = before.get("mobs", { }).get(previous_body.get("simulated", ""))
			if simulated == null or int(simulated["target"]) == 0 or data.attacks.is_empty():
				continue
			decisions += 1
			var target_body: Rect2i = BodyAttack.get_character_area(int(before["move_action"]), user_at, user_at)
			var facing_left: bool = (
				int(data.get_info("noFlip", 0)) != 0 or MoveAction.is_facing_left(int(previous["move_action"]))
			)
			var client_started: bool = int(body["action"]) >= MobAttacks.ATTACK_ACTION \
					and int(body["action"]) < MobAttacks.ATTACK_ACTION + 9
			var delayed: Array = body.get("delayed_attacks", [])
			# The choice (and area columns) come from the shared generator as it was before this tick, after some
			# leading draws by other code: take the first count of them that gives the client's attack.
			var choice: Dictionary = { }
			for leading: int in MAX_LEADING_DRAWS + 1:
				var random := CRand32.new(1, 2, 3)
				if before.has("attack_random"):
					random = CRand32.new(
						int(before["attack_random"][0]),
						int(before["attack_random"][1]),
						int(before["attack_random"][2]),
					)
				for _draw: int in leading:
					random.next()
				choice = MobAttacks.choose(
					data.attacks,
					mob_at,
					facing_left,
					int(data.get_info("noFlip", 0)) == 0,
					int(previous_body.get("mp", 0)),
					target_body,
					random,
					now,
					mob_attacks.last_area_ms,
					space,
				)
				if choice.is_empty() or not client_started or not before.has("attack_random"):
					break
				var chosen: MobAttackData = choice["attack"]
				if (
					MobAttacks.ATTACK_ACTION + chosen.index == int(body["action"])
					and (
						not MobAttacks.is_area(chosen) \
								or _area_entries(chosen, now, mob_at, choice, space)
						== _client_area_entries(chosen, now, delayed)
					)
				):
					leading_draws[leading] = int(leading_draws.get(leading, 0)) + 1
					break
			if choice.is_empty() != not client_started:
				mismatches.append(
					"tick %d: attack started %s, client %s" % [tick["tick"], not choice.is_empty(), client_started]
				)
				continue
			if not client_started:
				continue
			started += 1
			if int(body["action"]) >= MobData.SKILL_ACTION:
				continue
			var attack: MobAttackData = data.attacks[int(body["action"]) - MobAttacks.ATTACK_ACTION]
			if attack.type == MobAttackData.Type.RANGE:
				var area: Rect2i = MobAttacks._place(attack.area, mob_at, choice["facing_left"])
				var expected: Array = [
					now + attack.attack_after,
					0,
					area.position.x,
					area.position.y,
					area.end.x,
					area.end.y,
					1 if choice["facing_left"] else 0,
					attack.index,
				]
				var found: bool = false
				for entry: Array in delayed:
					if entry.map(
						func(value: Variant) -> int:
							return int(value),
					) == expected:
						found = true
				if not found:
					mismatches.append("tick %d: queued %s, client %s" % [tick["tick"], expected, delayed])
				queued.append([now + attack.attack_after, area, attack.index])
			elif attack.type == MobAttackData.Type.TARGETED:
				# Queued only when the target is within reach; the client's entry carries the target instead of an area.
				var reaches: bool = MobAttacks._reaches_target(attack, mob_at, choice["facing_left"], target_body)
				var found: bool = false
				for entry: Array in delayed:
					found = (
						found
						or (
								int(entry[0]) == now + attack.attack_after and int(entry[1]) == 1 \
									and int(entry[6]) == (1 if choice["facing_left"] else 0)
							and int(entry[7]) == attack.index
						)
					)
				if found != reaches:
					mismatches.append(
						"tick %d: targeted attack queued %s, client %s" % [tick["tick"], reaches, delayed]
					)
				if reaches:
					queued.append([now + attack.attack_after, Rect2i(), attack.index])
			elif MobAttacks.is_area(attack):
				if choice.get("attack") != attack:
					mismatches.append(
						"tick %d: chose attack %d, client attack %d"
						% [tick["tick"], (choice["attack"] as MobAttackData).index, attack.index]
					)
					continue
				var expected: Array = _area_entries(attack, now, mob_at, choice, space)
				var client: Array = _client_area_entries(attack, now, delayed)
				if expected != client:
					mismatches.append("tick %d: area columns %s, client %s" % [tick["tick"], expected, client])
				mob_attacks.begin(attack, now, mob_at, choice["facing_left"], choice["option"], space)
				for entry: MobAttacks.Pending in mob_attacks.pending:
					queued.append([entry.time_ms, entry.area, attack.index])
				mob_attacks.pending.clear()
			elif attack.type == MobAttackData.Type.PROJECTILE:
				var bullet: MobAttacks.Bullet = MobAttacks._launch(
					attack,
					now,
					mob_at,
					choice["facing_left"],
					choice["option"],
				)
				var expected: Array = [
					bullet.start_ms,
					bullet.end_ms,
					bullet.start.x,
					bullet.start.y,
					bullet.end.x,
					bullet.end.y,
					1 if choice["facing_left"] else 0,
				]
				var found: bool = false
				for entry: Array in body.get("bullets", []):
					if entry.slice(0, 7).map(
						func(value: Variant) -> int:
							return int(value),
					) == expected:
						found = true
				if not found:
					mismatches.append("tick %d: launched %s, client %s" % [tick["tick"], expected, body.get("bullets")])
				flying.append(bullet)
		if not reported:
			_report.append("== mob attacks ==")
			reported = true
		_report.append(
			"mob %s (%d): %d skills used, %d decisions, %d attacks, %d landings, %d projectile hits, %d differ"
			% [key, templates[key], skills_used, decisions, started, landed, projectile_hits, mismatches.size()]
		)
		if not leading_draws.is_empty():
			_report.append("  leading draws of the shared generator before matched choices: %s" % leading_draws)
		for line: String in mismatches.slice(0, 8):
			_report.append("  " + line)
		all_identical = all_identical and mismatches.is_empty()
	if reported:
		_report.append("mob attacks: %s" % ("IDENTICAL" if all_identical else "DIVERGED"))


## Replays the character's basic attacks (the recording must hold its attack action and generator): every
## attack the client started must use the action rolled from the character's generator, and the mob its range
## reaches must start a hit reaction when the hit lands (unless still reacting); no other mob may react.
## Assumes the 1302000 sword.
func _replay_character_attacks(ticks: Array, recording: Dictionary) -> void:
	if ticks.is_empty() or not ticks[0].has("user_action"):
		return
	var weapon: AvatarPartData = Assets.avatar_part("Weapon", 1302000)
	var body: AvatarPartData = Assets.avatar_part("", 2000)
	if weapon == null or body == null:
		return
	var templates: Dictionary = recording.get("mob_templates", { })
	# The attack speed clamp is a rule; the action numbers and names are the client's v83 data either way.
	var scale: float = WeaponAttack.get_delay_scale(weapon)
	var rules: ClientRules.Client = ClientRules.client
	ClientRules.client = ClientRules.Client.V83
	var starts: int = 0
	var hits: int = 0
	var mismatches: Array[String] = []
	# Ticks a hit reaction must start on, by mob, and the ticks reactions started on.
	var expected: Dictionary = { }
	var reacted: Dictionary = { }
	var previous_actions: Dictionary = { }
	for index: int in range(1, ticks.size()):
		var before: Dictionary = ticks[index - 1]
		var tick: Dictionary = ticks[index]
		for key: String in tick.get("mobs", { }):
			var mob: Variant = tick["mobs"][key]
			if mob == null or not mob.has("body"):
				continue
			var mob_action: int = int(mob["body"].get("action", -1))
			if MobData.is_hit_action(mob_action) and not MobData.is_hit_action(int(previous_actions.get(key, -1))):
				reacted[int(tick["tick"])] = key
			previous_actions[key] = mob_action
		if int(tick["tick"]) != int(before["tick"]) + 1 or int(before["user_action"]) >= 0 \
				or int(tick["user_action"]) < 0:
			continue
		starts += 1
		var random := CRand32.new(
			int(before["character_random"][0]),
			int(before["character_random"][1]),
			int(before["character_random"][2]),
		)
		var roll: int = random.next()
		var prone: bool = MoveAction.get_action(int(before["move_action"])) == MoveAction.PRONE
		var action: int = WeaponAttack.choose_action(weapon, prone, roll)
		if action != int(tick["user_action"]):
			mismatches.append("tick %d: attack action %d, client %d" % [tick["tick"], action, tick["user_action"]])
			continue
		var duration: int = 0
		for frame: AvatarFrameData in body.get_frames(WeaponAttack.get_action_name(action)):
			duration += maxi(int(frame.delay * scale), 1)
		var hit_ms: int = WeaponAttack.get_hit_ms(body, WeaponAttack.get_action_name(action), duration)
		var at := Vector2i(before["shown_position"][0], before["shown_position"][1])
		var area: Rect2i = WeaponAttack.get_range(
			weapon,
			action,
			at,
			MoveAction.is_facing_left(int(before["move_action"])),
		)
		for key: String in before.get("mobs", { }):
			var mob: Variant = before["mobs"][key]
			if mob == null or not mob.has("body") or int(templates.get(key, 0)) == 0:
				continue
			if area.intersects(_mob_hit_area(mob)):
				hits += 1
				# The hit lands on the first update at or after its time.
				expected[int(tick["tick"]) + ceili(hit_ms / float(TICK_MS))] = key
				break
	var reactions: int = 0
	for tick_number: int in reacted:
		reactions += 1
		if not expected.has(tick_number):
			mismatches.append("tick %d: %s reacted to a hit not expected" % [tick_number, reacted[tick_number]])
	_report.append("== character attacks ==")
	_report.append(
		"%d attacks, %d reached a mob, %d hit reactions, %d differ" % [starts, hits, reactions, mismatches.size()]
	)
	for line: String in mismatches.slice(0, 8):
		_report.append("  " + line)
	_report.append("character attacks: %s" % ("IDENTICAL" if mismatches.is_empty() else "DIVERGED"))
	ClientRules.client = rules


## Replays the flash after hits (CUser 0x930B27; the recording must hold the client's flash counter): the
## counter advances on every update that ends with the hit timer still positive and the character alive, and
## the avatar is dark on the updates where it reaches 0 or 1 modulo 4.
func _replay_hit_flash(ticks: Array) -> void:
	if ticks.is_empty() or not ticks[0].has("flash_counter"):
		return
	var compared: int = 0
	var dark: int = 0
	var mismatches: Array[String] = []
	for index: int in range(1, ticks.size()):
		var before: Dictionary = ticks[index - 1]
		var tick: Dictionary = ticks[index]
		if int(tick["tick"]) != int(before["tick"]) + 1:
			continue
		compared += 1
		var flashing: bool = (
			int(tick["hit_timer"]) > 0 and MoveAction.get_action(int(tick["move_action"])) != MoveAction.DEAD
		)
		var expected: int = int(before["flash_counter"]) + (1 if flashing else 0)
		if flashing and BodyAttack.is_flash_dark(expected):
			dark += 1
		if expected != int(tick["flash_counter"]):
			mismatches.append("tick %d: flash counter %d, client %d" % [tick["tick"], expected, tick["flash_counter"]])
	_report.append("== hit flash ==")
	_report.append("%d ticks compared, %d dark, %d differ" % [compared, dark, mismatches.size()])
	for line: String in mismatches.slice(0, 8):
		_report.append("  " + line)
	_report.append("hit flash: %s" % ("IDENTICAL" if mismatches.is_empty() else "DIVERGED"))


## The area a recorded mob is hit in: its frame bounds, mirrored to its facing and swept from its previous
## shown position to the current one (0x664559).
func _mob_hit_area(mob: Dictionary) -> Rect2i:
	var body: Dictionary = mob["body"]
	var bounds: Array = body["rect"]
	var rect := Rect2i(bounds[0], bounds[1], bounds[2] - bounds[0], bounds[3] - bounds[1])
	if not rect.has_area():
		return Rect2i()
	return BodyAttack.get_mob_part_area(
		rect,
		_mob_facing_left(mob),
		Vector2i(body["shown"][0], body["shown"][1]),
		Vector2i(body["shown_previous"][0], body["shown_previous"][1]),
	)


## The entries an area attack started at [param now] queues, as the client lists them (time, type, area,
## facing, attack), sorted.
static func _area_entries(
	attack: MobAttackData,
	now: int,
	mob_at: Vector2i,
	choice: Dictionary,
	space: PhysicalSpace,
) -> Array:
	var scratch := MobAttacks.new()
	scratch.begin(attack, now, mob_at, choice["facing_left"], choice["option"], space)
	var entries: Array = []
	for entry: MobAttacks.Pending in scratch.pending:
		entries.append(
			[
				entry.time_ms,
				int(attack.type),
				entry.area.position.x,
				entry.area.position.y,
				entry.area.end.x,
				entry.area.end.y,
				1 if entry.facing_left else 0,
				attack.index,
			]
		)
	entries.sort()
	return entries


## The client's queued entries of the area attack started at [param now], sorted.
static func _client_area_entries(attack: MobAttackData, now: int, delayed: Array) -> Array:
	var entries: Array = []
	for entry: Array in delayed:
		if int(entry[1]) == int(attack.type) and int(entry[0]) == now + attack.attack_after:
			entries.append(
				entry.map(
					func(value: Variant) -> int:
						return int(value),
				)
			)
	entries.sort()
	return entries


## Returns what the last frame drawn before the update at [param now] showed: "user" and "mob" as
## [x, y, previous x, previous y], and its "time"; falls back to the recorded tick [param before].
static func _drawn_before(
	frames: Array,
	frame_times: Array,
	now: int,
	before: Dictionary,
	mob_key: String,
	mob_body: Dictionary,
) -> Dictionary:
	var index: int = frame_times.bsearch(now) - 1
	if index >= 0 and frames[index].has("user_shown") and frames[index]["mob_shown"].has(mob_key):
		return {
			"user": frames[index]["user_shown"],
			"mob": frames[index]["mob_shown"][mob_key],
			"time": int(frames[index]["time"]),
		}
	var user: Array = before["shown_position"] + before["shown_previous"]
	var mob: Array = mob_body["shown"] + mob_body["shown_previous"]
	return { "user": user, "mob": mob, "time": now }


## Ticks an action animation lasts: each frame its delay rounded up to whole ticks (CMob 0x666205).
static func _action_ticks(animation: SpriteAnimationData) -> int:
	var total: int = 0
	if animation == null:
		return 0
	for frame: SpriteData in animation.frames:
		total += ceili(maxi(frame.delay, 1) / float(TICK_MS))
	return total


## Returns the movement-path time at recorded tick [param index] that best reproduces the ticks after it: every
## possible phase is replayed for up to [constant PHASE_TRIAL_TICKS] ticks, and the one matching longest wins
## (the whole-number guess of [method _move_path_phase_after] on ties). Walking at some speeds lands on whole
## numbers without a send, which fools the guess alone.
func _move_path_phase_by_trial(space: PhysicalSpace, ticks: Array, index: int) -> int:
	var guess: int = _move_path_phase_after(ticks, index)
	var phases: Array[int] = [guess]
	for phase: int in range(0, PlayerMovementController.MOVE_PATH_INTERVAL_MS, TICK_MS):
		if phase != guess:
			phases.append(phase)
	var best_phase: int = guess
	var best_score: int = -1
	for phase: int in phases:
		var trial: PlayerMovementController = _restore_player(space, ticks[index], phase)
		var score: int = 0
		var previous: Dictionary = ticks[index]
		for ahead: int in range(1, PHASE_TRIAL_TICKS + 1):
			if index + ahead >= ticks.size():
				break
			var target: Dictionary = ticks[index + ahead]
			if int(target["tick"]) != int(previous["tick"]) + 1:
				break
			var jumped: bool = (
				_left_ground_upwards(previous, target) \
						and not _down_jump_presses.has(int(target["tick"]) - 1)
				and not _knockbacks.has(int(target["tick"]) - 1)
			)
			var stepped: Dictionary = _run_plan(trial, _plans(previous, target, 1, jumped)[0], int(previous["tick"]))
			if not _matches(stepped[int(target["tick"])], target):
				break
			score += 1
			previous = target
		if score > best_score:
			best_score = score
			best_phase = phase
	return best_phase


## Returns the movement-path time at recorded tick [param index], from the next tick whose position and speed
## are whole numbers (the client snaps to its sent path every [constant PlayerMovementController.MOVE_PATH_INTERVAL_MS]).
func _move_path_phase_after(ticks: Array, index: int) -> int:
	var interval: int = PlayerMovementController.MOVE_PATH_INTERVAL_MS
	@warning_ignore("integer_division")
	for ahead: int in range(1, interval / TICK_MS + 2):
		if index + ahead >= ticks.size():
			break
		var state: Dictionary = ticks[index + ahead]
		if int(state["tick"]) != int(ticks[index]["tick"]) + ahead:
			break
		var whole: bool = true
		for key: String in ["x", "y", "vx", "vy"]:
			whole = whole and is_equal_approx(float(state[key]), roundf(float(state[key])))
		if whole:
			return interval - ahead * TICK_MS
	return 0


## The character's shoe in recorded state [param state]: the recorded walk speed (1.2 at Speed 100 under the CW
## rules), or the defaults for recordings without it (made before 2026-10-26, all at v83's 1.0).
func _shoe_of(state: Dictionary) -> MovementAttributes:
	var shoe := MovementAttributes.new()
	shoe.walk_speed = float(state.get("walk_speed", shoe.walk_speed))
	return shoe


## Returns a player controller in the recorded state [param state].
func _restore_player(space: PhysicalSpace, state: Dictionary, move_path_phase_ms: int) -> PlayerMovementController:
	var controller := PlayerMovementController.new(space)
	controller.attributes = _shoe_of(state)
	var below: Array = space.find_foothold_below(roundi(state["x"]), roundi(state["y"]) - 1)
	var on_foothold: Foothold = below[0] if state["foothold"] != 0 else null
	controller.place(
		roundi(state["x"]),
		roundi(state["y"]),
		state["vx"],
		state["vy"],
		state["move_action"],
		on_foothold,
	)
	controller.x = state["x"]
	controller.y = state["y"]
	controller.vx = state["vx"]
	controller.vy = state["vy"]
	if on_foothold != null:
		controller.foothold_distance = on_foothold.distance_of(controller.x, controller.y)
		controller.foothold_speed = on_foothold.project(controller.vx, controller.vy)
	controller.previous_x = state["previous_x"]
	controller.previous_y = state["previous_y"]
	controller.move_action = state["move_action"]
	controller.alert_ms = int(state.get("alert", 0))
	controller.move_path_elapsed_ms = move_path_phase_ms
	return controller


## Puts [param controller] into a recorded AI-copy state.
func _restore_mob(space: PhysicalSpace, controller: MobMovementController, state: Dictionary) -> void:
	var below: Array = space.find_foothold_below(roundi(state["x"]), roundi(state["y"]) - 1)
	controller.place(
		roundi(state["x"]),
		roundi(state["y"]),
		state["vx"],
		state["vy"],
		state["move_action"],
		below[0] if state["foothold"] != 0 else null,
	)
	controller.x = state["x"]
	controller.y = state["y"]
	if controller.foothold != null:
		controller.foothold_distance = controller.foothold.distance_of(controller.x, controller.y)
		controller.foothold_speed = controller.foothold.project(controller.vx, controller.vy)
	controller.previous_x = state["previous_x"]
	controller.previous_y = state["previous_y"]
	controller.move_action = state["move_action"]
	controller.input_x = state["input_x"]
	controller.direction = state["direction"]
	controller.decision_ticks = state["decision_ticks"]
	controller.chase_ms = state["chase_ms"]
	controller.ai_elapsed_ms = 0
	if int(state["ability"]) == MobMovementController.MoveAbility.FLY:
		controller.fly_destination = Vector2i(state["direction"], state["decision_ticks"])
		controller.fly_heading = state.get("flying", 0) != 0
		controller.fly_group = state.get("fly_group", -1)
		controller.fly_counter = state.get("fly_counter", 0)


func _runs_ai_here(ticks: Array, key: String, start: int) -> bool:
	var first: Dictionary = ticks[start]["mobs"][key]
	for index: int in range(start + 1, ticks.size()):
		var state: Variant = ticks[index].get("mobs", { }).get(key)
		if (
			state != null
			and (
				state["random"] != first["random"] or state["wander_random"] != first["wander_random"]
				or state["decision_ticks"] != first["decision_ticks"]
			)
		):
			return true
	return false


func _same_mob_state(a: Dictionary, b: Dictionary) -> bool:
	for field: String in ["x", "y", "vx", "vy", "direction", "decision_ticks"]:
		if a[field] != b[field]:
			return false
	return a["random"] == b["random"] and a["wander_random"] == b["wander_random"]


func _mob_matches(controller: MobMovementController, recorded: Dictionary) -> bool:
	var flyer: bool = controller.move_ability == MobMovementController.MoveAbility.FLY
	var direction: int = controller.fly_destination.x if flyer else controller.direction
	var timer: int = controller.fly_destination.y if flyer else controller.decision_ticks
	if absf(controller.x - recorded["x"]) > EPSILON or absf(controller.y - recorded["y"]) > EPSILON:
		return false
	if absf(controller.vx - recorded["vx"]) > EPSILON or absf(controller.vy - recorded["vy"]) > EPSILON:
		return false
	if direction != int(recorded["direction"]) or timer != int(recorded["decision_ticks"]):
		return false
	var generators: Dictionary = recorded.get(
		"randoms",
		{ "random": recorded["random"], "wander_random": recorded["wander_random"] },
	)
	for generator: String in generators:
		if (controller.get(generator) as CRand32).seed1 != int(generators[generator][0]):
			return false
	return true


## Returns the possible per-tick inputs ([code][input_x, input_y, jump][/code] per tick) between two recorded
## ticks [param steps] apart: the input change may fall on any of them, and so may a jump.
func _plans(before: Dictionary, after: Dictionary, steps: int, jumped: bool) -> Array:
	var old_input := Vector2i(before["input_x"], before["input_y"])
	var new_input := Vector2i(after["input_x"], after["input_y"])
	var change_points: Array = [0] if old_input == new_input else range(steps - 1, -1, -1)
	# Leaving the ground upwards is usually a jump, but walking off the top of a slope looks the same.
	var jump_points: Array = range(steps - 1, -1, -1) + [-1] if jumped else [-1]
	var plans: Array = []
	for change: int in change_points:
		for jump: int in jump_points:
			var plan: Array = []
			for step: int in steps:
				var input: Vector2i = new_input if step >= change else old_input
				plan.append([input.x, input.y, step == jump])
			plans.append(plan)
	return plans


func _run_plan(controller: PlayerMovementController, plan: Array, from_tick: int) -> Dictionary:
	var states: Dictionary = { }
	for step: int in plan.size():
		if _down_jump_presses.has(from_tick + step + 1):
			# The down key was held when jump was pressed, even if it is released by the time the tick samples it.
			controller.set_input(plan[step][0], 1)
			controller.press_jump()
		controller.set_input(plan[step][0], plan[step][1])
		if plan[step][2]:
			controller.press_jump()
		controller.work(TICK_MS)
		var knockback: Variant = _knockbacks.get(from_tick + step + 1)
		if knockback != null:
			controller.start_alert()
			if knockback != Vector2.ZERO:
				controller.add_impact(knockback.x, knockback.y)
		controller.count_down_alert()
		states[from_tick + step + 1] = _state_of(controller)
	return states


func _clone(space: PhysicalSpace, source: PlayerMovementController) -> PlayerMovementController:
	var copy := PlayerMovementController.new(space)
	for property: Dictionary in source.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var value: Variant = source.get(property["name"])
			copy.set(property["name"], value.duplicate() if value is Array or value is Dictionary else value)
	return copy


func _difference(ours: Dictionary, target: Dictionary) -> Vector4:
	return Vector4(
		absf(ours["x"] - target["x"]),
		absf(ours["y"] - target["y"]),
		absf(ours["vx"] - target["vx"]),
		absf(ours["vy"] - target["vy"]),
	)


func _matches(ours: Dictionary, target: Dictionary) -> bool:
	var delta: Vector4 = _difference(ours, target)
	return delta[delta.max_axis_index()] <= EPSILON and ours["on_foothold"] == (target["foothold"] != 0) \
			and ours["on_ladder"] == (target["ladder"] != 0)


func _state_of(controller: PlayerMovementController) -> Dictionary:
	return {
		"x": controller.x,
		"y": controller.y,
		"vx": controller.vx,
		"vy": controller.vy,
		"previous_x": controller.previous_x,
		"previous_y": controller.previous_y,
		"on_foothold": controller.foothold != null,
		"on_ladder": controller.ladder_rope != null,
		"group": controller.group,
		"move_action": controller.move_action,
	}


## True when the client jumped in [param after]: it stood or climbed in [param before] and now rises freely.
func _left_ground_upwards(before: Dictionary, after: Dictionary) -> bool:
	var was_supported: bool = before["foothold"] != 0 or before["ladder"] != 0
	var is_free: bool = after["foothold"] == 0 and after["ladder"] == 0
	return was_supported and is_free and after["vy"] < 0.0
