## The map's effects (field.md "Field effects and KPQ", "Clocks", "Weather", "Ships and instanced maps"): the cloud
## overlay, the ship and the time-of-day clock a map brings, the server's field effects (summon animations, screen
## shakes, named objects, effect screens, sounds), the field timer and item weather.
class_name FieldEffectsClient
extends FieldClient

## The summoned mobs' appear effects (Effect/Summon.img).
const SUMMON_EFFECT: String = "Summon"
## The field effect screens (Map/Effect.img).
const MAP_EFFECT: String = "map_effect"
## A field sound's volume: 100 is full, at most 128 (field.md "Field effects" 1).
const FIELD_SOUND_FULL: int = 100
const FIELD_SOUND_MAX: int = 128

## The map's time-of-day clock, null on maps without one.
var _map_clock: MapClock
## The map's ship, null on maps without one.
var _ship: ShipView


func register(router: MessageRouter) -> void:
	router.on(Packet.SHIP_STATE, _on_ship_state)
	router.on(Packet.SHIP_MOVE, _on_ship_move)
	router.on(Packet.CLOCK, _on_clock)
	router.on(Packet.CLOCK_DESTROY, _on_clock_destroy)
	router.on(Packet.WEATHER, _on_weather)
	router.on(Packet.FIELD_EFFECT, _show_field_effect)


## The map's own effects for a newly loaded map: the cloud overlay, the ship (away until the server says where it
## is) and the time-of-day clock.
func add_map_effects() -> void:
	_map_clock = null
	# Maps with info "cloud" get the drifting cloud overlay (field.md "Weather" 6).
	if field.data.info != null and int(field.data.info.properties.get("cloud", 0)) != 0:
		var clouds := CloudOverlay.new()
		clouds.name = &"Clouds"
		clouds.setup(_get_map_bounds())
		field.content.add_child(clouds)
	# A map with a ship shows it away and asks the server where it is.
	_ship = null
	if not field.data.ship.is_empty():
		_ship = ShipView.new()
		_ship.setup(field.data.ship)
		# z 398200: above the map, characters, portals and front backs (RE 2026-10-23, Phase 3 audit FLD-02); the chat
		# balloons now draw under the portals, so it sits right after the map, under the free effects.
		field.content.add_child(_ship)
		field.content.move_child(_ship, field.map.get_index() + 1)
	if field.data.clock.has_area():
		_map_clock = MapClock.new()
		_map_clock.area = field.data.clock
		_map_clock.get_now = func() -> int:
			return field.time_ms
		field.content.add_child(_map_clock)


## A map with a ship asks the server where it is (once the map is entered).
func request_ship() -> void:
	if _ship != null:
		send(ShipPackets.ship_request())


## The map's bounds: its view range where set, else its footholds' extent.
func _get_map_bounds() -> Rect2i:
	var low := Vector2i(1 << 30, 1 << 30)
	var high := Vector2i(-(1 << 30), -(1 << 30))
	for foothold: Foothold in field.space.footholds.values():
		low = Vector2i(mini(low.x, mini(foothold.x1, foothold.x2)), mini(low.y, mini(foothold.y1, foothold.y2)))
		high = Vector2i(maxi(high.x, maxi(foothold.x1, foothold.x2)), maxi(high.y, maxi(foothold.y1, foothold.y2)))
	var info: MapInfoData = field.data.info
	if info != null:
		var edges: int = info.view_range_edges
		if edges & MapInfoData.ViewRangeEdge.LEFT:
			low.x = info.view_range_left
		if edges & MapInfoData.ViewRangeEdge.TOP:
			low.y = info.view_range_top
		if edges & MapInfoData.ViewRangeEdge.RIGHT:
			high.x = info.view_range_right
		if edges & MapInfoData.ViewRangeEdge.BOTTOM:
			high.y = info.view_range_bottom
	return Rect2i(low, (high - low).max(Vector2i.ONE))


## A field effect (FIELD_EFFECT; field.md "Field effects and KPQ" 1): a summon animation at a point, a screen shake,
## named objects shown or hidden, a Map/Effect.img screen, or a Sound/Field.img sound. Assumed: the sound's volume
## and delay fields are ignored.
func _show_field_effect(message: Dictionary) -> void:
	match int(message["subtype"]):
		FieldEffectPackets.SUMMON:
			var effects: SpriteAnimationSetData = Assets.effect(SUMMON_EFFECT)
			if effects != null:
				OneShotEffect.play(
					field.map.get_layer(MapScene.LAYER_COUNT - 1).life,
					effects.get_animation(str(message.get("n", 0))),
					Vector2(int(message["x"]), int(message["y"])),
				)
		FieldEffectPackets.TREMBLE:
			if field.camera != null:
				field.camera.tremble(bool(message.get("heavy", false)), int(message.get("delay_ms", 0)))
		FieldEffectPackets.OBJECT_SHOW, FieldEffectPackets.OBJECT_HIDE:
			var shown: bool = int(message["subtype"]) == FieldEffectPackets.OBJECT_SHOW
			var object_name: String = str(message.get("name", ""))
			var prefix: bool = bool(message.get("prefix", false))
			for object: MapObject in field.map.find_children("*", "MapObject", true, false):
				var own_name: String = str(object.properties.get("name", ""))
				if (
					not own_name.is_empty()
					and (own_name == object_name or (prefix and own_name.begins_with(object_name)))
				):
					object.set_named_shown(shown)
		FieldEffectPackets.SCREEN:
			var screens: SpriteAnimationSetData = Assets.effect(MAP_EFFECT)
			if screens != null:
				hud.play_screen_effect(screens.get_animation(str(message.get("path", ""))))
		FieldEffectPackets.SOUND:
			# Sound/Field.img/<name>, or a full path when the name contains ".img" (audio.md 5); its volume capped at
			# 128 (100 = full), and a delay > 0 plays it that much later (field.md "Field effects" 1).
			var sound_name: String = str(message.get("name", ""))
			var shown: String = (
				sound_name.trim_prefix("Sound/").replace(".img", "")
				if sound_name.contains(".img")
				else "Field/" + sound_name
			)
			var loudness: float = mini(int(message.get("volume", FIELD_SOUND_FULL)), FIELD_SOUND_MAX) / float(
				FIELD_SOUND_FULL
			)
			var delay_ms: int = int(message.get("delay", 0))
			if delay_ms > 0:
				field.get_tree().create_timer(delay_ms / 1000.0).timeout.connect(
					func() -> void:
						Sfx.play(field, shown, 0, null, loudness),
				)
			else:
				Sfx.play(field, shown, 0, null, loudness)


## A clock message (decomp/spec/field.md "Clocks"): a type-2 timer, or the time for the map clock (type 1 makes
## nothing on a map without one).
func _on_clock(message: Dictionary) -> void:
	match int(message["type"]):
		ClockPackets.TIMER:
			hud.show_field_timer(
				int(message["seconds"]),
				func() -> int:
					return field.time_ms,
			)
		ClockPackets.TIME_OF_DAY:
			if _map_clock != null:
				_map_clock.set_time(int(message["hour"]), int(message["minute"]), int(message["second"]))


func _on_clock_destroy(_message: Dictionary) -> void:
	hud.remove_field_timer()


func _on_ship_state(message: Dictionary) -> void:
	if _ship != null:
		var state: int = int(message["state"])
		if state in [0, 1, 6]:
			_ship.arrive()
		elif state in [2, 5]:
			_ship.leave()


func _on_ship_move(message: Dictionary) -> void:
	if _ship != null:
		if [int(message["target"]), int(message["value"])] == [12, 6]:
			_ship.arrive()
		elif [int(message["target"]), int(message["value"])] == [8, 2]:
			_ship.leave()


func _on_weather(message: Dictionary) -> void:
	hud.show_weather(
		int(message["item_id"]),
		str(message.get("name", "")),
		str(message.get("text", "")),
		int(message.get("seconds", 0)),
	)
