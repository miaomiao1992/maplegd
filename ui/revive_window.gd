## The revive window (decomp/spec/ui-drawing.md Part 5, field.md "Death and revive"; UI/Revive.img), on its scene
## (res://ui/<client>/Revive.tscn, the image's pieces plus the nodes [method build_extras] adds): "You have died." in
## Arial 13 bold white, left-aligned in "vector:msg_lt" – "vector:msg_rb" and centered in its height; REVIVE IN TOWN
## and the animated REVIVE ON THE SPOT (its two normal frames 300 ms apart), labeled in Arial 10 white (pressed
## #FFD3B1, disabled #DADADA; centered on the face, M). Without the on-the-spot grant the spot button is hidden and the
## town button moves right by "vector:town_center"'s x (58). Centered on screen, not modal, no keys, dragged anywhere off the
## buttons and kept on screen.
class_name ReviveWindow
extends Control

## REVIVE IN TOWN / REVIVE ON THE SPOT was clicked (the host decides whether the request goes out).
signal town_pressed
signal spot_pressed

const UI_NAME: String = "Revive"
## The image pieces drawn as they are; the animated spot button is rebuilt as a button.
const SHOWN: Array[String] = ["backgrnd", "button_town"]
const TOWN_BUTTON: String = "button:town"
const SPOT_PIECE: String = "anibutton:spot"
const MESSAGE: NodePath = ^"Message"
const SPOT: NodePath = ^"Spot"
const TOWN: NodePath = ^"button_town"
## StringPool 6080, 6081, 6082.
const DIED: String = "You have died."
const TOWN_LABEL: String = "REVIVE IN TOWN"
const SPOT_LABEL: String = "REVIVE ON THE SPOT"
const MESSAGE_SIZE: int = 13
const LABEL_SIZE: int = 10
const LABEL_COLOR := Color.WHITE
const LABEL_PRESSED := Color(0xFFD3B1FF)
const LABEL_DISABLED := Color(0xDADADAFF)
const SPOT_FRAME_MS: float = 300.0
const TOWN_SHIFT: String = "vector:town_center"

@export var layout: UiLayoutData

var _spot_frames: Array[Texture2D] = []
var _frame_ms: float = 0.0
var _dragging: bool = false
var _drag_offset := Vector2.ZERO


## The revive window for the current client: its saved scene, else one built from the converted image. Reviving on
## the spot is offered when [param on_the_spot].
static func create(on_the_spot: bool) -> ReviveWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	var window: ReviveWindow
	if ResourceLoader.exists(path):
		window = load(path).instantiate() as ReviveWindow
	else:
		window = ReviveWindow.new()
		window.layout = Assets.ui_layout(UI_NAME)
		if window.layout != null:
			UiSceneBuilder.build(window.layout, window)
			window.build_extras()
	window.set_on_the_spot(on_the_spot)
	return window


## Adds the nodes the image doesn't have: the message, the spot button (from the animated piece's states) and the
## two buttons' labels. The converted animated piece is hidden.
func build_extras() -> void:
	for child: Node in get_children():
		var piece := child as CanvasItem
		if piece != null:
			piece.visible = SHOWN.has(String(child.name))
	var background: SpriteData = layout.get_canvas("backgrnd")
	if background != null:
		size = background.texture.get_size()
	var message := UiText.new()
	message.name = String(MESSAGE)
	message.font = Assets.ui_font(MESSAGE_SIZE, true)
	message.font_size = MESSAGE_SIZE
	message.text = DIED
	var from := Vector2(layout.get_vector("vector:msg_lt"))
	var to := Vector2(layout.get_vector("vector:msg_rb"))
	var height: float = message.font.get_height(MESSAGE_SIZE) if message.font != null else float(MESSAGE_SIZE)
	message.position = Vector2(from.x, from.y + floorf((to.y - from.y - height) / 2.0))
	message.size = to - from
	add_child(message)
	var spot := TextureButton.new()
	spot.focus_mode = Control.FOCUS_NONE
	spot.name = String(SPOT)
	for entry: Array in [["normal", "texture_normal"], ["pressed", "texture_pressed"],
			["mouseOver", "texture_hover"], ["disabled", "texture_disabled"]]:
		var look: SpriteAnimationData = layout.get_animation("%s/%s" % [SPOT_PIECE, entry[0]])
		if look != null and not look.frames.is_empty():
			spot.set(entry[1], look.frames[0].texture)
			if entry[0] == "normal":
				spot.position = -Vector2(look.frames[0].origin)
	add_child(spot)
	var town: TextureButton = get_node(TOWN)
	for entry: Array in [[town, TOWN_LABEL], [spot, SPOT_LABEL]]:
		var button: TextureButton = entry[0]
		var label := UiText.new()
		label.name = "Label"
		label.font = Assets.ui_font(LABEL_SIZE)
		label.font_size = LABEL_SIZE
		label.text = entry[1]
		if label.font != null and button.texture_normal != null:
			var face: Vector2 = button.texture_normal.get_size()
			var text_size := Vector2(label.font.get_string_size(entry[1], HORIZONTAL_ALIGNMENT_LEFT, -1,
					LABEL_SIZE).x, label.font.get_height(LABEL_SIZE))
			label.position = ((face - text_size) / 2.0).floor()
		button.add_child(label)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var spot_normal: SpriteAnimationData = layout.get_animation("%s/normal" % SPOT_PIECE) if layout != null else null
	if spot_normal != null:
		for frame: SpriteData in spot_normal.frames:
			_spot_frames.append(frame.texture)
	(get_node(TOWN) as TextureButton).pressed.connect(town_pressed.emit)
	(get_node(SPOT) as TextureButton).pressed.connect(spot_pressed.emit)


## Shows the on-the-spot button, or hides (and disables) it and moves the town button over.
func set_on_the_spot(on_the_spot: bool) -> void:
	var spot: TextureButton = get_node(SPOT)
	spot.visible = on_the_spot
	spot.disabled = not on_the_spot
	var town: TextureButton = get_node(TOWN)
	var origin: SpriteData = _get_town_frame()
	var base: Vector2 = -Vector2(origin.origin) if origin != null else town.position
	var shift: float = float(layout.get_vector(TOWN_SHIFT).x) if layout != null else 0.0
	town.position = base + Vector2(0.0 if on_the_spot else shift, 0.0)


func _get_town_frame() -> SpriteData:
	if layout == null:
		return null
	var look: SpriteAnimationData = layout.get_button(TOWN_BUTTON).get("normal")
	return look.frames[0] if look != null and not look.frames.is_empty() else null


func _process(delta: float) -> void:
	var spot: TextureButton = get_node(SPOT)
	if spot.visible and _spot_frames.size() > 1:
		_frame_ms += delta * 1000.0
		spot.texture_normal = _spot_frames[int(_frame_ms / SPOT_FRAME_MS) % _spot_frames.size()]
	for button: TextureButton in [get_node(TOWN) as TextureButton, spot]:
		var label: UiText = button.get_node(^"Label")
		match button.get_draw_mode():
			BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED:
				label.color = LABEL_PRESSED
			BaseButton.DRAW_DISABLED:
				label.color = LABEL_DISABLED
			_:
				label.color = LABEL_COLOR


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = button.pressed
		_drag_offset = button.position
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		var parent := get_parent() as Control
		var screen: Vector2 = parent.size if parent != null else get_viewport_rect().size
		var target: Vector2 = position + motion.position - _drag_offset
		position = Vector2(clampf(target.x, 0.0, screen.x - size.x), clampf(target.y, 0.0, screen.y - size.y)).round()
