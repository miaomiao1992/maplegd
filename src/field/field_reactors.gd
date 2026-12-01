## The map's reactors (field.md "Reactors"): entering in the layer of the nearest foothold, state changes and leaving
## as the server sends them, and the local character's attacks that hit them (a basic swing hits one, an attack skill
## every one around the character). [member Field.reactors] stays the list [method Field._on_tick] ticks.
class_name FieldReactors
extends FieldClient

## Reactor hits (field.md "Reactors"): a skill reaches a reactor whose box widened by this holds the character, and
## lands this long after; footholds shorter than this don't place reactors.
const SKILL_REACH := Vector2i(60, 10)
const SKILL_HIT_DELAY_MS: int = 800
const MIN_REACTOR_FOOTHOLD: float = 8.0


func register(router: MessageRouter) -> void:
	router.on(Packet.REACTOR_ENTER, _on_reactor_entered)
	router.on(Packet.REACTOR_CHANGE, _on_reactor_change)
	router.on(Packet.REACTOR_LEAVE, _on_reactor_leave)


## A reactor entered: it shows in the layer and zMass of the foothold whose midpoint is nearest it (map-rendering
## z rules; footholds shorter than 8 px are skipped).
func _on_reactor_entered(message: Dictionary) -> void:
	var template: ReactorTemplate = ReactorTemplate.load_template(int(message["template_id"]))
	if template == null:
		return
	var at := Vector2i(int(message["x"]), int(message["y"]))
	var nearest: Foothold = null
	var best: float = INF
	for foothold: Foothold in field.space.footholds.values():
		if foothold.length < MIN_REACTOR_FOOTHOLD:
			continue
		var distance: float = Vector2(at).distance_squared_to(
			Vector2(foothold.x1 + foothold.x2, foothold.y1 + foothold.y2) / 2.0
		)
		if distance < best:
			best = distance
			nearest = foothold
	var view := ReactorView.new()
	view.object_id = int(message["object_id"])
	view.set_meta(LifeDrawOrder.Z_MASS_META, nearest.group if nearest != null else 0)
	field.get_life_container(nearest.layer if nearest != null else 0).add_child(view)
	view.enter(template, at, int(message["state"]), bool(message["flipped"]), field.time_ms)
	field.reactors[view.object_id] = view
	view.tree_exiting.connect(
		func() -> void:
			if field.reactors.get(view.object_id) == view:
				field.reactors.erase(view.object_id),
	)


func _on_reactor_change(message: Dictionary) -> void:
	var changed: ReactorView = field.reactors.get(int(message["object_id"]))
	if changed != null:
		var own: bool = field.is_own(int(message["owner_id"]))
		changed.change_state(
			int(message["state"]),
			int(message["hit_delay"]),
			int(message["event"]),
			int(message["next_hit_ms"]),
			own,
			field.time_ms,
		)


func _on_reactor_leave(message: Dictionary) -> void:
	var leaving: ReactorView = field.reactors.get(int(message["object_id"]))
	if leaving != null:
		# It stays listed (and ticking) until its last animation ends and it frees itself.
		leaving.leave(int(message["state"]), field.time_ms)


## An attack the character played may hit reactors (field.md "Reactors" 2, 3): a basic melee swing that hit no mob
## hits one reactor its range overlaps; an attack skill hits every reactor whose widened box holds the character.
func on_swung(swing: CharacterAttack.Swing) -> void:
	if field.player == null or field.connection == null or field.reactors.is_empty():
		return
	var facing_left: bool = MoveAction.is_facing_left(field.player.controller.move_action)
	var option: int = (int(field.player.controller.foothold != null) << 1) | int(facing_left)
	var user := Vector2i(int(field.player.controller.x), int(field.player.controller.y))
	if swing.skill == null:
		if swing.magic or not swing.shots.is_empty() or not swing.targets.is_empty() or not swing.area.has_area():
			return
		var hit: ReactorView = _pick_reactor(swing.area, facing_left, user.x)
		if hit != null:
			_hit_reactor(hit, option, swing.hit_ms, 0, facing_left)
		return
	var type: int = int(swing.skill.info.get("type", 0))
	var damage: int = swing.skill.get_value(swing.skill_level, "damage") if swing.skill_level > 0 else 2
	if type < 1 or type > 4 or damage < 2:
		return
	for view: ReactorView in field.reactors.values():
		if not view.can_be_hit(field.time_ms):
			continue
		var box: Rect2i = view.get_box()
		var widened := Rect2i(box.position - SKILL_REACH, box.size + SKILL_REACH * 2)
		if widened.has_point(user):
			_hit_reactor(view, option, SKILL_HIT_DELAY_MS, swing.skill.id, facing_left)


## The reactor a basic swing over [param area] hits: of the ready ones it strictly overlaps, facing right the first
## whose center is at or right of the character, else the last.
func _pick_reactor(area: Rect2i, facing_left: bool, user_x: int) -> ReactorView:
	var last: ReactorView = null
	for view: ReactorView in field.reactors.values():
		if not view.can_be_hit(field.time_ms):
			continue
		var box: Rect2i = view.get_box()
		var overlap: bool = (
			maxi(box.position.x, area.position.x) < mini(box.end.x, area.end.x)
			and maxi(box.position.y, area.position.y) < mini(box.end.y, area.end.y)
		)
		if not overlap:
			continue
		@warning_ignore("integer_division")
		if not facing_left and box.position.x + box.size.x / 2 >= user_x:
			return view
		last = view
	return last


func _hit_reactor(view: ReactorView, option: int, delay_ms: int, skill_id: int, facing_left: bool) -> void:
	field.connection.send(ReactorPackets.reactor_hit(view.object_id, option, delay_ms, skill_id))
	view.predict_hit(view.template.get_fired_event(view.state, facing_left, option & 2 != 0), delay_ms, field.time_ms)
