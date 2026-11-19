## The quest helper (decomp/spec/ui-drawing.md "Quest helper"; UI/Quest.img/QuestAlarm): up to 5 quests with their
## item and mob requirements. 223 wide; expanded it is backgrndmax (25 tall), backgrndcenter every 16 px for the
## lines and backgrndbottom, Hc + 30 tall with Hc = Σ 16 · (lines + 2) − 16; collapsed or empty it is backgrndmin
## (20 tall). Title "Quest Helper (%d/5)" (Arial 11 black) at (5, 3), BtAuto (172, 4), Basic's BtMax / BtMin (194, 4),
## BtClose (207, 4). Each quest: its name (Arial 11 bold black, cut to 193 px) at (10, y) from y 23 with BtDelete at
## (208, y + 1), then its item lines (held / needed) and mob lines (killed / needed), "%d / %d " then the name cut to
## 198 − the count's width, 16 px apart, then a blank line. Counts aren't clamped; met lines look the same.
## - Adding: refused silently for an auto add with AUTO off, Maple Island quests off the island (unless done),
##   quests with no requirement, listed ones, auto adds of excluded ones, and at 5. Auto adds (any started or
##   progressed record of a quest that isn't completable, with an item or mob requirement) go at the end with their
##   add time; manual ones (the detail panel's helper button) go before the first auto-added one. Adding expands it.
## - Removing: a record that isn't started any more; BtDelete (excludes the quest from auto adds this session, with
##   SP 2819 in gray); an auto-added quest not done 10 minutes after its last record update (a click on its name
##   keeps it). The X clears the list and closes it.
## - BtMax on an empty list posts SP 2820; a double-click on a quest opens its detail.
## AUTO on shows BtAuto's normal (orange) art, off its disabled (gray) art while staying clickable (live screenshots,
## 2026-10-23). Assumed: it opens at its default spot ((1142, 50) at 1366 × 768, else
## (W − 224, H − 718)); nothing is saved across sessions; no hover tooltips yet (the full name, "Register").
class_name QuestHelper
extends MapleWindow

## The list changed (the quest window's checkboxes and the detail's helper button follow it).
signal changed
## The player double-clicked [param quest_id].
signal detail_requested(quest_id: int)
## A chat line to post: [param text] in log type [param type].
signal message_posted(text: String, type: int)

const ROOT: String = "QuestAlarm/"
const SCENE_NAME: String = "QuestHelper"
const BACKGROUND_MIN: NodePath = ^"BackgroundMin"
const BACKGROUND_MAX: NodePath = ^"BackgroundMax"
const CENTER: NodePath = ^"Center"
const BACKGROUND_BOTTOM: NodePath = ^"BackgroundBottom"
const TITLE_NODE: NodePath = ^"Title"
const BODY: NodePath = ^"Body"
const BT_AUTO: NodePath = ^"BtAuto"
const BT_MAX: NodePath = ^"BtMax"
const BT_MIN: NodePath = ^"BtMin"
const BT_CLOSE: NodePath = ^"BtClose"
const DELETES: NodePath = ^"Deletes"
const WIDTH: int = 223
const MAX_QUESTS: int = 5
const TOP_HEIGHT: int = 25
const MIN_HEIGHT: int = 20
const LINE: int = 16
const FIRST_LINE: int = 23
const TEXT_X: int = 10
const NAME_WIDTH: float = 193.0
const REQUIREMENT_RIGHT: float = 198.0
const DELETE_X: int = 208
const TITLE_AT := Vector2(5, 3)
const AUTO_AT := Vector2(172, 4)
const SIZE_AT := Vector2(194, 4)
const CLOSE_AT := Vector2(207, 4)
const FONT_SIZE: int = 11
const EXPIRE_MS: int = 600000
## The per-character save (the client's registry key g0_<world>_<character id %08X>; ui-drawing.md "Quest helper"):
## QuestAlarm_cnt and QuestAlarm_0.. (the ids in display order), QuestAlarm_autoregister, QuestAlarm_opened.
const SAVE_PATH: String = "user://quest_helper.cfg"
const SAVE_KEY: String = "g0_%d_%08X"
const MAPLE_ISLAND_AREA: int = 1
const VICTORIA_FIRST_MAP: int = 10000000
## StringPool 2540, 2819, 2820.
const TITLE: String = "Quest Helper (%d/5)"
const EXCLUDED: String = (
	"[%s] It has been excluded from the auto alarm and it will not be automatically registered until you re-log-on."
)
const EMPTY: String = "There are no quests in the quest helper."
## The default spots by screen size (else (W − 224, H − 718)).
const DEFAULT_SPOTS: Dictionary[Vector2i, Vector2i] = {
	Vector2i(1366, 768): Vector2i(1142, 50),
	Vector2i(1024, 768): Vector2i(800, 50),
	Vector2i(800, 600): Vector2i(600, 35),
}

## Where the per-character saves are kept ([constant SAVE_PATH]; tests point it elsewhere).
static var save_path: String = SAVE_PATH

var quests: ClientQuests
var layout: UiLayoutData
## AUTO (default on).
var auto: bool = true
## Whether the X hasn't closed it (QuestAlarm_opened).
var opened: bool = true
## The character's save section, set once per login by [method restore] (empty: nothing is saved).
var save_key: String = ""
var collapsed: bool = false
## The listed quests in order.
var listed: Array[int] = []
## Auto-added quests → their add time (engine ms); quests not in here are kept for good.
var added_ms: Dictionary[int, int] = { }
## Quests BtDelete excluded from auto adds this session.
var excluded: Dictionary[int, bool] = { }

## Double-clicks (CW's 500 ms, same quest).
var _clicks := DoubleClick.new()
var _bt_auto: TextureButton
var _auto_on_art: Texture2D
var _auto_off_art: Texture2D
var _bt_max: TextureButton
var _bt_min: TextureButton
var _deletes: Array[TextureButton] = []


static func create(client_quests: ClientQuests) -> QuestHelper:
	var helper := UiSceneBuilder.instantiate(SCENE_NAME) as QuestHelper
	if helper == null:
		helper = QuestHelper.new()
		helper.build_extras()
	helper.quests = client_quests
	helper.layout = Assets.ui_layout("Quest")
	return helper


## Adds the helper's nodes (saved with its scene): the three backgrounds, the strips' and quest lines' layers, the
## title, the four buttons and the delete buttons' layer.
func build_extras() -> void:
	var art: UiLayoutData = Assets.ui_layout("Quest")
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	for entry: Array in [[BACKGROUND_MIN, "backgrndmin"], [BACKGROUND_MAX, "backgrndmax"]]:
		_add(UiSceneBuilder.make_canvas(art, ROOT + entry[1]), entry[0])
	_add(_layer(), CENTER)
	_add(UiSceneBuilder.make_canvas(art, ROOT + "backgrndbottom"), BACKGROUND_BOTTOM)
	var title := UiText.new()
	title.font = Assets.ui_font(FONT_SIZE)
	title.font_size = FONT_SIZE
	title.color = Color.BLACK
	title.position = TITLE_AT
	_add(title, TITLE_NODE)
	_add(_layer(), BODY)
	for entry: Array in [
		[BT_AUTO, art, ROOT + "BtAuto", AUTO_AT],
		[BT_MAX, basic, "BtMax", SIZE_AT],
		[BT_MIN, basic, "BtMin", SIZE_AT],
		[BT_CLOSE, basic, "BtClose", CLOSE_AT],
	]:
		var button: TextureButton = UiSceneBuilder.make_state_button(entry[1], entry[2])
		button.position = entry[3]
		_add(button, entry[0])
	_add(_layer(), DELETES)


func _layer() -> Control:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return layer


func _add(node: Control, node_name: NodePath) -> void:
	node.name = String(node_name)
	add_child(node)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bt_auto = get_node(BT_AUTO)
	_auto_on_art = _bt_auto.texture_normal
	_auto_off_art = _bt_auto.texture_disabled
	_bt_auto.pressed.connect(
		func() -> void:
			auto = not auto
			_show_auto()
			save(),
	)
	_show_auto()
	_bt_max = get_node(BT_MAX)
	_bt_max.pressed.connect(_on_max)
	_bt_min = get_node(BT_MIN)
	_bt_min.pressed.connect(
		func() -> void:
			collapsed = true
			refresh()
			_save_collapsed(),
	)
	(get_node(BT_CLOSE) as TextureButton).pressed.connect(
		func() -> void:
			listed.clear()
			added_ms.clear()
			opened = false
			visible = false
			save(),
	)
	refresh()


## AUTO's look: the normal art while on, the disabled art while off.
func _show_auto() -> void:
	_bt_auto.texture_normal = _auto_on_art if auto else _auto_off_art


## Whether [param quest_id]'s quest-window checkbox is enabled: it has requirements and the helper has room or
## already lists it.
func is_checkable(quest_id: int) -> bool:
	var quest: QuestData = Assets.quest(quest_id)
	return (
		quest != null and not _get_requirements(quest).is_empty() and (listed.size() < MAX_QUESTS or quest_id in listed)
	)


## Whether [param quest_id] can be added now (the manual rules; the detail panel's button uses it).
func can_add(quest_id: int) -> bool:
	return _refusal(quest_id, false).is_empty()


## Adds [param quest_id] ([param automatic]: an auto add); false when refused (silently).
func add_quest(quest_id: int, automatic: bool) -> bool:
	if not _refusal(quest_id, automatic).is_empty():
		return false
	if automatic:
		listed.append(quest_id)
		added_ms[quest_id] = Time.get_ticks_msec()
	else:
		var at: int = listed.size()
		for index: int in listed.size():
			if added_ms.has(listed[index]):
				at = index
				break
		listed.insert(mini(at, MAX_QUESTS - 1), quest_id)
	collapsed = false
	opened = true
	visible = true
	refresh()
	save()
	_save_collapsed()
	return true


## Why [param quest_id] can't be added (empty when it can).
func _refusal(quest_id: int, automatic: bool) -> String:
	var quest: QuestData = Assets.quest(quest_id)
	if quest == null:
		return "no data"
	if automatic and not auto:
		return "auto off"
	var off_island: bool = quests.context.map_id >= VICTORIA_FIRST_MAP
	if (
		off_island and int(quest.info.get("area", 0)) == MAPLE_ISLAND_AREA
		and quests.records.get_state(quest_id) != QuestRecords.State.COMPLETED
	):
		return "maple island"
	if _get_requirements(quest).is_empty():
		return "no requirements"
	if quest_id in listed:
		return "listed"
	if automatic and excluded.has(quest_id):
		return "excluded"
	if listed.size() >= MAX_QUESTS:
		return "full"
	return ""


## A quest record changed: started or progressed quests that aren't completable are added (or their time
## refreshed); others leave.
func on_record(quest_id: int, state: QuestRecords.State) -> void:
	if state != QuestRecords.State.STARTED:
		_remove(quest_id)
		return
	var quest: QuestData = Assets.quest(quest_id)
	if quest == null or QuestChecks.check_complete(quest, quests.context, QuestChecks.ANY_NPC) == QuestChecks.OK:
		refresh()
		return
	if quest_id in listed:
		if added_ms.has(quest_id):
			added_ms[quest_id] = Time.get_ticks_msec()
		refresh()
	else:
		add_quest(quest_id, true)


## Takes [param quest_id] off the list (the quest window's checkbox).
func remove_quest(quest_id: int) -> void:
	_remove(quest_id)


## Drops auto-added quests that are 10 minutes old and not done.
func expire(now_ms: int) -> void:
	for quest_id: int in added_ms.keys():
		if now_ms - added_ms[quest_id] > EXPIRE_MS and not _is_done(Assets.quest(quest_id)):
			_remove(quest_id)


func _remove(quest_id: int) -> void:
	listed.erase(quest_id)
	added_ms.erase(quest_id)
	refresh()
	save()


## Loads world [param world_id] character [param character_id]'s saved list once per login (the first field): the
## saved ids become manual entries (no add times, so they never expire), with the AUTO and opened flags.
func restore(world_id: int, character_id: int) -> void:
	if not save_key.is_empty():
		return
	save_key = SAVE_KEY % [world_id, character_id]
	var config := ConfigFile.new()
	if config.load(save_path) != OK:
		return
	listed.clear()
	added_ms.clear()
	for index: int in int(config.get_value(save_key, "QuestAlarm_cnt", 0)):
		var quest_id: int = int(config.get_value(save_key, "QuestAlarm_%d" % index, 0))
		if quest_id > 0 and listed.size() < MAX_QUESTS:
			listed.append(quest_id)
	auto = int(config.get_value(save_key, "QuestAlarm_autoregister", 1)) != 0
	opened = int(config.get_value(save_key, "QuestAlarm_opened", 1)) != 0
	if not opened:
		visible = false
	if _bt_auto != null:
		_show_auto()
	refresh()


## Writes the list and flags (every change, and at logout with [param logging_out]: unfinished automatic entries are
## left out then, as the client drops them).
func save(logging_out: bool = false) -> void:
	if save_key.is_empty():
		return
	var kept: Array[int] = []
	for quest_id: int in listed:
		if not logging_out or not added_ms.has(quest_id) or _is_done(Assets.quest(quest_id)):
			kept.append(quest_id)
	var config := ConfigFile.new()
	config.load(save_path)
	if config.has_section(save_key):
		config.erase_section(save_key)
	config.set_value(save_key, "QuestAlarm_cnt", kept.size())
	for index: int in kept.size():
		config.set_value(save_key, "QuestAlarm_%d" % index, kept[index])
	config.set_value(save_key, "QuestAlarm_autoregister", int(auto))
	config.set_value(save_key, "QuestAlarm_opened", int(opened))
	config.save(save_path)


func _is_done(quest: QuestData) -> bool:
	for requirement: Array in _get_requirements(quest):
		if int(requirement[0]) < int(requirement[1]):
			return false
	return true


## [param quest]'s requirement lines: [count, needed, name] for its items, then its mobs.
func _get_requirements(quest: QuestData) -> Array:
	var lines: Array = []
	if quest == null:
		return lines
	var check: Dictionary = quest.complete_check
	for entry: Dictionary in QuestData.get_entries(check, "item"):
		var item_id: int = int(entry.get("id", 0))
		var need: int = int(entry.get("count", QuestChecks.CHECK_ITEM_DEFAULT_COUNT))
		if need <= 0:
			continue
		var item: ItemData = Assets.item(item_id)
		lines.append([int(quests.context.count_item.call(item_id)), need, item.item_name if item != null else ""])
	var mobs: Array[Dictionary] = QuestData.get_entries(check, "mob")
	var progress: String = quests.records.started.get(quest.id, "")
	for index: int in mobs.size():
		var need: int = int(mobs[index].get("count", 1))
		if need <= 0:
			continue
		var mob: MobData = Assets.mob(int(mobs[index].get("id", 0)))
		lines.append([QuestRecords.get_mob_count(progress, index), need, mob.mob_name if mob != null else ""])
	return lines


## Rebuilds the size, the buttons and the strips and texts.
func refresh() -> void:
	if not is_node_ready():
		return
	var shown: bool = not collapsed and not listed.is_empty()
	var height: int = MIN_HEIGHT
	if shown:
		height = _content_height() + 30
	size = Vector2(WIDTH, height)
	_bt_max.visible = not shown
	_bt_min.visible = shown
	for button: TextureButton in _deletes:
		button.queue_free()
	_deletes.clear()
	if shown:
		var y: int = FIRST_LINE
		for quest_id: int in listed:
			var delete: TextureButton = UiSceneBuilder.make_state_button(layout, ROOT + "BtDelete")
			delete.position = Vector2(DELETE_X, y + 1)
			delete.pressed.connect(_on_delete.bind(quest_id))
			get_node(DELETES).add_child(delete)
			_deletes.append(delete)
			y += LINE * (_get_requirements(Assets.quest(quest_id)).size() + 2)
	_place_backgrounds(shown)
	(get_node(TITLE_NODE) as UiText).text = TITLE % listed.size()
	_place_first_time()
	for layer: NodePath in [CENTER, BODY]:
		(get_node(layer) as Control).size = size
	_add_center()
	_add_body()
	changed.emit()


## Collapsed or empty: backgrndmin; else backgrndmax, the strips and backgrndbottom below them.
func _place_backgrounds(shown: bool) -> void:
	(get_node(BACKGROUND_MIN) as Control).visible = not shown
	for piece: NodePath in [BACKGROUND_MAX, CENTER, BACKGROUND_BOTTOM]:
		(get_node(piece) as Control).visible = shown
	@warning_ignore("integer_division")
	var rows: int = _content_height() / LINE
	(get_node(BACKGROUND_BOTTOM) as Control).position = Vector2(0, TOP_HEIGHT + LINE * rows)


func _content_height() -> int:
	var total: int = 0
	for quest_id: int in listed:
		total += LINE * (_get_requirements(Assets.quest(quest_id)).size() + 2)
	return total - LINE


func _place_first_time() -> void:
	var parent := get_parent() as Control
	if placed or parent == null or parent.size == Vector2.ZERO:
		return
	placed = true
	var screen := Vector2i(parent.size)
	position = Vector2(DEFAULT_SPOTS.get(screen, Vector2i(screen.x - 224, screen.y - 718)))


func _on_max() -> void:
	if listed.is_empty():
		message_posted.emit(EMPTY, ChatType.SYSTEM)
		return
	collapsed = false
	refresh()
	_save_collapsed()


## The collapsed state (uiOpt13).
func get_saved_option() -> Variant:
	return int(collapsed)


## Takes the saved collapsed state [param value] (none saved: collapsed).
func apply_saved_option(value: Variant) -> void:
	var saved_collapsed: bool = int(value if value != null else 1) != 0
	if saved_collapsed != collapsed:
		collapsed = saved_collapsed
		refresh()


## Saves the collapsed state as window 13's option (uiOpt13: per machine, ui.md 10).
func _save_collapsed() -> void:
	if get_parent() != null:
		WindowPlacement.save_option(
			WindowPlacement.Id.QUEST_HELPER,
			get_saved_option(),
			WindowPlacement.get_screen(self),
		)


func _on_delete(quest_id: int) -> void:
	var quest: QuestData = Assets.quest(quest_id)
	excluded[quest_id] = true
	_remove(quest_id)
	message_posted.emit(EXCLUDED % (quest.quest_name if quest != null else ""), ChatType.GRAY)


## The strips under the quest lines, one per 16-px line (made again on each refresh).
func _add_center() -> void:
	var strips: Control = get_node(CENTER)
	UiNodeCanvas.clear(strips)
	if layout == null:
		return
	@warning_ignore("integer_division")
	var rows: int = _content_height() / LINE
	# The client copies pieces onto its window canvas (no blending), so the 18-px strips spaced 16 px apart don't
	# stack their alpha where they overlap: each draws only its 16 px here.
	var center: SpriteData = layout.get_canvas(ROOT + "backgrndcenter")
	for row: int in rows:
		if center != null:
			UiNodeCanvas.region(
				strips,
				center.texture,
				Rect2(0, TOP_HEIGHT + LINE * row, WIDTH, LINE),
				Rect2(0, 0, WIDTH, LINE),
			)


## The listed quests: each name, then its item and mob lines (made again on each refresh).
func _add_body() -> void:
	UiNodeCanvas.clear(get_node(BODY))
	if layout == null or size.y <= MIN_HEIGHT:
		return
	var font: Font = Assets.ui_font(FONT_SIZE)
	# The name is antialiased, the requirement lines aren't (live, 2026-11-19).
	var bold: Font = Assets.ui_font(FONT_SIZE, true, "arial", true)
	var y: int = FIRST_LINE
	for quest_id: int in listed:
		var quest: QuestData = Assets.quest(quest_id)
		_add_text(bold, TextFormat.cut_to_width(quest.quest_name, bold, FONT_SIZE, NAME_WIDTH), Vector2(TEXT_X, y))
		var line_y: int = y + LINE
		for requirement: Array in _get_requirements(quest):
			var count: String = "%d / %d " % [requirement[0], requirement[1]]
			var count_width: float = font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			_add_text(font, count, Vector2(TEXT_X, line_y))
			_add_text(
				font,
				TextFormat.cut_to_width(str(requirement[2]), font, FONT_SIZE, REQUIREMENT_RIGHT - count_width),
				Vector2(TEXT_X + count_width, line_y),
			)
			line_y += LINE
		y = line_y + LINE


func _add_text(font: Font, text: String, at: Vector2) -> void:
	if font != null:
		UiNodeCanvas.text(
			get_node(BODY),
			font,
			at + Vector2(0, font.get_ascent(FONT_SIZE)),
			text,
			FONT_SIZE,
			Color.BLACK,
		)


## The quest whose lines are under local y [param y], or 0.
func _quest_at(y: float) -> int:
	if size.y <= MIN_HEIGHT:
		return 0
	var top: int = FIRST_LINE
	for quest_id: int in listed:
		var rows: int = _get_requirements(Assets.quest(quest_id)).size() + 1
		if y >= top and y < top + LINE * rows:
			return quest_id
		top += LINE * (rows + 1)
	return 0


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if drag_to(motion):
		accept_event()
		return
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if not click.pressed:
		end_drag()
		return
	if click.position.y < (MIN_HEIGHT if size.y <= MIN_HEIGHT else TOP_HEIGHT):
		start_drag(click.position)
		return
	var quest_id: int = _quest_at(click.position.y)
	if quest_id == 0:
		return
	# A click keeps an auto-added quest for good; a double-click opens its detail.
	added_ms.erase(quest_id)
	if _clicks.press(quest_id, Time.get_ticks_msec()):
		detail_requested.emit(quest_id)
