## The house mailbox's balloon (decomp/spec/housing.md 7; UI/Housing.img/PostBox): the "w" / "d" (stretched) / "c"
## (the tail, centered) / "d" / "e" frame 36 px tall with its tail pointing down at the mailbox, the owner's citizenship
## badge on the left, the home name (Arial 12 white) over the owner's name (Arial 11 #40ACF4) 4 px apart, then the like
## button with the heart and the like count (Arial 11 white, 3 px after the heart) under it; 5 px padding, 8 px between
## the names and the like column. The like button sends a like (500 ms apart).
class_name PostBoxBalloon
extends Node2D

signal like_pressed

const UI_NAME: String = "Housing"
const ROOT: String = "PostBox/"
const NAME_COLOR := Color8(0x40, 0xAC, 0xF4)
const HEIGHT: float = 36.0
const TAIL: float = 5.0
const BADGE_SIZE: float = 28.0
const LIKE_GAP_MS: int = 500

var house: Dictionary = {}
var _button: TextureButton
var _width: float = 0.0
var _last_like_ms: int = -LIKE_GAP_MS


static func create(shown: Dictionary) -> PostBoxBalloon:
	var balloon := PostBoxBalloon.new()
	balloon.house = shown
	return balloon


func _ready() -> void:
	z_index = 20
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	_button = UiSceneBuilder.make_button(layout, ROOT + "button:like")
	_button.pressed.connect(func() -> void:
		var now: int = Time.get_ticks_msec()
		if now - _last_like_ms >= LIKE_GAP_MS:
			_last_like_ms = now
			like_pressed.emit())
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	holder.add_child(_button)
	_layout_balloon(layout)


func _layout_balloon(layout: UiLayoutData) -> void:
	var big: Font = Assets.ui_font(12)
	var small: Font = Assets.ui_font(11)
	var pad: float = float(Vector2(layout.get_vector(ROOT + "OffsetLT")).x)
	var names_width: float = maxf(big.get_string_size(str(house.get("home_name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x,
			small.get_string_size(str(house.get("resident_name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x)
	var like_text: String = str(int(house.get("likes", 0)))
	var heart: SpriteData = layout.get_canvas(ROOT + "icon_like")
	var heart_width: float = float(heart.texture.get_width()) if heart != null else 11.0
	var like_width: float = maxf(20.0, heart_width + 3.0
			+ small.get_string_size(like_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x)
	_width = pad + BADGE_SIZE + pad + names_width + float(layout.get_value(ROOT + "midSpacing", 8)) + like_width + pad
	_button.position = Vector2(_width / 2.0 - pad - like_width, -HEIGHT - TAIL + pad)
	queue_redraw()


func _draw() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var w: SpriteData = layout.get_canvas(ROOT + "w")
	var d: SpriteData = layout.get_canvas(ROOT + "d")
	var c: SpriteData = layout.get_canvas(ROOT + "c")
	var e: SpriteData = layout.get_canvas(ROOT + "e")
	if w == null or d == null or c == null or e == null:
		return
	var top: float = -HEIGHT - TAIL
	var left: float = -floorf(_width / 2.0)
	var right: float = left + _width
	draw_texture(w.texture, Vector2(left, top))
	var inner_left: float = left + w.texture.get_width()
	var tail_left: float = -floorf(c.texture.get_width() / 2.0)
	draw_texture_rect(d.texture, Rect2(inner_left, top, tail_left - inner_left, HEIGHT), true)
	draw_texture(c.texture, Vector2(tail_left, top))
	var after_tail: float = tail_left + c.texture.get_width()
	draw_texture_rect(d.texture, Rect2(after_tail, top, right - e.texture.get_width() - after_tail, HEIGHT), true)
	draw_texture(e.texture, Vector2(right - e.texture.get_width(), top))
	var pad: float = float(Vector2(layout.get_vector(ROOT + "OffsetLT")).x)
	var grade: int = int(house.get("badge", house.get("grade", 0)))
	var badges: UiLayoutData = Assets.ui_layout("Citizenship")
	var badge: SpriteData = badges.get_canvas("badge/%d" % maxi(grade - 1, 0)) if badges != null else null
	if badge != null:
		draw_texture(badge.texture, Vector2(left + pad, top + floorf((HEIGHT - badge.texture.get_height()) / 2.0)))
	var big: Font = Assets.ui_font(12)
	var small: Font = Assets.ui_font(11)
	var names_x: float = left + pad + BADGE_SIZE + pad
	var name_top: float = top + pad
	draw_string(big, Vector2(names_x, name_top + big.get_ascent(12)), str(house.get("home_name", "")),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	var second: float = name_top + 12 + float(layout.get_value(ROOT + "nameOffset", 4))
	draw_string(small, Vector2(names_x, second + small.get_ascent(11)), str(house.get("resident_name", "")),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, NAME_COLOR)
	var heart: SpriteData = layout.get_canvas(ROOT + "icon_like")
	if heart != null:
		var heart_at := Vector2(_button.position.x, second + 1)
		draw_texture(heart.texture, heart_at)
		draw_string(small, Vector2(heart_at.x + heart.texture.get_width() + float(layout.get_value(ROOT +
				"heartIconTextGap", 3)), second + small.get_ascent(11)), str(int(house.get("likes", 0))),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
