## The balloon over a room's owner that the whole map sees (social.md "Mini games" 3, "Player shops" 11;
## UI/MiniRoomBalloon.img). A game room: "backgrnd" (112 × 63), the game icon at (6, 39), private / public at (26, 39),
## "status1" (open) or "status2" (in game) at (60, 39) with the users / max digits at (69, 41) / (89, 41). A shop: the
## permit's "backgrnd_PlayerShop/<id>" (or the plain one), "icon" at (5, 41), "canEnter" / "cannotEnter" at (60, 39).
## The title (Arial 12 black) wraps in (6, 6)-(106, 34), at most 2 lines, the second 11 px lower (live). Centered on
## the owner with its bottom 75 px above the feet (M). A click inside it enters (shops only when open). Its parts are
## child nodes, made again for each balloon: the art and icons as [TextureRect]s, the title rows as [UiText]s.
class_name RoomBalloon
extends Node2D

const UI_NAME: String = "MiniRoomBalloon"
const BOTTOM_ABOVE_FEET: float = 75.0
const TITLE_LT := Vector2(6, 6)
const TITLE_RB := Vector2(106, 34)
const TITLE_LINE_STEP: float = 11.0
const TITLE_LINES: int = 2
const FONT_SIZE: int = 12
const GAME_ICON_AT := Vector2(6, 39)
const PRIVACY_AT := Vector2(26, 39)
const STATUS_AT := Vector2(60, 39)
const CUR_AT := Vector2(69, 41)
const MAX_AT := Vector2(89, 41)
const SHOP_ICON_AT := Vector2(5, 41)

## The server's balloon: "kind", "room_id", "title", "private", "piece", "board", "users", "max", "in_game" (games),
## "permit", "open" (shops).
var balloon: Dictionary = { }
var _background: SpriteData
var _title_rows: PackedStringArray = []


func _init(data: Dictionary = { }) -> void:
	z_index = 2
	set_balloon(data)


func set_balloon(data: Dictionary) -> void:
	balloon = data
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	_background = null
	if layout != null:
		if is_shop():
			_background = layout.get_canvas("backgrnd_PlayerShop/%d" % int(data.get("permit", 0)))
			if _background == null:
				_background = layout.get_canvas("backgrnd_PlayerShop/0")
		if _background == null:
			_background = layout.get_canvas("backgrnd")
	var width: float = float(_background.texture.get_width()) if _background != null else 112.0
	var height: float = float(_background.texture.get_height()) if _background != null else 63.0
	var origin: Vector2 = Vector2(_background.origin) if _background != null else Vector2.ZERO
	# The plain balloon's box: centered, bottom 75 px up; a permit's art keeps its origin offset from that box.
	position = (
		Vector2(-56.0, -BOTTOM_ABOVE_FEET - 63.0)
		if is_shop() and origin != Vector2.ZERO
		else Vector2(-floorf(width / 2.0), -BOTTOM_ABOVE_FEET - height)
	)
	_wrap_title(str(data.get("title", "")))
	_show_parts()


func is_shop() -> bool:
	return int(balloon.get("kind", 0)) == Packet.MINI_ROOM_PLAYER_SHOP


## Whether a click enters: game rooms always (the server checks), shops only when open.
func is_clickable() -> bool:
	return not is_shop() or bool(balloon.get("open", false))


## The drawn rect in the parent's coordinates.
func get_click_rect() -> Rect2:
	if _background == null:
		return Rect2(position, Vector2(112, 63))
	return Rect2(position - Vector2(_background.origin), _background.texture.get_size())


func _wrap_title(title: String) -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	_title_rows = PackedStringArray()
	if font == null:
		return
	var width: float = TITLE_RB.x - TITLE_LT.x
	var rest: String = title
	while not rest.is_empty() and _title_rows.size() < TITLE_LINES:
		var fitting: int = rest.length()
		var pen: float = 0.0
		for index: int in rest.length():
			pen += font.get_char_size(rest.unicode_at(index), FONT_SIZE).x
			if pen > width and index > 0:
				fitting = UiText.back_to_word(rest, index)
				break
		_title_rows.append(rest.left(fitting).strip_edges())
		rest = rest.substr(fitting).strip_edges()


## Makes the parts again: the background, the icons and digits, and the title rows.
func _show_parts() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null or _background == null:
		return
	_add(_background.texture, -Vector2(_background.origin))
	if is_shop():
		_add_piece(layout, "icon", SHOP_ICON_AT)
		_add_piece(layout, "canEnter" if bool(balloon.get("open", false)) else "cannotEnter", STATUS_AT)
	else:
		var game_icon: String = (
			"icon_omok"
			if int(balloon.get("kind", 0)) == Packet.MINI_ROOM_OMOK
			else "icon_card%d" % clampi(int(balloon.get("board", 0)), 0, 2)
		)
		_add_piece(layout, game_icon, GAME_ICON_AT)
		_add_piece(layout, "icon_private" if bool(balloon.get("private", false)) else "icon_public", PRIVACY_AT)
		var in_game: bool = bool(balloon.get("in_game", false))
		_add_piece(layout, "status2" if in_game else "status1", STATUS_AT)
		if not in_game:
			_add_piece(layout, "number/cur/%d" % int(balloon.get("users", 1)), CUR_AT)
			_add_piece(layout, "number/max/%d" % int(balloon.get("max", 2)), MAX_AT)
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	for row: int in _title_rows.size():
		var title := UiText.new()
		title.name = "Title%d" % row
		title.font = font
		title.font_size = FONT_SIZE
		title.color = Color.BLACK
		title.text = _title_rows[row]
		title.position = TITLE_LT + Vector2(0, TITLE_LINE_STEP * row)
		add_child(title)


func _add(texture: Texture2D, at: Vector2) -> void:
	var rect := TextureRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture = texture
	rect.size = texture.get_size()
	rect.position = at
	add_child(rect)


## Canvas [param path] (or an animation's first frame) at −its origin, or at [param at] without one.
func _add_piece(layout: UiLayoutData, path: String, at: Vector2) -> void:
	var piece: SpriteData = layout.get_canvas(path)
	if piece == null:
		var animation: SpriteAnimationData = layout.get_animation(path)
		piece = animation.frames[0] if animation != null and not animation.frames.is_empty() else null
	if piece != null:
		# Most pieces carry their place as the origin; the digits have none and use [param at].
		_add(piece.texture, -Vector2(piece.origin) if piece.origin != Vector2i.ZERO else at)
