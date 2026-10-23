## The server select step (decomp/spec/login-screens.md "Server select"; UI/Login.img/ServerSelect): one 800 × 600
## window with the worlds as planks (5 per row) and a scroll that rolls open with the picked world's channels
## (8 per row, each with a load gauge). The channel list opens only when the server sends the world's channel
## status; a click (or double-click) picks a channel and Go sends it.
class_name ServerSelectWindow
extends Control

## A world plank was clicked (the host sends SelectWorld).
signal world_clicked(world: int)
## A channel was chosen with Go or a double-click.
signal channel_chosen(world: int, channel: int)

enum ListState { COLLAPSED, EXPANDING, EXPANDED, COLLAPSING }

const ART: String = "ServerSelect/"
const WINDOW_SIZE := Vector2(800, 600)
const WORLD_COLUMNS: int = 5
const CHANNEL_COLUMNS: int = 8
## The long scroll above 24 channels (3 rows).
const SHORT_LIST_MAX: int = 24
const LABEL_SIZE: int = 11
const ENABLED_COLOR := Color(0x824F1CFF)
const DISABLED_COLOR := Color(0xC79C62FF)
const CHANNEL_LABEL_AT := Vector2(5, 1)
const GAUGE_AT := Vector2(4, 17)
const GAUGE_SIZE := Vector2(58, 9)
const RING_OFFSET := Vector2(-6, -5)
const CHANNEL_SIZE := Vector2(66, 30)
## The world plank text when the server sends no name.
const UNNAMED_WORLD: String = "World %d"
## Channel status values ([enum LoginServer.ChannelStatus]).
const UNSELECTABLE: int = 1
const CLOSED: int = 2

var _art: UiLayoutData
var _worlds: Array = []
var _current_world: int = -1
var _pending_world: int = -1
var _channels: Array = []
var _state: ListState = ListState.COLLAPSED
var _selected_channel: int = -1
var _list_short: bool = true
var _scroll_static: TextureRect
var _scroll_animation: UiAnimation
var _expanded_nodes := Control.new()
var _ring: TextureRect
var _go: TextureButton
var _world_buttons := Control.new()


static func create() -> ServerSelectWindow:
	var window := ServerSelectWindow.new()
	window._art = LoginArt.layout()
	window._build()
	return window


func _build() -> void:
	size = WINDOW_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_expanded_nodes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_animation = UiAnimation.new()
	_scroll_animation.visible = false
	_scroll_animation.finished.connect(_on_scroll_finished)
	_set_static_scroll(false)
	add_child(_scroll_animation)
	add_child(_world_buttons)
	add_child(_expanded_nodes)
	_expanded_nodes.visible = false


## Shows the server's worlds as planks; the rest of the last row is blank, disabled planks.
func set_worlds(worlds: Array) -> void:
	_worlds = worlds
	for child: Node in _world_buttons.get_children():
		child.queue_free()
	var origin := Vector2(_art.get_vector(ART + "vector:worldlist_lt"))
	var step := Vector2(int(_art.get_value(ART + "worldmargin_x", 107)), int(_art.get_value(ART + "worldmargin_y", 39)))
	var count: int = maxi(ceili(worlds.size() / float(WORLD_COLUMNS)) * WORLD_COLUMNS, WORLD_COLUMNS)
	for index: int in count:
		@warning_ignore("integer_division")
		var cell := origin + Vector2(index % WORLD_COLUMNS * step.x, index / WORLD_COLUMNS * step.y)
		var world: Dictionary = worlds[index] if index < worlds.size() else {}
		var world_id: int = int(world.get("id", -1))
		var art_path: String = ART + "BtWorld/%d" % world_id
		if world.is_empty() or _art.get_animation(art_path + "/normal") == null:
			art_path = ART + "BtWorld/-1"
		var button: TextureButton = LoginArt.state_button(_art, art_path, cell)
		button.position = cell
		_world_buttons.add_child(button)
		if world.is_empty():
			button.disabled = true
			continue
		if art_path.ends_with("/-1"):
			var world_name: String = str(world.get("name", ""))
			if world_name.is_empty():
				world_name = UNNAMED_WORLD % world_id
			var label: UiText = LoginArt.text(world_name, LABEL_SIZE, true, ENABLED_COLOR)
			var height: float = label.font.get_height(LABEL_SIZE) if label.font != null else float(LABEL_SIZE)
			LoginArt.center_text(label, button.texture_normal.get_size().x / 2.0,
					floorf((button.texture_normal.get_size().y - height) / 2.0))
			button.add_child(label)
		button.pressed.connect(_on_world_pressed.bind(world_id))


## The server's channel status for [param world] (each {"id", "load", "status"}): opens its channel list.
func show_channels(world: int, channels: Array) -> void:
	_pending_world = world
	_channels = channels
	if _state == ListState.EXPANDED and world != _current_world:
		_collapse()
	elif _state == ListState.COLLAPSED:
		_expand()


func _on_world_pressed(world: int) -> void:
	if _state == ListState.EXPANDING or _state == ListState.COLLAPSING or world == _current_world:
		return
	world_clicked.emit(world)


func _collapse() -> void:
	_state = ListState.COLLAPSING
	_expanded_nodes.visible = false
	Sfx.play(self, "UI/RollUp")
	_play_scroll("channellist_collapsed")


func _expand() -> void:
	_current_world = _pending_world
	_pending_world = -1
	_list_short = _channels.size() <= SHORT_LIST_MAX
	_state = ListState.EXPANDING
	Sfx.play(self, "UI/RollDown")
	_play_scroll("channellist_expanded")


func _play_scroll(name_prefix: String) -> void:
	var path: String = ART + "animation:%s%s" % [name_prefix, "_short" if _list_short else ""]
	if _scroll_static != null:
		_scroll_static.visible = false
	_scroll_animation.animation = LoginArt.frames(_art, path)
	_scroll_animation.play_once()


func _on_scroll_finished() -> void:
	if _state == ListState.COLLAPSING:
		_state = ListState.COLLAPSED
		_set_static_scroll(false)
		if _pending_world >= 0 and _pending_world != _current_world:
			_expand()
		return
	_state = ListState.EXPANDED
	_set_static_scroll(true)
	_build_channels()
	_expanded_nodes.visible = true


## The resting scroll: closed (frame 0 of the expand roll) or open (frame 0 of the collapse roll).
func _set_static_scroll(open: bool) -> void:
	if _scroll_static != null:
		_scroll_static.queue_free()
	var path: String = ART + "animation:%s%s/0" % ["channellist_collapsed" if open else "channellist_expanded",
		"_short" if _list_short else ""]
	_scroll_static = LoginArt.canvas(_art, path, Vector2.ZERO)
	if _scroll_static != null:
		add_child(_scroll_static)
		move_child(_scroll_static, 0)


func _build_channels() -> void:
	for child: Node in _expanded_nodes.get_children():
		child.queue_free()
	_selected_channel = -1
	var label_art: TextureRect = LoginArt.canvas(_art, ART + "WorldLabel/%d" % _current_world,
			Vector2(_art.get_vector(ART + "vector:channellist_label")))
	if label_art != null:
		_expanded_nodes.add_child(label_art)
	var origin := Vector2(_art.get_vector(ART + "vector:channellist_lt"))
	var step := Vector2(int(_art.get_value(ART + "channelmargin_x", 68)),
			int(_art.get_value(ART + "channelmargin_y", 32)))
	for index: int in _channels.size():
		var channel: Dictionary = _channels[index]
		@warning_ignore("integer_division")
		var cell := origin + Vector2(index % CHANNEL_COLUMNS * step.x, index / CHANNEL_COLUMNS * step.y)
		_expanded_nodes.add_child(_make_channel(channel, cell))
	_ring = LoginArt.canvas(_art, ART + "layer:channelSelected", Vector2.ZERO)
	if _ring != null:
		_ring.visible = false
		_expanded_nodes.add_child(_ring)
	_go = LoginArt.widget_button(_art, ART + "button:selectchannel")
	_go.disabled = true
	_go.pressed.connect(_choose)
	_expanded_nodes.add_child(_go)


## One channel cell: the button, "CH.n" and the load gauge (the gradient revealed up to the load, in pixels).
func _make_channel(channel: Dictionary, cell: Vector2) -> TextureButton:
	var status: int = int(channel.get("status", 0))
	var selectable: bool = status != UNSELECTABLE and status != CLOSED
	var button: TextureButton = LoginArt.state_button(_art, ART + "BtChannel", cell)
	button.position = cell
	button.disabled = not selectable
	var label: UiText = LoginArt.text("CH.%d" % (int(channel.get("id", 0)) + 1), LABEL_SIZE, true,
			ENABLED_COLOR if selectable else DISABLED_COLOR)
	label.position = CHANNEL_LABEL_AT
	button.add_child(label)
	var gauge := Control.new()
	gauge.position = GAUGE_AT
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(gauge)
	var fill := Control.new()
	fill.clip_contents = true
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.size = Vector2(clampf(float(channel.get("load", 0)), 0.0, GAUGE_SIZE.x) if selectable else GAUGE_SIZE.x,
			GAUGE_SIZE.y)
	fill.add_child(LoginArt.canvas(_art, ART + "BtChannel/gaugeCover", Vector2.ZERO))
	gauge.add_child(fill)
	if not selectable:
		gauge.add_child(LoginArt.canvas(_art, ART + "BtChannel/gaugeDisable", Vector2.ZERO))
	gauge.add_child(LoginArt.canvas(_art, ART + "BtChannel/gaugeEnable", Vector2.ZERO))
	var index: int = int(channel.get("id", 0))
	if selectable:
		button.gui_input.connect(_on_channel_input.bind(index, cell))
	return button


func _on_channel_input(event: InputEvent, channel: int, cell: Vector2) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	_selected_channel = channel
	if _ring != null:
		_ring.position = cell + RING_OFFSET
		_ring.visible = true
	_go.disabled = false
	if click.double_click:
		_choose()


func _choose() -> void:
	if _state == ListState.EXPANDED and _selected_channel >= 0:
		channel_chosen.emit(_current_world, _selected_channel)
