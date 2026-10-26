## What follows the cursor over the HUD: the skill (or a binding picked up off the quick slot) carried toward a key,
## drawn at 50 % alpha at the cursor (the inventory draws its held item itself), and an item megaphone link's
## tooltip. They update on input (the mouse moving, a press or a key that may start or end a carry) and when the
## status bar shows or hides, not every frame.
class_name CursorFollowers
extends Node

## An item megaphone link's tooltip closes once the mouse is this far from the press.
const LINK_TIP_CLOSE_DISTANCE: float = 20.0

## The skill carried toward a key (KeyDrag).
var carried_icon := KeySlot.new()
## The character's items and stats the link tooltip compares with (set by the field).
var inventory_view: Dictionary = { }
var character_stats: CharacterStats
## An item megaphone link's tooltip(s), what they show, and where the press was.
var _link_tips: Array[ItemToolTip] = []
var _link_tips_key: String = ""
var _link_pressed_at := Vector2.ZERO
## The HUD (its status bar), its root (the cursor's position) and the Popups layer.
var _hud: Hud
var _root: Control
var _popups: Control
var _refresh_queued: bool = false


func _init(hud: Hud, root: Control, popups: Control) -> void:
	name = "CursorFollowers"
	_hud = hud
	_root = root
	_popups = popups


## Adds the carried icon to the Popups layer (when the HUD is ready).
func add_icon() -> void:
	carried_icon.name = "CarriedIcon"
	carried_icon.modulate.a = 0.5
	carried_icon.visible = false
	_popups.add_child(carried_icon)


## The linked item of a pressed item megaphone row (social.md "Item megaphone details" 3): its tooltip (the equip
## comparison when another item is worn there) at the cursor + (0, 20); it closes once the mouse moves 20 px from
## the press, on a right press, or when the chat log hides.
func show_item_link(link: Dictionary) -> void:
	_link_tips_key = ItemToolTip.update_hover(_popups, _link_tips, _link_tips_key, "", [], { }, null, false)
	var entry: Array = [int(link.get("item_id", 0)), 1, link.get("data", { })]
	_link_tips_key = ItemToolTip.update_hover(
		_popups,
		_link_tips,
		_link_tips_key,
		str(link),
		entry,
		inventory_view,
		character_stats,
		true,
	)
	_link_pressed_at = _root.get_local_mouse_position()


func hide_item_link() -> void:
	if not _link_tips.is_empty():
		_link_tips_key = ItemToolTip.update_hover(_popups, _link_tips, _link_tips_key, "", [], { }, null, false)


## Follows the cursor and the carry after this input has been handled (once a frame at most).
func queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_refresh.call_deferred()


func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
		hide_item_link()
	queue_refresh()


func _refresh() -> void:
	_refresh_queued = false
	if not _link_tips.is_empty():
		var chat_shown: bool = _hud.status_bar != null and _hud.status_bar.is_visible_in_tree()
		if not chat_shown or _root.get_local_mouse_position().distance_to(_link_pressed_at) >= LINK_TIP_CLOSE_DISTANCE:
			hide_item_link()
	var carrying_skill: bool = (
		KeyDrag.is_carrying() and (int(KeyDrag.binding[0]) == KeyMapData.Type.SKILL or KeyDrag.from_key)
	)
	carried_icon.visible = carrying_skill
	if carrying_skill:
		carried_icon.binding = KeyDrag.binding
		carried_icon.position = _root.get_local_mouse_position() - KeySlot.SIZE / 2.0
