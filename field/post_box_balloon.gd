## The house mailbox's balloon (decomp/spec/housing.md 7; UI/Housing.img/PostBox): the "w" / "d" (stretched) / "c"
## (the tail, centered) / "d" / "e" frame 36 px tall with its tail pointing down at the mailbox, the owner's citizenship
## badge on the left, the home name (Arial 12 white) over the owner's name (Arial 11 #40ACF4) 4 px apart, then the like
## button with the heart and the like count (Arial 11 white, 3 px after the heart) under it; 5 px padding, 8 px between
## the names and the like column. The like button sends a like (500 ms apart). Its scene
## (res://ui/<client>/PostBoxBalloon.tscn, made by [method build_extras]) holds the frame pieces, the badge, both
## names, the heart, the count and the like button; [method _lay_out] sizes them to the names.
class_name PostBoxBalloon
extends Control

signal like_pressed

const UI_NAME: String = "Housing"
const SCENE_NAME: String = "PostBoxBalloon"
const ROOT: String = "PostBox/"
const NAME_COLOR := Color8(0x40, 0xAC, 0xF4)
const HEIGHT: float = 36.0
const TAIL: float = 5.0
const BADGE_SIZE: float = 28.0
const LIKE_GAP_MS: int = 500
const NAME_SIZE: int = 12
const RESIDENT_SIZE: int = 11
const MIN_LIKE_WIDTH: float = 20.0
const HEART_DROP: float = 1.0
## Live's balloon is 4 px narrower than the pieces add up to (audit P56-14; M: which gap is smaller).
const WIDTH_FIX: float = 4.0
const FRAME_PIECES: Array[Array] = [["W", "w"], ["LeftFill", "d"], ["Tail", "c"], ["RightFill", "d"], ["E", "e"]]
const BADGE: NodePath = ^"Badge"
const HOME_NAME: NodePath = ^"HomeName"
const RESIDENT: NodePath = ^"Resident"
const HEART: NodePath = ^"Heart"
const LIKES: NodePath = ^"Likes"
const LIKE_BUTTON: NodePath = ^"Like"

var house: Dictionary = { }
var _last_like_ms: int = -LIKE_GAP_MS


static func create(shown: Dictionary) -> PostBoxBalloon:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	var balloon: PostBoxBalloon
	if ResourceLoader.exists(path):
		balloon = load(path).instantiate() as PostBoxBalloon
	else:
		balloon = PostBoxBalloon.new()
		balloon.build_extras()
	balloon.house = shown
	return balloon


## Adds the balloon's nodes (saved with its scene) at their heights: the frame, the badge, the names, the heart and
## count, and the like button.
func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var top: float = -HEIGHT - TAIL
	for piece: Array in FRAME_PIECES:
		var path: String = ROOT + str(piece[1])
		var rect: Control
		if piece[1] == "d":
			rect = UiSceneBuilder.make_tiled_canvas(layout, path)
			rect.size.y = HEIGHT
		else:
			rect = UiSceneBuilder.make_canvas(layout, path)
		rect.name = str(piece[0])
		rect.position.y = top
		add_child(rect)
	var badge := TextureRect.new()
	badge.name = String(BADGE)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(badge)
	var pad: float = float(Vector2(layout.get_vector(ROOT + "OffsetLT")).x)
	var name_top: float = top + pad
	var second: float = name_top + NAME_SIZE + float(layout.get_value(ROOT + "nameOffset", 4))
	add_child(_make_text(String(HOME_NAME), NAME_SIZE, Color.WHITE, name_top))
	add_child(_make_text(String(RESIDENT), RESIDENT_SIZE, NAME_COLOR, second))
	var heart: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "icon_like")
	heart.name = String(HEART)
	heart.position.y = second + HEART_DROP
	add_child(heart)
	add_child(_make_text(String(LIKES), RESIDENT_SIZE, Color.WHITE, second))
	var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:like")
	button.name = String(LIKE_BUTTON)
	button.position.y = top + pad
	add_child(button)


func _ready() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null or not has_node(LIKE_BUTTON):
		return
	(get_node(LIKE_BUTTON) as TextureButton).pressed.connect(
		func() -> void:
			var now: int = Time.get_ticks_msec()
			if now - _last_like_ms >= LIKE_GAP_MS:
				_last_like_ms = now
				like_pressed.emit(),
	)
	_lay_out(layout)


static func _make_text(text_name: String, font_size: int, color: Color, top: float) -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(font_size)
	line.font_size = font_size
	line.color = color
	line.position.y = top
	return line


## Fills the names, badge and count, and sizes the frame around them, centered on the tail.
func _lay_out(layout: UiLayoutData) -> void:
	var home_name: UiText = get_node(HOME_NAME)
	var resident: UiText = get_node(RESIDENT)
	var likes: UiText = get_node(LIKES)
	home_name.text = str(house.get("home_name", ""))
	resident.text = str(house.get("resident_name", ""))
	likes.text = str(int(house.get("likes", 0)))
	var pad: float = float(Vector2(layout.get_vector(ROOT + "OffsetLT")).x)
	var names_width: float = maxf(_width(home_name, NAME_SIZE), _width(resident, RESIDENT_SIZE))
	var heart: TextureRect = get_node(HEART)
	var heart_width: float = heart.size.x if heart.texture != null else 11.0
	var heart_gap: float = float(layout.get_value(ROOT + "heartIconTextGap", 3))
	var like_width: float = maxf(MIN_LIKE_WIDTH, heart_width + 3.0 + _width(likes, RESIDENT_SIZE))
	var width: float = (
		pad + BADGE_SIZE + pad + names_width + float(layout.get_value(ROOT + "midSpacing", 8)) + like_width + pad
		- WIDTH_FIX
	)
	var button: TextureButton = get_node(LIKE_BUTTON)
	button.position.x = width / 2.0 - pad - like_width + WIDTH_FIX
	# Your own house's like button is gray (live; audit P56-14).
	button.disabled = bool(house.get("is_owner", false))
	var left: float = -floorf(width / 2.0)
	_lay_out_frame(left, left + width)
	var grade: int = int(house.get("badge", house.get("grade", 0)))
	var badges: UiLayoutData = Assets.ui_layout("Citizenship")
	var badge: SpriteData = badges.get_canvas("badge/%d" % maxi(grade - 1, 0)) if badges != null else null
	var badge_rect: TextureRect = get_node(BADGE)
	badge_rect.visible = badge != null
	if badge != null:
		badge_rect.texture = badge.texture
		badge_rect.size = badge.texture.get_size()
		badge_rect.position = Vector2(left + pad, -HEIGHT - TAIL + floorf((HEIGHT - badge.texture.get_height()) / 2.0))
	home_name.position.x = left + pad + BADGE_SIZE + pad
	resident.position.x = home_name.position.x
	heart.position.x = button.position.x
	likes.position.x = heart.position.x + heart.size.x + heart_gap
	heart.visible = heart.texture != null
	likes.visible = heart.visible


## The frame from [param left] to [param right]: "w", "d" up to the centered tail "c", "d" again and "e".
func _lay_out_frame(left: float, right: float) -> void:
	var w: TextureRect = get_node(^"W")
	var left_fill: Control = get_node(^"LeftFill")
	var tail: TextureRect = get_node(^"Tail")
	var right_fill: Control = get_node(^"RightFill")
	var e: TextureRect = get_node(^"E")
	w.position.x = left
	var inner_left: float = left + w.size.x
	var tail_left: float = -floorf(tail.size.x / 2.0)
	left_fill.position.x = inner_left
	left_fill.size.x = tail_left - inner_left
	tail.position.x = tail_left
	var after_tail: float = tail_left + tail.size.x
	right_fill.position.x = after_tail
	right_fill.size.x = right - e.size.x - after_tail
	e.position.x = right - e.size.x


static func _width(line: UiText, font_size: int) -> float:
	return (
		line.font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if line.font != null else 0.0
	)
