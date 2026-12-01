## The character select step (decomp/spec/login-screens.md "Character select"; UI/Login.img/CharSelect): up to three
## characters standing on the stage (a GM account's longer list is paged three at a time: the mouse wheel, or Left /
## Right past the page's edge, flips the page; a clone addition), their name tags, the select effects and stat board of the selected one, the
## Select / New / Delete signposts and, under a character waiting to be deleted, its countdown box. Its scene
## (res://ui/<client>/LoginCharSelect.tscn, made by [method build_extras]) holds the fixed parts.
class_name CharSelectWindow
extends Control

## Enter the game with the selected character.
signal select_pressed(character_id: int)
## Open character creation (the host checks for a free slot).
signal new_pressed
## Delete steps for [param character_id]: reserve, cancel the reservation, or delete after the wait.
signal delete_reserve_pressed(character_id: int)
signal delete_cancel_pressed(character_id: int)
signal delete_pressed(character_id: int)
## Esc: back to the server select.
signal back_pressed

const UI_NAME: String = "LoginCharSelect"
const ART: String = "CharSelect/"
const SELECT: NodePath = ^"Select"
const NEW: NodePath = ^"New"
const DELETE: NodePath = ^"Delete"
const EFFECT0: NodePath = ^"SelectEffect0"
const EFFECT1: NodePath = ^"SelectEffect1"
const WINDOW_SIZE := Vector2(800, 600)
## Characters per page (the stage's character points).
const SLOTS: int = 3
const TAG_SIZE: int = 12
const TAG_COLOR := Color(0xAAAAAAFF)
const TAG_SELECTED_COLOR := Color.WHITE
const TAG_TEXT_TOP: int = 2
const BOARD_SIZE: int = 12
const BOARD_COLOR := Color.BLACK
const BOARD_FADE_MS: float = 120.0
const JOB_WIDTH: int = 92
const JOB_TIP_RECT := Rect2(75, 36, 95, 20)
const BOARD_TEXTS: Array[String] = ["job", "level", "str", "dex", "int", "luk"]
const COUNTDOWN_SIZE: int = 11
const COUNTDOWN_COLOR := Color(0xF5F6F7FF)
## The deletion wait: 24 h above level 10, else 5 min (characters.md "Deletion" 2).
const DELETE_WAIT_HIGH_S: int = 24 * 60 * 60
const DELETE_WAIT_LOW_S: int = 5 * 60
const DELETE_WAIT_LEVEL: int = 10
const DEAD_ACTION: StringName = &"dead"

var _art: UiLayoutData
## Every character in the list, and the shown page's ones (what the slot indexes count in).
var _all: Array = []
var _entries: Array = []
var _page: int = 0
## The account's character slots (from the server's list): more than [constant SLOTS] for a GM account.
var slots: int = SLOTS
var _last_selected: int = 0
## The server's clock minus this one (seconds), from the character list: the countdowns use server time.
var server_offset_s: int = 0
var _selected: int = -1
var _avatars: Array[Avatar] = []
var _tags: Array[Control] = []
var _countdowns: Dictionary[int, Control] = { }
var _effect0: UiAnimation
var _effect1: UiAnimation
var _board: Control
var _select: TextureButton
var _new: TextureButton
var _delete: TextureButton
## Input is ignored while the step's camera moves.
var locked: bool = false


static func create() -> CharSelectWindow:
	var window := UiSceneBuilder.instantiate(UI_NAME) as CharSelectWindow
	if window == null:
		window = CharSelectWindow.new()
		window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the three signposts and the two select effects. The characters,
## tags, stat board and countdowns come from the server's list.
func build_extras() -> void:
	_art = LoginArt.layout()
	size = WINDOW_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for entry: Array in [[SELECT, "button:select"], [NEW, "button:new"], [DELETE, "button:delete"]]:
		var button: TextureButton = LoginArt.widget_button(_art, ART + entry[1])
		button.name = String(entry[0])
		add_child(button)
	var effect0: UiAnimation = LoginArt.animation(_art, ART + "animation:selectEffect0", Vector2.ZERO)
	var effect1: UiAnimation = LoginArt.animation(_art, ART + "animation:selectEffect1", Vector2.ZERO, false)
	effect0.name = String(EFFECT0)
	effect1.name = String(EFFECT1)
	for effect: UiAnimation in [effect0, effect1]:
		effect.visible = false
		add_child(effect)


func _ready() -> void:
	_art = LoginArt.layout()
	_select = get_node(SELECT)
	_new = get_node(NEW)
	_delete = get_node(DELETE)
	_effect0 = get_node(EFFECT0)
	_effect1 = get_node(EFFECT1)
	_select.pressed.connect(_on_select)
	_new.pressed.connect(
		func() -> void:
			if not locked:
				new_pressed.emit(),
	)
	_delete.pressed.connect(_on_delete)
	set_characters(_all, _last_selected)


## Shows [param entries] (the server's list entries, display order) and preselects [param last_selected] (the
## first character when it isn't listed), on its page.
func set_characters(entries: Array, last_selected: int) -> void:
	_all = entries
	_last_selected = last_selected
	var preselect: int = maxi(
		entries.find_custom(
			func(entry: Dictionary) -> bool:
				return int(entry["id"]) == last_selected,
		),
		0,
	)
	@warning_ignore("integer_division")
	var page: int = preselect / SLOTS
	# Before the scene's nodes are ready the list waits for [method _ready].
	if not is_node_ready():
		_page = page
		return
	# A negative last_selected preselects nothing.
	_show_page(page, preselect - page * SLOTS if not entries.is_empty() and last_selected >= 0 else -1, false)


## The last page with characters.
func _get_last_page() -> int:
	@warning_ignore("integer_division")
	return maxi(_all.size() - 1, 0) / SLOTS


## Lays page [param page] out and selects its slot [param slot] (−1: none).
func _show_page(page: int, slot: int, with_sound: bool) -> void:
	_select_slot(-1, false)
	_page = page
	_entries = _all.slice(page * SLOTS, page * SLOTS + SLOTS)
	for node: Node in _avatars + _tags:
		if node != null:
			node.queue_free()
	_avatars.clear()
	_tags.clear()
	for box: Control in _countdowns.values():
		box.queue_free()
	_countdowns.clear()
	for index: int in _entries.size():
		var entry: Dictionary = _entries[index]
		var avatar: Avatar = LoginArt.avatar(entry["look"])
		avatar.position = _slot(index)
		add_child(avatar)
		_avatars.append(avatar)
		_tags.append(null)
		if int(entry.get("reserved_at", 0)) != 0:
			avatar.show_action(DEAD_ACTION, false)
			_add_countdown(index)
	_selected = -1
	_select_slot(slot if slot < _entries.size() else -1, with_sound)
	_refresh_tags()
	_refresh_buttons()


## Whether there is a free slot for a new character.
func has_free_slot() -> bool:
	return _all.size() < slots


## Updates the deletion state of [param character_id] ([param reserved_at]: 0 when canceled).
func set_reserved(character_id: int, reserved_at: int) -> void:
	for entry: Dictionary in _all:
		if int(entry["id"]) == character_id:
			entry["reserved_at"] = reserved_at
	for index: int in _entries.size():
		var entry: Dictionary = _entries[index]
		if int(entry["id"]) != character_id:
			continue
		entry["reserved_at"] = reserved_at
		if _countdowns.has(index):
			_countdowns[index].queue_free()
			_countdowns.erase(index)
		if reserved_at != 0:
			_avatars[index].show_action(DEAD_ACTION, false)
			_add_countdown(index)
			if index == _selected:
				_select_slot(-1, false)
		else:
			_avatars[index].show_action(_avatars[index].stand_action, false)
	_refresh_tags()
	_refresh_buttons()


func _process(delta: float) -> void:
	for avatar: Avatar in _avatars:
		avatar.advance(delta * 1000.0)
	var now: int = int(Time.get_unix_time_from_system()) + server_offset_s
	for index: int in _countdowns:
		var entry: Dictionary = _entries[index]
		var wait: int = DELETE_WAIT_HIGH_S if int(entry["level"]) > DELETE_WAIT_LEVEL else DELETE_WAIT_LOW_S
		var left: int = maxi(int(entry["reserved_at"]) + wait - now, 0)
		var box: Control = _countdowns[index]
		var label: UiText = box.get_node(^"Time")
		@warning_ignore("integer_division")
		label.text = "%02d:%02d:%02d" % [left / 3600, left / 60 % 60, left % 60]
		LoginArt.center_text(label, float(_art.get_vector(ART + "DeleteCheck/vector:timeRemain").x), label.position.y)
		(box.get_node(^"Delete") as TextureButton).disabled = left > 0
	if _board != null and _board.has_meta(&"fade_ms"):
		var fade: float = float(_board.get_meta(&"fade_ms")) + delta * 1000.0
		_board.set_meta(&"fade_ms", fade)
		(_board.get_node(^"Panel") as Control).modulate.a = minf(fade / BOARD_FADE_MS, 1.0)


## A clipped job name shows in full in a tooltip over (75, 36)–(170, 56) of the board (login-screens.md Character
## select 5).
func _add_job_tip(panel: Control, job: String, label: UiText) -> void:
	if label.font == null or label.font.get_string_size(job, HORIZONTAL_ALIGNMENT_LEFT, -1, BOARD_SIZE).x <= JOB_WIDTH:
		return
	var area := Control.new()
	area.name = "JobTip"
	area.position = JOB_TIP_RECT.position
	area.size = JOB_TIP_RECT.size
	area.mouse_filter = Control.MOUSE_FILTER_PASS
	var tip := TextToolTip.new()
	tip.name = "ToolTip"
	area.mouse_entered.connect(
		func() -> void:
			tip.show_text(job, area.get_global_mouse_position()),
	)
	area.mouse_exited.connect(
		func() -> void:
			tip.visible = false,
	)
	panel.add_child(area)
	add_child(tip)


func _input(event: InputEvent) -> void:
	if locked or not is_visible_in_tree() or LoginNotice.open_count > 0:
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_flip(1 if click.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		get_viewport().set_input_as_handled()
		return
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = get_global_transform_with_canvas().affine_inverse() * click.position
		var slot: int = _slot_at(at)
		if slot >= 0:
			if click.double_click and slot == _selected:
				_on_select()
			elif slot != _selected and int(_entries[slot].get("reserved_at", 0)) == 0:
				_select_slot(slot, true)
			get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_on_select()
		KEY_ESCAPE:
			back_pressed.emit()
		KEY_LEFT:
			_step(-1)
		KEY_RIGHT:
			_step(1)
		_:
			return
	get_viewport().set_input_as_handled()


func _slot(index: int) -> Vector2:
	return Vector2(_art.get_vector(ART + "vector:character%d" % index))


## The slot whose hit box ((−40, −150)–(40, 50) around its point) holds [param at], or −1.
func _slot_at(at: Vector2) -> int:
	var top_left := Vector2(_art.get_vector(ART + "vector:characterLT", Vector2i(-40, -150)))
	var bottom_right := Vector2(_art.get_vector(ART + "vector:characterRB", Vector2i(40, 50)))
	for index: int in mini(_entries.size(), SLOTS):
		if Rect2(_slot(index) + top_left, bottom_right - top_left).has_point(at):
			return index
	return -1


## Left / Right: the next non-empty slot that isn't waiting for deletion; past the page's edge, the adjacent page.
func _step(direction: int) -> void:
	var index: int = _selected + direction
	while index >= 0 and index < _entries.size():
		if int(_entries[index].get("reserved_at", 0)) == 0:
			_select_slot(index, true)
			return
		index += direction
	_flip(direction)


## Shows the page after ([param direction] 1) or before (−1) this one, if there is one, selecting its first
## character (not waiting for deletion) from the side it was entered from.
func _flip(direction: int) -> void:
	var page: int = _page + direction
	if page < 0 or page > _get_last_page():
		return
	var shown: Array = _all.slice(page * SLOTS, page * SLOTS + SLOTS)
	var slot: int = -1
	var order: Array = range(shown.size()) if direction > 0 else range(shown.size() - 1, -1, -1)
	for index: int in order:
		if int(shown[index].get("reserved_at", 0)) == 0:
			slot = index
			break
	_show_page(page, slot, true)


func _select_slot(index: int, with_sound: bool) -> void:
	if index == _selected:
		return
	if index >= 0 and int(_entries[index].get("reserved_at", 0)) != 0:
		index = -1
	if _selected >= 0 and _selected < _avatars.size() and int(_entries[_selected].get("reserved_at", 0)) == 0:
		_avatars[_selected].show_action(_avatars[_selected].stand_action, false)
	var closing: UiAnimation = _close_board()
	_selected = index
	_effect0.visible = false
	_effect1.visible = false
	if index >= 0:
		if with_sound:
			Sfx.play(self, "UI/CharSelect")
		_avatars[index].show_action(_avatars[index].walk_action, false)
		# The new select effects wait for the old stat board's close (login-screens.md Character select 5).
		if closing != null:
			closing.finished.connect(
				func() -> void:
					if _selected == index:
						_start_effects(index),
				CONNECT_ONE_SHOT,
			)
		else:
			_start_effects(index)
		_open_board(_entries[index], _slot(index))
	_refresh_tags()
	_refresh_buttons()


## Where select effect [param effect] sits for slot [param index]: its first frame's top-left at the slot + the offset
## [param vector] names; the later frames' origins move it from there (the sparkles rise; live 2026-10-24 screenshot).
func _effect_anchor(index: int, effect: UiAnimation, vector: String) -> Vector2:
	var first: Vector2 = (
		Vector2(effect.animation.frames[0].origin) if not effect.animation.frames.is_empty() else Vector2.ZERO
	)
	return _slot(index) + Vector2(_art.get_vector(ART + vector)) + first


## The stat board above the selected character: the open roll, then the panel with its texts fading in.
func _open_board(entry: Dictionary, slot: Vector2) -> void:
	_board = Control.new()
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.position = slot + Vector2(_art.get_vector(ART + "Statboard/vector:statboard_offset"))
	add_child(_board)
	var roll: UiAnimation = LoginArt.animation(_art, ART + "Statboard/open", Vector2.ZERO, false)
	roll.keep_last = true
	_board.add_child(roll)
	roll.play_once()
	Sfx.play(self, "UI/RollDown")
	var panel := Control.new()
	panel.name = "Panel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.modulate.a = 0.0
	_board.add_child(panel)
	var info: TextureRect = LoginArt.canvas(_art, ART + "Statboard/canvas:charInfo", Vector2.ZERO)
	if info != null:
		panel.add_child(info)
	var stats: Dictionary = entry.get("stats", { })
	var values: Dictionary = {
		"job": CharacterStats.JOB_NAMES.get(int(entry.get("job", 0)), ""),
		"level": str(entry.get("level", 1)),
		"str": str(stats.get("strength", 4)),
		"dex": str(stats.get("dexterity", 4)),
		"int": str(stats.get("intelligence", 4)),
		"luk": str(stats.get("luck", 4)),
	}
	for key: String in BOARD_TEXTS:
		var label: UiText = LoginArt.text(values[key], BOARD_SIZE, false, BOARD_COLOR)
		if key == "job":
			label.max_width = JOB_WIDTH
		var at := Vector2(_art.get_vector(ART + "Statboard/vector:statboard_" + key))
		LoginArt.center_text(label, at.x, at.y)
		if key == "job":
			label.position.x = maxf(label.position.x, at.x - JOB_WIDTH / 2.0)
			_add_job_tip(panel, str(values[key]), label)
		panel.add_child(label)
	roll.finished.connect(
		func() -> void:
			if is_instance_valid(_board) and panel.get_parent() == _board:
				_board.set_meta(&"fade_ms", 0.0),
	)


## Rolls the stat board up; returns its closing animation (null with no board).
func _close_board() -> UiAnimation:
	if _board == null:
		return null
	var old: Control = _board
	_board = null
	for child: Node in old.get_children():
		child.queue_free()
	var roll: UiAnimation = LoginArt.animation(_art, ART + "Statboard/close", Vector2.ZERO, false)
	old.add_child(roll)
	roll.play_once()
	roll.finished.connect(old.queue_free)
	Sfx.play(self, "UI/RollUp")
	return roll


## The select effects for slot [param index]: selectEffect0 looping behind the character, selectEffect1 once.
func _start_effects(index: int) -> void:
	_effect0.visible = true
	_effect0.position = _effect_anchor(index, _effect0, "vector:offsetSelectEffect0")
	_effect0.restart()
	_effect1.position = _effect_anchor(index, _effect1, "vector:offsetSelectEffect1")
	_effect1.play_once()


## The name tags: three pieces around the name, white on the selected character.
func _refresh_tags() -> void:
	for tag: Control in _tags:
		if tag != null:
			tag.queue_free()
	for index: int in _avatars.size():
		var selected: bool = index == _selected
		var style: String = ART + "NameTag/%s/" % ("selected" if selected else "normal")
		var tag := Control.new()
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label: UiText = LoginArt.text(
			str(_entries[index]["name"]),
			TAG_SIZE,
			false,
			TAG_SELECTED_COLOR if selected else TAG_COLOR,
		)
		var text_width: float = ceilf(LoginArt.text_width(label, label.text))
		var left: TextureRect = LoginArt.canvas(_art, style + "left", Vector2.ZERO)
		var middle: TiledTextureRect = UiSceneBuilder.make_tiled_canvas(_art, style + "mid")
		var right: TextureRect = LoginArt.canvas(_art, style + "right", Vector2.ZERO)
		middle.position.x = left.size.x
		middle.size.x = text_width
		right.position.x = left.size.x + text_width
		for piece: Control in [left, middle, right]:
			tag.add_child(piece)
		label.position = Vector2(left.size.x, TAG_TEXT_TOP)
		tag.add_child(label)
		var width: float = left.size.x + text_width + right.size.x
		tag.position = _slot(index) + Vector2(_art.get_vector(ART + "NameTag/vector:nametag_offset")) - Vector2(
			floorf(width / 2.0),
			0.0,
		)
		add_child(tag)
		_tags[index] = tag


func _refresh_buttons() -> void:
	var usable: bool = _selected >= 0 and int(_entries[_selected].get("reserved_at", 0)) == 0
	_select.disabled = not usable
	_delete.disabled = not usable


## The countdown box under a character waiting to be deleted.
func _add_countdown(index: int) -> void:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = _slot(index) + Vector2(_art.get_vector(ART + "vector:deleteCheck_offset"))
	var background: TextureRect = LoginArt.canvas(_art, ART + "DeleteCheck/backgrnd", Vector2.ZERO)
	if background != null:
		box.add_child(background)
	var label: UiText = LoginArt.text("", COUNTDOWN_SIZE, false, COUNTDOWN_COLOR)
	label.name = "Time"
	label.position.y = _art.get_vector(ART + "DeleteCheck/vector:timeRemain").y
	box.add_child(label)
	var character_id: int = int(_entries[index]["id"])
	var delete: TextureButton = LoginArt.widget_button(_art, ART + "DeleteCheck/button:delete")
	delete.name = "Delete"
	delete.disabled = true
	delete.pressed.connect(
		func() -> void:
			delete_pressed.emit(character_id),
	)
	box.add_child(delete)
	var cancel: TextureButton = LoginArt.widget_button(_art, ART + "DeleteCheck/button:cancel")
	cancel.pressed.connect(
		func() -> void:
			delete_cancel_pressed.emit(character_id),
	)
	box.add_child(cancel)
	add_child(box)
	_countdowns[index] = box


func _on_select() -> void:
	if locked or _selected < 0 or int(_entries[_selected].get("reserved_at", 0)) != 0:
		return
	select_pressed.emit(int(_entries[_selected]["id"]))


func _on_delete() -> void:
	if locked or _selected < 0:
		return
	delete_reserve_pressed.emit(int(_entries[_selected]["id"]))
