## The admin dev tools window (Ctrl+Shift+D in the game; [DevToolsClient]), on its scene
## (res://ui/<client>/DevTools.tscn, made
## by [method build_extras]): a draggable panel of plain Godot controls with one tab per group. The window only
## reports what the admin changes ([signal settings_changed] for the server's switches, the other signals for the
## client's own views); [DevToolsClient] sends and applies them.
class_name DevToolsWindow
extends Control

## The server switches ([DevSettings]) changed: name → value.
signal settings_changed(values: Dictionary)
signal debug_info_toggled(on: bool)
signal hitboxes_toggled(on: bool)
signal zoom_changed(zoom: float)
signal warp_requested(map_id: int)
signal map_viewer_requested
signal talk_requested(npc_id: int)
signal spawn_requested(mob_id: int, count: int)
signal item_requested(item_id: int, count: int, best: bool, drop: bool)
signal pickup_toggled(on: bool)
signal vacuum_toggled(on: bool)
## A mouse button was put on the pickup's grab or the vacuum's toggle ([constant MOUSE_BUTTON_NONE]: unbound).
signal grab_button_changed(button: int)
signal vacuum_button_changed(button: int)
## The Character tab: base stats (name → value), the look, a buff, a quest, the slots, the pet; and a refill of
## the fields from the character.
signal stats_requested(values: Dictionary)
signal look_requested(skin: int, face: int, hair: int)
signal buff_requested(skill_id: int, level: int)
signal quest_requested(quest_id: int, state: int, value: String)
signal slots_requested(slots: Dictionary, storage: int)
signal pet_requested(values: Dictionary)
signal refresh_requested
signal close_requested

const UI_NAME: String = "DevTools"
const WINDOW_SIZE := Vector2(540, 470)
const CHARACTER: NodePath = ^"Panel/Box/Tabs/Character/Tabs"
## The Stats sub-tab's fields: [CharacterStats name, label, low, high].
const STAT_ROWS: Array[Array] = [
	["level", "Level", 1, 200],
	["strength", "STR", 0, 32767],
	["dexterity", "DEX", 0, 32767],
	["intelligence", "INT", 0, 32767],
	["luck", "LUK", 0, 32767],
	["ap", "AP", 0, 32767],
	["sp", "SP (this job)", 0, 32767],
	["hp", "HP", 0, 500000],
	["mp", "MP", 0, 500000],
	["max_hp", "Max HP (base)", 1, 500000],
	["max_mp", "Max MP (base)", 0, 500000],
	["fame", "Fame", -30000, 30000],
]
## The Overrides sub-tab: [CharacterStats total, label].
const OVERRIDE_ROWS: Array[Array] = [
	["total_strength", "STR"],
	["total_dexterity", "DEX"],
	["total_intelligence", "INT"],
	["total_luck", "LUK"],
	["total_max_hp", "Max HP"],
	["total_max_mp", "Max MP"],
	["weapon_attack", "Weapon ATT"],
	["attack_power", "Attack power"],
	["magic_attack", "Magic ATT"],
	["physical_defense", "Weapon DEF"],
	["magic_defense", "Magic DEF"],
	["accuracy", "Accuracy"],
	["avoidability", "Avoidability"],
	["critical_rate", "Critical rate %"],
	["critical_damage", "Critical damage %"],
	["total_speed", "Speed %"],
	["total_jump", "Jump %"],
]
## The inventory tabs with slot counts: [tab, label].
const SLOT_ROWS: Array[Array] = [
	[ItemData.Tab.EQUIP, "Equip"],
	[ItemData.Tab.USE, "Use"],
	[ItemData.Tab.SETUP, "Set-up"],
	[ItemData.Tab.ETC, "Etc"],
	[ItemData.Tab.CASH, "Cash"],
]
const QUEST_STATES: Array[String] = ["Not started", "Started", "Completed"]
const TABS: NodePath = ^"Panel/Box/Tabs"
## The rate spin boxes and the switch check boxes, by [DevSettings] name: [tab, label].
const RATE_ROWS: Array[Array] = [["exp_rate", "EXP rate"], ["meso_rate", "Meso rate"], ["drop_rate", "Drop rate"]]
const SWITCH_ROWS: Array[Array] = [
	["drop_all", "Rates", "Mobs drop everything they can"],
	["god_mode", "Cheats", "Godmode (no damage, no MP spent)"],
	["sure_scrolls", "Cheats", "Scrolls always succeed"],
	["freeze_pet", "Cheats", "Freeze pet fullness"],
	["craft_anywhere", "Cheats", "Craft without a crafting tool nearby"],
	["instant_craft", "Cheats", "Skip the crafting animation"],
]
const ZOOM_MIN: float = 0.25
const ZOOM_MAX: float = 4.0

var _dragging: bool = false
var _drag_from := Vector2.ZERO
## Set from the server's state without echoing it back.
var _quiet: bool = false


static func create() -> DevToolsWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as DevToolsWindow
	var window := DevToolsWindow.new()
	window.name = UI_NAME
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the title bar, then the tabs and their rows.
func build_extras() -> void:
	size = WINDOW_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.size = WINDOW_SIZE
	add_child(panel)
	var box := VBoxContainer.new()
	box.name = "Box"
	panel.add_child(box)
	var title_bar := HBoxContainer.new()
	title_bar.name = "TitleBar"
	box.add_child(title_bar)
	var title := Label.new()
	title.name = "Title"
	title.text = "Dev Tools (F8)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	title_bar.add_child(title)
	var close := Button.new()
	close.name = "Close"
	close.text = "X"
	title_bar.add_child(close)
	var tabs := TabContainer.new()
	tabs.name = "Tabs"
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)
	for tab_name: String in ["Rates", "Cheats", "Warp", "Spawn", "Items", "Control", "Character", "Debug"]:
		var page := VBoxContainer.new()
		page.name = tab_name
		tabs.add_child(page)
	_build_world(tabs)
	_build_character(tabs.get_node(^"Character"))
	var control: Control = tabs.get_node(^"Control")
	_add_check(control, "pickup", "Player pickup: hold left click on a player to drag, let go to throw")
	_add_check(control, "vacuum", "Mob vacuum: every mob on the map follows the cursor")
	_add_label(control, "Mouse buttons, for doing both without the switches above (one button can't do both).")
	_add_button_row(control, "grab_button", "Grab a player")
	_add_button_row(control, "vacuum_button", "Toggle the vacuum")
	var rates: Control = tabs.get_node(^"Rates")
	for row: Array in RATE_ROWS:
		var spin := _add_spin_row(rates, row[0], row[1], 0.0, DevSettings.RATE_MAX, 0.1, 1.0)
		spin.suffix = "x"
	for row: Array in SWITCH_ROWS:
		_add_check(tabs.get_node(NodePath(row[1])), row[0], row[2])
	_add_spin_row(rates, "respawn", "Mob respawn (s)", -1, DevSettings.RESPAWN_MAX_MS / 1000.0, 0.1, -1).suffix = "s"
	_add_label(
		rates,
		"Mob respawn: how long killed mobs take to come back on your map, bosses too (-1: the map's " + "own timing).",
	)
	var debug: Control = tabs.get_node(^"Debug")
	_add_check(debug, "debug_info", "Show debug info (position, foothold, FPS, ping…)")
	_add_check(debug, "hitboxes", "Show hitboxes, footholds and ladders")
	_add_spin_row(debug, "zoom", "Camera zoom", ZOOM_MIN, ZOOM_MAX, 0.05, 1.0).suffix = "x"


## The Character tab: its own tabs for the base stats and job, stat overrides, the look, buffs, quests, slots and
## the pet.
static func _build_character(page: Control) -> void:
	var refresh := Button.new()
	refresh.name = "Refresh"
	refresh.text = "Fill in from my character"
	page.add_child(refresh)
	var tabs := TabContainer.new()
	tabs.name = "Tabs"
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(tabs)
	for tab_name: String in ["Stats", "Overrides", "Look", "Buffs", "Quests", "Slots", "Pet"]:
		var scroll := ScrollContainer.new()
		scroll.name = tab_name
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(scroll)
		var list := VBoxContainer.new()
		list.name = "List"
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
	var stats: Control = tabs.get_node(^"Stats/List")
	var job_row := HBoxContainer.new()
	job_row.name = "job_row"
	stats.add_child(job_row)
	var job_label := Label.new()
	job_label.text = "Job"
	job_label.custom_minimum_size = Vector2(140, 0)
	job_row.add_child(job_label)
	var job := OptionButton.new()
	job.name = "job"
	for job_id: int in CharacterStats.JOB_NAMES:
		job.add_item("%s (%d)" % [CharacterStats.JOB_NAMES[job_id], job_id], job_id)
	job_row.add_child(job)
	for row: Array in STAT_ROWS:
		_add_spin_row(stats, row[0], row[1], row[2], row[3], 1, 0)
	_add_button(stats, "apply_stats", "Apply stats")
	var overrides: Control = tabs.get_node(^"Overrides/List")
	_add_label(overrides, "Checked stats replace the computed ones (after equipment, skills and buffs).")
	for row: Array in OVERRIDE_ROWS + [["attack_speed", "Attack speed (CW 0-12; -9 fastest, up to 999)"]]:
		var line := HBoxContainer.new()
		line.name = row[0] + "_row"
		overrides.add_child(line)
		var check := CheckButton.new()
		check.name = "on"
		check.text = row[1]
		check.custom_minimum_size = Vector2(200, 0)
		line.add_child(check)
		var spin := SpinBox.new()
		spin.name = "value"
		spin.min_value = WeaponAttack.MIN_OVERRIDE_SPEED if row[0] == "attack_speed" else -32768
		spin.max_value = WeaponAttack.MAX_OVERRIDE_SPEED if row[0] == "attack_speed" else 500000
		spin.custom_minimum_size = Vector2(120, 0)
		line.add_child(spin)
	_add_button(overrides, "apply_overrides", "Apply overrides")
	var look: Control = tabs.get_node(^"Look/List")
	var skin_row := HBoxContainer.new()
	skin_row.name = "skin_row"
	look.add_child(skin_row)
	var skin_label := Label.new()
	skin_label.text = "Skin"
	skin_label.custom_minimum_size = Vector2(140, 0)
	skin_row.add_child(skin_label)
	var skin := OptionButton.new()
	skin.name = "skin"
	for row: Array in DevSearchBox.load_index("skins"):
		skin.add_item("%s (%d)" % [row[1], row[0]], int(row[0]))
	skin_row.add_child(skin)
	_add_label(look, "Face")
	_add_search(look, "face", ["faces"], "Face name or id (empty: keep)")
	_add_label(look, "Hair")
	_add_search(look, "hair", ["hair"], "Hair name or id (empty: keep)")
	_add_button(look, "apply_look", "Apply look")
	var buffs: Control = tabs.get_node(^"Buffs/List")
	_add_label(buffs, "Give yourself a skill's buff (any skill with one)")
	_add_search(buffs, "buff", ["skills"], "Skill name or id")
	_add_spin_row(buffs, "buff_level", "Level", 1, 30, 1, 20)
	_add_button(buffs, "give_buff", "Give buff")
	var quests: Control = tabs.get_node(^"Quests/List")
	_add_search(quests, "quest", ["quests"], "Quest name or id")
	var state := OptionButton.new()
	state.name = "state"
	for index: int in QUEST_STATES.size():
		state.add_item(QUEST_STATES[index], index)
	quests.add_child(state)
	_add_label(quests, "Progress while started (the quest's record value, e.g. mob counts \"003\")")
	var value := LineEdit.new()
	value.name = "value"
	quests.add_child(value)
	_add_button(quests, "apply_quest", "Apply quest")
	var slots: Control = tabs.get_node(^"Slots/List")
	for row: Array in SLOT_ROWS:
		_add_spin_row(slots, "tab_%d" % row[0], row[1] + " slots", 1, Inventory.MAX_SLOTS, 1, 24)
	_add_spin_row(slots, "storage", "Storage slots", 1, Inventory.MAX_SLOTS, 1, 4)
	_add_button(slots, "apply_slots", "Apply slots")
	var pet: Control = tabs.get_node(^"Pet/List")
	_add_label(pet, "The summoned pet")
	var pet_name := LineEdit.new()
	pet_name.name = "pet_name"
	pet_name.placeholder_text = "Name (empty: keep)"
	pet.add_child(pet_name)
	_add_spin_row(pet, "pet_level", "Level", 1, 30, 1, 1)
	_add_spin_row(pet, "closeness", "Closeness", 0, 30000, 1, 0)
	_add_spin_row(pet, "fullness", "Fullness", 0, 100, 1, 100)
	_add_button(pet, "apply_pet", "Apply pet")


## The Warp, Spawn and Items tabs: a search box each, with its amount and buttons.
static func _build_world(tabs: Control) -> void:
	var warp: Control = tabs.get_node(^"Warp")
	_add_label(warp, "Teleport to a map")
	_add_search(warp, "map", ["maps"], "Map name or id")
	_add_button(warp, "warp", "Teleport")
	_add_button(warp, "map_viewer", "Map Viewer (Shift+F8)")
	_add_label(warp, "Talk to an NPC")
	_add_search(warp, "npc", ["npcs"], "NPC name or id")
	_add_button(warp, "talk", "Talk")
	var spawn: Control = tabs.get_node(^"Spawn")
	_add_label(spawn, "Spawn a mob at your position")
	_add_search(spawn, "mob", ["mobs"], "Mob name or id")
	_add_spin_row(spawn, "mob_count", "Amount", 1, 100, 1, 1)
	_add_button(spawn, "spawn", "Spawn")
	var items: Control = tabs.get_node(^"Items")
	_add_label(items, "Make an item")
	_add_search(items, "item", ["items", "equips"], "Item name or id")
	_add_spin_row(items, "item_count", "Amount", 1, 9999, 1, 1)
	_add_check(items, "best", "Equips get the highest stat rolls")
	var buttons := HBoxContainer.new()
	buttons.name = "ItemButtons"
	items.add_child(buttons)
	_add_button(buttons, "give", "Put in inventory")
	_add_button(buttons, "drop", "Drop at my feet")


static func _add_label(page: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(label)


static func _add_search(page: Control, box_name: String, categories: PackedStringArray, hint: String) -> void:
	var box := DevSearchBox.new()
	box.name = box_name
	box.categories.assign(categories)
	box.placeholder = hint
	box.build()
	page.add_child(box)


## A row naming [param text] with a picker of the mouse buttons a dev action may sit on
## ([constant DevToolsClient.BINDABLE_BUTTONS]), "None" first and chosen.
static func _add_button_row(page: Control, row_name: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.name = row_name + "_row"
	page.add_child(row)
	var label := Label.new()
	label.name = "label"
	label.text = text
	label.custom_minimum_size = Vector2(140, 0)
	row.add_child(label)
	var picker := OptionButton.new()
	picker.name = row_name
	for button: Array in DevToolsClient.BINDABLE_BUTTONS:
		picker.add_item(str(button[1]), int(button[0]))
	row.add_child(picker)


static func _add_button(page: Control, button_name: String, text: String) -> void:
	var button := Button.new()
	button.name = button_name
	button.text = text
	page.add_child(button)


static func _add_check(page: Control, check_name: String, text: String) -> CheckButton:
	var check := CheckButton.new()
	check.name = check_name
	check.text = text
	page.add_child(check)
	return check


static func _add_spin_row(
	page: Control,
	spin_name: String,
	text: String,
	low: float,
	high: float,
	step: float,
	value: float,
) -> SpinBox:
	var row := HBoxContainer.new()
	row.name = spin_name + "_row"
	page.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(140, 0)
	row.add_child(label)
	var spin := SpinBox.new()
	spin.name = spin_name
	spin.min_value = low
	spin.max_value = high
	spin.step = step
	spin.value = value
	spin.custom_minimum_size = Vector2(120, 0)
	row.add_child(spin)
	return spin


func _ready() -> void:
	var tabs: Control = get_node(TABS)
	# The attack speed's range, set here too: the saved scene keeps whatever range it was built with.
	var speed_spin: SpinBox = tabs.get_node(^"Character/Tabs/Overrides/List/attack_speed_row/value")
	speed_spin.min_value = WeaponAttack.MIN_OVERRIDE_SPEED
	speed_spin.max_value = WeaponAttack.MAX_OVERRIDE_SPEED
	for row: Array in RATE_ROWS:
		var spin: SpinBox = tabs.get_node("Rates/%s_row/%s" % [row[0], row[0]])
		spin.value_changed.connect(
			func(value: float) -> void:
				_report(row[0], value),
		)
	for row: Array in SWITCH_ROWS:
		var check: CheckButton = tabs.get_node("%s/%s" % [row[1], row[0]])
		check.toggled.connect(
			func(on: bool) -> void:
				_report(row[0], on),
		)
	(tabs.get_node(^"Rates/respawn_row/respawn") as SpinBox).value_changed.connect(
		func(seconds: float) -> void:
			_report("respawn_ms", -1 if seconds < 0.0 else roundi(seconds * 1000.0)),
	)
	(tabs.get_node(^"Debug/debug_info") as CheckButton).toggled.connect(debug_info_toggled.emit)
	(tabs.get_node(^"Debug/hitboxes") as CheckButton).toggled.connect(hitboxes_toggled.emit)
	(tabs.get_node(^"Debug/zoom_row/zoom") as SpinBox).value_changed.connect(zoom_changed.emit)
	(get_node(^"Panel/Box/TitleBar/Close") as Button).pressed.connect(close_requested.emit)
	(tabs.get_node(^"Control/pickup") as CheckButton).toggled.connect(pickup_toggled.emit)
	_connect_character()
	(tabs.get_node(^"Control/vacuum") as CheckButton).toggled.connect(vacuum_toggled.emit)
	for row: Array in [["grab_button", grab_button_changed], ["vacuum_button", vacuum_button_changed]]:
		var picker: OptionButton = tabs.get_node(NodePath("Control/%s_row/%s" % [row[0], row[0]]))
		var changed: Signal = row[1]
		picker.item_selected.connect(
			func(index: int) -> void:
				if not _quiet:
					changed.emit(picker.get_item_id(index)),
		)
	var search: Callable = func(path: String) -> int:
		return (tabs.get_node(path) as DevSearchBox).get_id()
	var amount: Callable = func(path: String) -> int:
		return int((tabs.get_node(path) as SpinBox).value)
	(tabs.get_node(^"Warp/warp") as Button).pressed.connect(
		func() -> void:
			if search.call("Warp/map") >= 0:
				warp_requested.emit(search.call("Warp/map")),
	)
	(tabs.get_node(^"Warp/map_viewer") as Button).pressed.connect(map_viewer_requested.emit)
	(tabs.get_node(^"Warp/talk") as Button).pressed.connect(
		func() -> void:
			if search.call("Warp/npc") >= 0:
				talk_requested.emit(search.call("Warp/npc")),
	)
	(tabs.get_node(^"Spawn/spawn") as Button).pressed.connect(
		func() -> void:
			if search.call("Spawn/mob") >= 0:
				spawn_requested.emit(search.call("Spawn/mob"), amount.call("Spawn/mob_count_row/mob_count")),
	)
	for drop: bool in [false, true]:
		(tabs.get_node("Items/ItemButtons/%s" % ("drop" if drop else "give")) as Button).pressed.connect(
			func() -> void:
				if search.call("Items/item") >= 0:
					item_requested.emit(
						search.call("Items/item"),
						amount.call("Items/item_count_row/item_count"),
						(tabs.get_node(^"Items/best") as CheckButton).button_pressed,
						drop,
					),
		)
	(get_node(^"Panel/Box/TitleBar/Title") as Label).gui_input.connect(_on_title_input)


func _connect_character() -> void:
	var tabs: Control = get_node(CHARACTER)
	var spin: Callable = func(path: String) -> int:
		return int((tabs.get_node(path) as SpinBox).value)
	# The record value is a number kept as typed (leading zeros like "003" stay).
	TextFilter.guard(tabs.get_node(^"Quests/List/value"), true)
	TextFilter.guard(tabs.get_node(^"Pet/List/pet_name"))
	(get_node(^"Panel/Box/Tabs/Character/Refresh") as Button).pressed.connect(refresh_requested.emit)
	(tabs.get_node(^"Stats/List/apply_stats") as Button).pressed.connect(
		func() -> void:
			var values: Dictionary = {
				"job": (tabs.get_node(^"Stats/List/job_row/job") as OptionButton).get_selected_id()
			}
			for row: Array in STAT_ROWS:
				values[row[0]] = spin.call("Stats/List/%s_row/%s" % [row[0], row[0]])
			stats_requested.emit(values),
	)
	(tabs.get_node(^"Overrides/List/apply_overrides") as Button).pressed.connect(
		func() -> void:
			var overrides: Dictionary = { }
			for row: Array in OVERRIDE_ROWS:
				if (tabs.get_node("Overrides/List/%s_row/on" % row[0]) as CheckButton).button_pressed:
					overrides[row[0]] = spin.call("Overrides/List/%s_row/value" % row[0])
			var speed_on: bool = (tabs.get_node(^"Overrides/List/attack_speed_row/on") as CheckButton).button_pressed
			settings_changed.emit(
				{
					"stat_overrides": overrides,
					"attack_speed_override": (
						spin.call("Overrides/List/attack_speed_row/value") if speed_on else WeaponAttack.SPEED_OVERRIDE_OFF
					),
				}
			),
	)
	(tabs.get_node(^"Look/List/apply_look") as Button).pressed.connect(
		func() -> void:
			look_requested.emit(
				(tabs.get_node(^"Look/List/skin_row/skin") as OptionButton).get_selected_id(),
				(tabs.get_node(^"Look/List/face") as DevSearchBox).get_id(),
				(tabs.get_node(^"Look/List/hair") as DevSearchBox).get_id(),
			),
	)
	(tabs.get_node(^"Buffs/List/give_buff") as Button).pressed.connect(
		func() -> void:
			var skill_id: int = (tabs.get_node(^"Buffs/List/buff") as DevSearchBox).get_id()
			if skill_id >= 0:
				buff_requested.emit(skill_id, spin.call("Buffs/List/buff_level_row/buff_level")),
	)
	(tabs.get_node(^"Quests/List/apply_quest") as Button).pressed.connect(
		func() -> void:
			var quest_id: int = (tabs.get_node(^"Quests/List/quest") as DevSearchBox).get_id()
			if quest_id >= 0:
				quest_requested.emit(
					quest_id,
					(tabs.get_node(^"Quests/List/state") as OptionButton).get_selected_id(),
					(tabs.get_node(^"Quests/List/value") as LineEdit).text,
				),
	)
	(tabs.get_node(^"Slots/List/apply_slots") as Button).pressed.connect(
		func() -> void:
			var slots: Dictionary = { }
			for row: Array in SLOT_ROWS:
				slots[row[0]] = spin.call("Slots/List/tab_%d_row/tab_%d" % [row[0], row[0]])
			slots_requested.emit(slots, spin.call("Slots/List/storage_row/storage")),
	)
	(tabs.get_node(^"Pet/List/apply_pet") as Button).pressed.connect(
		func() -> void:
			pet_requested.emit(
				{
					"name": (tabs.get_node(^"Pet/List/pet_name") as LineEdit).text,
					"level": spin.call("Pet/List/pet_level_row/pet_level"),
					"closeness": spin.call("Pet/List/closeness_row/closeness"),
					"fullness": spin.call("Pet/List/fullness_row/fullness"),
				}
			),
	)


## Fills the Character tab from [param stats] (base stats, job, the overrides in [param settings]), [param look]
## ("skin"), [param slots] (tab → count), [param storage] and [param pet] (its record, empty for none).
func show_character(
	stats: CharacterStats,
	settings: Dictionary,
	look: Dictionary,
	slots: Dictionary,
	storage: int,
	pet: Dictionary,
) -> void:
	var tabs: Control = get_node(CHARACTER)
	var set_spin: Callable = func(path: String, value: int) -> void:
		(tabs.get_node(path) as SpinBox).set_value_no_signal(value)
	var job: OptionButton = tabs.get_node(^"Stats/List/job_row/job")
	job.select(job.get_item_index(stats.job))
	for row: Array in STAT_ROWS:
		var value: int = int(stats.sp.get(stats.job, 0)) if row[0] == "sp" else int(stats.get(row[0]))
		set_spin.call("Stats/List/%s_row/%s" % [row[0], row[0]], value)
	var overrides: Dictionary = settings.get("stat_overrides", { })
	for row: Array in OVERRIDE_ROWS:
		(tabs.get_node("Overrides/List/%s_row/on" % row[0]) as CheckButton).set_pressed_no_signal(overrides.has(row[0]))
		set_spin.call("Overrides/List/%s_row/value" % row[0], int(overrides.get(row[0], stats.get(row[0]))))
	var speed: int = int(settings.get("attack_speed_override", WeaponAttack.SPEED_OVERRIDE_OFF))
	var speed_on: bool = speed != WeaponAttack.SPEED_OVERRIDE_OFF
	(tabs.get_node(^"Overrides/List/attack_speed_row/on") as CheckButton).set_pressed_no_signal(speed_on)
	set_spin.call("Overrides/List/attack_speed_row/value", speed if speed_on else WeaponAttack.DEFAULT_SPEED)
	var skin: OptionButton = tabs.get_node(^"Look/List/skin_row/skin")
	skin.select(skin.get_item_index(int(look.get("skin", 0))))
	for row: Array in SLOT_ROWS:
		set_spin.call("Slots/List/tab_%d_row/tab_%d" % [row[0], row[0]], int(slots.get(row[0], 24)))
	set_spin.call("Slots/List/storage_row/storage", storage)
	if not pet.is_empty():
		set_spin.call("Pet/List/pet_level_row/pet_level", int(pet.get("level", 1)))
		set_spin.call("Pet/List/closeness_row/closeness", int(pet.get("closeness", 0)))
		set_spin.call("Pet/List/fullness_row/fullness", int(pet.get("fullness", 100)))


func _report(key: String, value: Variant) -> void:
	if not _quiet:
		settings_changed.emit({ key: value })


## Shows the server's switches ([param values]: [method DevSettings.to_dictionary]) without sending them back.
func show_settings(values: Dictionary) -> void:
	_quiet = true
	var tabs: Control = get_node(TABS)
	for row: Array in RATE_ROWS:
		if values.has(row[0]):
			(tabs.get_node("Rates/%s_row/%s" % [row[0], row[0]]) as SpinBox).value = float(values[row[0]])
	for row: Array in SWITCH_ROWS:
		if values.has(row[0]):
			(tabs.get_node("%s/%s" % [row[1], row[0]]) as CheckButton).button_pressed = bool(values[row[0]])
	if values.has("respawn_ms"):
		var respawn: int = int(values["respawn_ms"])
		(tabs.get_node(^"Rates/respawn_row/respawn") as SpinBox).value = -1.0 if respawn < 0 else respawn / 1000.0
	_quiet = false


## Shows the client's own views without reporting them.
func show_views(
	debug_info: bool,
	hitboxes: bool,
	zoom: float,
	pickup: bool = false,
	vacuum: bool = false,
	grab_button: int = MOUSE_BUTTON_NONE,
	vacuum_button: int = MOUSE_BUTTON_NONE,
) -> void:
	var tabs: Control = get_node(TABS)
	(tabs.get_node(^"Control/pickup") as CheckButton).set_pressed_no_signal(pickup)
	(tabs.get_node(^"Control/vacuum") as CheckButton).set_pressed_no_signal(vacuum)
	_quiet = true
	for row: Array in [["grab_button", grab_button], ["vacuum_button", vacuum_button]]:
		var picker: OptionButton = tabs.get_node(NodePath("Control/%s_row/%s" % [row[0], row[0]]))
		picker.select(maxi(picker.get_item_index(int(row[1])), 0))
	_quiet = false
	(tabs.get_node(^"Debug/debug_info") as CheckButton).set_pressed_no_signal(debug_info)
	(tabs.get_node(^"Debug/hitboxes") as CheckButton).set_pressed_no_signal(hitboxes)
	(tabs.get_node(^"Debug/zoom_row/zoom") as SpinBox).set_value_no_signal(zoom)


## Dragged by its title.
func _on_title_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = button.pressed
		_drag_from = get_global_mouse_position() - global_position
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		global_position = (get_global_mouse_position() - _drag_from).floor()
