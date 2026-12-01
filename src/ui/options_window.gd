## The Options window (decomp/spec/ui-windows.md 72–73d, ui-drawing.md "Options"; UI/Options.img): a modal, centered
## window opened from the System Menu's Game Options, draggable by its top 50 px, with five tabs (graphic, sound,
## game, social, controller), each a layout of combos, checks, sliders and texts over its `layer:backgrnd` at (9, 53).
## The graphic-quality and memory rows aren't offered (by choice): their controls are left out and their rows
## cut out of the tab art (graphic window y [196, 292), game [306, 365)), the rows below moving up.
## OK (and Enter) saves every control; Cancel and Close ask SP 6051 (Yes saves), Esc cancels without asking. The sound
## tab and the game tab's warning, enemy-info and screenshot controls apply while the window is open; the rest on OK;
## cancelling restores the options as they were when it opened. A map that forces its resolution refuses a new one
## with SP 4691, closing the window unsaved. The scene (res://ui/<client>/Options.tscn, made by [method build_extras])
## holds every piece.
class_name OptionsWindow
extends MapleWindow

## Asks Yes / No [param text] (SP 6051): [param on_yes] / [param on_no] answer it.
signal question_wanted(text: String, on_yes: Callable, on_no: Callable)
## A notice to show ([param text]).
signal notice_wanted(text: String)
signal closed

const UI_NAME: String = "Options"
const TABS: Array[String] = ["graphic", "sound", "game", "social", "controller"]
const TAB_PITCH: float = 71.0
const TAB_STRIP := Rect2(10, 24, 355, 21)
const DRAG_HEIGHT: float = 50.0
## Rows left out, by tab: [window y from, to) cut from the art; every piece below moves up by the cut's height.
const CUTS: Dictionary[String, Vector2i] = { "graphic": Vector2i(196, 292), "game": Vector2i(306, 365) }
## The tabs whose controls apply while the window is open (73d); the game tab's language combo doesn't.
const LIVE_TABS: Array[String] = ["sound", "game"]
const SAVE_QUESTION: String = "Save changes before exit?"
const RESOLUTION_LOCKED: String = "You cannot change your resolution in this map."
## SP 4387 with SP 4388 / 4389: a mode the display can't show (OK reverts the resolution).
const UNSUPPORTED_MODE: String = "At %dx%d resolution, this PC cannot support %s."
const FULL_SCREEN_MODE: String = "full screen mode"
const WINDOWED_MODE: String = "windowed mode"
## fType → [size, color] (280 the row labels, 283 the descriptions and end labels).
## The texts' fType when the layout gives none (Arial 11 #24476B).
const DEFAULT_FONT_TYPE: int = 283
## The row labels' size (their centering sits 1 px lower, live).
const LABEL_FONT_SIZE: int = 12
const GLOW := Color(0x00 / 255.0, 0x00 / 255.0, 0x33 / 255.0, 10.0 / 255.0)
## The check art sits at its box (lt, or centered in lt–rb) + this (73c; live for both kinds).
const CHECK_OFFSET := Vector2(2, 1)
const CHECK_SIZE := Vector2(12, 12)
const SLIDER_HEIGHT: float = 14.0
const COMBO_HEIGHT: float = 17.0
## The burst count (73c): 2–10.
const BURST_MIN: int = 2
const BURST_MAX: int = 10
const BURST_FONT_SIZE: int = 12
## The count is drawn from the edit's lt (live).
const BURST_TEXT_AT := Vector2.ZERO
## The StringTable texts the layout names (SID_*).
const STRINGS: Dictionary[String, String] = {
	"SID_OPTIONS_RESOLUTION": "Resolution",
	"SID_OPTIONS_WINDOWED": "Windowed",
	"SID_OPTIONS_MAX_RESOLUTION_DESCRIPTION": "Enable Alt + Enter For Fullscreen",
	"SID_OPTIONS_V_SYNC": "V-Sync",
	"SID_OPTIONS_VSYNC_DESCRIPTION": "Enable V-Sync",
	"SID_OPTIONS_UI_SIZE": "UI Size",
	"SID_OPTIONS_UI_FADE_LABEL": "UI Fade",
	"SID_OPTIONS_UI_FADE_DESC": "UI Is Transparent During Battle",
	"SID_OPTIONS_GRAPHIC_QUALITY": "Graphic Quality",
	"SID_OPTIONS_BACKGROUND_QUALITY_LABEL": "Background Quality",
	"SID_OPTIONS_EFFECT_QUALITY_LABEL": "Effect Quality",
	"SID_OPTIONS_LOW": "Low",
	"SID_OPTIONS_HIGH": "High",
	"SID_OPTION_MY_SKILL_TRANSPARENCY_LABEL": "My Skill Opacity",
	"SID_OPTIONS_OTHER_SKILL_TRANSPARENCY_LABEL": "Other Skill Opacity",
	"SID_OPTIONS_DAMAGE_SKIN_EFFECTS": "Damage Skin Effects",
	"SID_OPTIONS_DAMAGE_SKIN_DISPLAY": "Damage Skin Display",
	"SID_OPTIONS_MIN": "Min",
	"SID_OPTIONS_MAX": "Max",
	"SID_OPTIONS_PETS_BACK_LABEL": "Pets Back",
	"SID_OPTIONS_PETS_BACK_DESCRIPTION": "Show Pets Behind Your Character",
	"SID_OPTIONS_MASTER_VOLUME_LABEL": "Master Volume",
	"SID_OPTIONS_BGM_LABEL": "BGM",
	"SID_OPTIONS_NORMAL_SFX_LABEL": "Normal SFX",
	"SID_OPTIONS_MONSTER_SFX_LABEL": "Monster SFX",
	"SID_OPTIONS_SKILL_SFX_LABEL": "Skill SFX",
	"SID_OPTIONS_MUTE": "Mute",
	"SID_OPTIONS_HP_WARNING_LABEL": "HP Warning",
	"SID_OPTIONS_MP_WARNING_LABEL": "MP Warning",
	"SID_OPTIONS_ENEMY_INFO_LABEL": "Enemy Info",
	"SID_OPTIONS_SCREENSHOT_FILE_FORMAT_LABEL": "Screenshot File Format",
	"SID_OPTIONS_SCREENSHOT_LOCATION_LABEL": "Screenshot Location",
	"SID_OPTIONS_BURST_SCREENSHOT_LABEL": "Burst Screenshot",
	"SID_OPTIONS_CONT_CAPTURE": "Continuous Capture",
	"SID_OPTIONS_BURST_SHOTS": "Shots",
	"SID_OPTIONS_MIN_MAX_BURST_DESC": "2 to 10 Shots Available",
	"SID_OPTIONS_AUTO_SCREENSHOT_LABEL": "Auto Screenshot",
	"SID_AUTO_SS_DESC": "Auto-Capture Memorable Moments",
	"SID_OPTIONS_LANGUAGE_LABEL": "Language",
	"SID_OPTIONS_ITEMNAME_ENGLISH": "Display all item names in English",
	"SID_OPTIONS_WHISPER_LABEL": "Whispers",
	"SID_OPTIONS_WHISPER_DESC": "Allow Whispers",
	"SID_OPTIONS_CHAT_INVITES_LABEL": "Chat Invites",
	"SID_OPTIONS_CHAT_INVITES_DESC": "Allow Chat Invites",
	"SID_OPTIONS_FRIEND_CHAT_LABEL": "Friend Chat",
	"SID_OPTIONS_FRIEND_CHAT_DESC": "Show Friend Chat",
	"SID_OPTIONS_PARTY_INVITES_LABEL": "Party Invites",
	"SID_OPTIONS_PARTY_INVITES_DESC": "Allow Party Invites",
	"SID_OPTIONS_TRADE_REQUESTS_LABEL": "Trade Requests",
	"SID_OPTIONS_TRADE_REQUESTS_DESC": "Allow Trade Requests",
	"SID_OPTIONS_FRIEND_REQUESTS_LABEL": "Friend Request",
	"SID_OPTIONS_FRIEND_REQUESTS_DESC": "Allow Friend Requests",
	"SID_OPTIONS_FRIEND_LOGIN_LABEL": "Friend Login",
	"SID_OPTIONS_FRIEND_LOGIN_DESC": "Show Friend Login Alerts",
	"SID_OPTIONS_MESSAGE_TIME_LABEL": "Message Time",
	"SID_OPTIONS_MESSAGE_TIME_DESC": "Show Chat Timestamps",
	"SID_OPTIONS_CHAT_BOX_FONT_SIZE_LABEL": "Chat Box Font Size",
	"SID_OPTIONS_CHATBOX_FONT_SIZE_SMALL": "Small",
	"SID_OPTIONS_CHATBOX_FONT_SIZE_LARGE": "Large",
	"SID_OPTIONS_CONTROLLER_LABEL": "Controller",
	"SID_OPTIONS_CONTROLLER_DESC": "Enable Controller Support",
	"SID_OPTIONS_STICK_SENSITIVITY_LABEL": "Stick Sensitivity",
	"SID_OPTIONS_DPAD_SLOTS_LABEL": "D-Pad Slots",
	"SID_OPTIONS_CONTROLLER_TRIGGERMODE_LABEL": "Trigger Mode",
	"SID_OPTIONS_CONTROLLER_TRIGGERMODE_DESC": "Toggle Trigger Quickslots",
}
## Control (tab/kind:name) → its option key ([GameOptions]). "resolution" stands for the resolution and full screen.
const CONTROL_KEYS: Dictionary[String, String] = {
	"graphic/combo:resolution": "resolution",
	"graphic/check:maxResolutionShortcutNotUsed": "windowed_hotkey",
	"graphic/check:vsync": "vsync",
	"graphic/combo:uiResolution": "ui_size",
	"graphic/check:uiAlpha": "ui_alpha",
	"graphic/slider:alphaMine": "skill_alpha_mine",
	"graphic/slider:alphaOther": "skill_alpha_other",
	"graphic/combo:damage": "damage_effect",
	"graphic/slider:damageSkin": "damage_skin",
	"graphic/check:petBack": "pet_back",
	"sound/slider:volMV": "volume_master",
	"sound/check:muteMV": "mute_master",
	"sound/slider:volBG": "volume_bgm",
	"sound/check:muteBG": "mute_bgm",
	"sound/slider:volSE": "volume_se",
	"sound/check:muteSE": "mute_se",
	"sound/slider:volMSE": "volume_mob",
	"sound/check:muteMSE": "mute_mob",
	"sound/slider:volSSE": "volume_skill",
	"sound/check:muteSSE": "mute_skill",
	"sound/check:muteUnfocused": "mute_unfocused",
	"game/slider:flashHP": "hp_warning",
	"game/slider:flashMP": "mp_warning",
	"game/combo:monster": "mob_info",
	"game/combo:filetype": "shot_format",
	"game/combo:loc": "shot_location",
	"game/check:inarow": "shot_burst",
	"game/edit:inarow": "shot_count",
	"game/check:auto": "shot_auto",
	"game/combo:language": "language",
	"social/check:whisper": "whisper",
	"social/check:inviteTalk": "chat_invite",
	"social/check:talkFriend": "friend_chat",
	"social/check:inviteParty": "party_invite",
	"social/check:trade": "trade",
	"social/check:inviteFriend": "friend_request",
	"social/check:friendLoginAlarm": "friend_login",
	"social/check:chatTimeStamp": "chat_timestamp",
	"social/slider:chatFontsize": "chat_font",
	"social/check:discordPresence": "discord_presence",
	"controller/check:Controller": "controller",
	"controller/slider:StickSensitivity": "stick_sensitivity",
	"controller/combo:DPadSlots": "dpad_slots",
	"controller/check:TriggerMode": "trigger_mode",
}
## Slider positions where the layout gives no range (73c).
const SLIDER_POSITIONS: Dictionary[String, int] = {
	"graphic/slider:alphaMine": 81,
	"graphic/slider:alphaOther": 101,
	"social/slider:chatFontsize": 4,
	"controller/slider:StickSensitivity": 100,
	"game/slider:flashHP": 20,
	"game/slider:flashMP": 20,
}
const VOLUME_POSITIONS: int = 20
## The options [method GameOptions.apply_display] puts into effect.
const DISPLAY_KEYS: Array[String] = ["resolution", "fullscreen", "vsync", "ui_size"]
## Combos whose index is the option minus this (the file format: 1 jpg, 2 png).
const COMBO_OFFSETS: Dictionary[String, int] = { "game/combo:filetype": 1 }
## Controls drawn disabled (the item-name check needs a language other than English, 73c; the language combo, with
## its one entry, isn't, live). Guild Invites (CW v2.0.0) is disabled while guilds are out of the clone, by choice.
const DISABLED: Array[String] = ["game/check:itemNameEnglish", "social/check:inviteGuild"]
## SP 5447 / 5448.
const NOT_RECOMMENDED: String = " ( Not Recommended )"
const FULL_SCREEN: String = " ( Full Screen )"
const FULL_SCREEN_NOT_RECOMMENDED: String = " ( Full Screen, Not Recommended )"
## The tooltips' text-box margin (73d).
const TOOL_TIP_MARGIN: float = 0.0
const BURST_UP_TIP: String = "You can take up to 10 pictures with Burst Mode."
const BURST_DOWN_TIP: String = "You must take at least 2 pictures to use Burst Mode."

@export var layout: UiLayoutData
## Whether the current map forces its resolution (a new one is then refused, SP 4691).
var is_resolution_locked: Callable = func() -> bool:
	return false
## The resolution combo's rows as (resolution index, full screen 0 / 1), in the order shown.
var _resolution_rows: Array[Vector2i] = []
var tab: int = 0
var _options: GameOptions
var _snapshot: Dictionary = { }
## Values set in the window and not yet applied (the non-live controls), by key.
var _pending: Dictionary[String, int] = { }
var _tool_tip: TextToolTip
var _burst_focused: bool = false
## Whether this is the topmost modal (only it takes keys; the HUD's [DialogHost] keeps it up to date).
var is_top_modal: bool = true
## The focused check, combo or slider (73d: a click focuses it, Tab / Shift+Tab cycle the shown tab's; no look).
var _focus: Control


func _init() -> void:
	drag_height = DRAG_HEIGHT


static func create() -> OptionsWindow:
	var window := UiSceneBuilder.instantiate(UI_NAME) as OptionsWindow
	if window != null:
		return window
	window = OptionsWindow.new()
	window.name = UI_NAME
	window.layout = Assets.ui_layout(UI_NAME)
	window.build_extras()
	return window


## The resolution combo's rows as built (every resolution windowed, then full screen; SP 5447 / 5448); the shown list
## is [method _get_resolution_rows]'s.
static func get_resolution_names() -> PackedStringArray:
	var names := PackedStringArray()
	for full_screen: bool in [false, true]:
		for index: int in ScreenResolution.RESOLUTIONS.size():
			names.append(get_resolution_name(index, full_screen))
	return names


## Resolution [param index]'s row text, windowed or [param full_screen].
static func get_resolution_name(index: int, full_screen: bool) -> String:
	var resolution: Vector2i = ScreenResolution.RESOLUTIONS[index]
	var text: String = "%4d x %4d" % [resolution.x, resolution.y]
	if resolution == ScreenResolution.V83_RESOLUTION:
		text += FULL_SCREEN_NOT_RECOMMENDED if full_screen else NOT_RECOMMENDED
	elif full_screen:
		text += FULL_SCREEN
	return text


## The rows shown (73c): the current mode's resolutions first, then the other mode's, only those the display fits
## (the current one always).
func _get_resolution_rows() -> Array[Vector2i]:
	var current := Vector2i(_options.get_value(GameOptions.RESOLUTION), _options.get_value(GameOptions.FULLSCREEN))
	var rows: Array[Vector2i] = []
	for full_screen: int in [current.y, 1 - current.y]:
		for index: int in ScreenResolution.RESOLUTIONS.size():
			var row := Vector2i(index, full_screen)
			if row == current or _fits_display(ScreenResolution.RESOLUTIONS[index]):
				rows.append(row)
	return rows


## Whether the display can show [param resolution] (unknown sizes, as headless, fit everything).
static func _fits_display(resolution: Vector2i) -> bool:
	var screen: Vector2i = DisplayServer.screen_get_size()
	return screen.x <= 0 or screen.y <= 0 or (resolution.x <= screen.x and resolution.y <= screen.y)


## Builds the window from [member layout]: the frame, the tabs, each tab's art (cut) and controls, the buttons.
func build_extras() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	if layout == null:
		layout = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back: TextureRect = UiSceneBuilder.make_canvas(layout, "backgrnd")
	back.name = "Back"
	add_child(back)
	size = back.size
	var tabs := Control.new()
	tabs.name = "Tabs"
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tabs)
	for index: int in TABS.size():
		# Each tab clicks over its 71 px of the strip.
		var tab_button := UiTab.new()
		tab_button.name = "Tab%d" % index
		tab_button.index = index
		tab_button.normal_look = ^"Disabled"
		tab_button.selected_look = ^"Enabled"
		tab_button.position = TAB_STRIP.position + Vector2(TAB_PITCH * index, 0.0)
		tab_button.size = Vector2(TAB_PITCH, TAB_STRIP.size.y)
		tabs.add_child(tab_button)
		for state: String in ["disabled", "enabled"]:
			var art: SpriteData = layout.get_named_frame("tab/" + state, str(index))
			var rect: TextureRect = UiSceneBuilder.make_canvas(layout, "")
			rect.name = state.capitalize()
			rect.texture = art.texture
			rect.size = art.texture.get_size()
			rect.position = -Vector2(art.origin) - tab_button.position
			tab_button.add_child(rect)
	UiTab.group(tabs.get_children())
	for tab_name: String in TABS:
		_build_tab(tab_name)
	for button_name: String in ["OK", "Cancel", "Close"]:
		var button: TextureButton = UiSceneBuilder.make_button(layout, "button:" + button_name)
		button.name = button_name
		add_child(button)


func _build_tab(tab_name: String) -> void:
	var group := Control.new()
	group.name = tab_name.capitalize()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.size = size
	add_child(group)
	var art: SpriteData = layout.get_canvas(tab_name + "/layer:backgrnd")
	var at := -Vector2(art.origin)
	var cut: Vector2i = CUTS.get(tab_name, Vector2i.ZERO)
	var pieces: Array[Rect2] = [Rect2(Vector2.ZERO, art.texture.get_size())]
	if cut != Vector2i.ZERO:
		var cut_top: float = cut.x - at.y
		var cut_bottom: float = cut.y - at.y
		pieces = [
			Rect2(0, 0, art.texture.get_size().x, cut_top),
			Rect2(0, cut_bottom, art.texture.get_size().x, art.texture.get_size().y - cut_bottom),
		]
	for index: int in pieces.size():
		var rect := TextureRect.new()
		rect.name = "Backgrnd%d" % index
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.texture = TextureCut.cut(art.texture, pieces[index]) if pieces.size() > 1 else art.texture
		rect.size = pieces[index].size
		rect.position = at + Vector2(0, pieces[0].size.y if index == 1 else 0.0)
		group.add_child(rect)
	for path: String in layout.order:
		if path.get_base_dir() != tab_name:
			continue
		var control: Control = _make_control(path)
		if control == null:
			continue
		# A piece belongs to the row its middle is in (the language label's box starts above its row).
		var top: float = control.position.y + floorf(control.size.y / 2.0)
		if cut != Vector2i.ZERO and top >= cut.x and top < cut.y:
			control.free()
			continue
		if cut != Vector2i.ZERO and top >= cut.y:
			control.position.y -= cut.y - cut.x
		control.name = UiSceneBuilder.get_node_name(path.get_file())
		group.add_child(control)


## The node for layout path [param path] (a control or a text), placed in the window; null for anything else.
func _make_control(path: String) -> Control:
	var kind: String = path.get_file().get_slice(":", 0)
	var lt := Vector2(layout.get_vector(path + "/lt", layout.get_vector(path + "/pos")))
	var rb := Vector2(layout.get_vector(path + "/rb", Vector2i(lt)))
	if layout.vectors.has(path + "/pos"):
		rb = lt + Vector2(float(layout.get_value(path + "/width", 0)), float(layout.get_value(path + "/height", 0)))
	match kind:
		"staticText":
			return _make_text(path, lt, rb)
		"check":
			var check := UiCheckBox.new()
			check.disabled = path in DISABLED
			check.position = lt + CHECK_OFFSET
			if int(layout.get_value(path + "/horizontalAlignment", 0)) == 1:
				check.position = lt + ((rb - lt - CHECK_SIZE) / 2.0).floor() + CHECK_OFFSET
			return check
		"slider":
			var slider := UiSlider.new()
			slider.position = lt
			slider.size = Vector2(float(layout.get_value(path + "/width", 0)), SLIDER_HEIGHT)
			slider.positions = int(layout.get_value(path + "/range", SLIDER_POSITIONS.get(path, VOLUME_POSITIONS)))
			return slider
		"combo":
			var combo := OptionsComboBox.new()
			combo.position = lt
			combo.size = Vector2(rb.x - lt.x, COMBO_HEIGHT)
			combo.text_at = Vector2(
				float(layout.get_value(path + "/textLeft", 8)),
				float(layout.get_value(path + "/textTop", 2)),
			)
			combo.disabled = path in DISABLED
			var items := PackedStringArray()
			var contents: String = "%s/contents/%s/" % [path, path.get_file().get_slice(":", 1)]
			var row: int = 0
			while layout.values.has(contents + "%d/string" % row):
				items.append(str(layout.get_value(contents + "%d/string" % row)).replace("\\\\", "\\"))
				row += 1
			combo.items.assign(get_resolution_names() if path == "graphic/combo:resolution" else items)
			return combo
		"edit":
			var edit := UiText.new()
			edit.font = Assets.ui_font(BURST_FONT_SIZE)
			edit.font_size = BURST_FONT_SIZE
			edit.color = Color.BLACK
			edit.position = lt + BURST_TEXT_AT
			edit.size = rb - lt - BURST_TEXT_AT
			edit.mouse_filter = Control.MOUSE_FILTER_STOP
			return edit
		"button":
			var button: TextureButton = UiSceneBuilder.make_button(layout, path)
			return button
	return null


func _make_text(path: String, lt: Vector2, rb: Vector2) -> UiStaticText:
	var font_type: int = int(layout.get_value(path + "/fType", DEFAULT_FONT_TYPE))
	var text := UiStaticText.new()
	text.font = Assets.ui_font(UiFontTypes.get_size(font_type))
	text.font_size = UiFontTypes.get_size(font_type)
	text.color = UiFontTypes.get_color(font_type)
	text.position = lt
	text.size = rb - lt
	text.align_horizontal = int(layout.get_value(path + "/alignHorizontal", 0))
	text.align_vertical = int(layout.get_value(path + "/alignVertical", 0))
	text.line_margin = int(layout.get_value(path + "/lineMargin", 0))
	if int(layout.get_value(path + "/dropShadow", 0)) == 1:
		text.glow_color = GLOW
	var sid: String = str(layout.get_value(path + "/SID", ""))
	text.text = STRINGS.get(sid, str(layout.get_value(path + "/text", "")))
	return text


func _ready() -> void:
	if layout == null:
		layout = Assets.ui_layout(UI_NAME)
	_options = GameOptions.get_options()
	_snapshot = _options.snapshot()
	_tool_tip = TextToolTip.new()
	add_child(_tool_tip)
	# UiCheckBox's state isn't saved with the scene.
	for path: String in DISABLED:
		var disabled_check := _get_control(path) as UiCheckBox
		if disabled_check != null:
			disabled_check.disabled = true
	for path: String in CONTROL_KEYS:
		var control: Control = _get_control(path)
		if control == null:
			continue
		_show_value(path, control)
		_bind(path, control)
		if _is_focusable(control):
			control.gui_input.connect(
				func(event: InputEvent) -> void:
					var press := event as InputEventMouseButton
					if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
						_focus = control
						_burst_focused = false,
			)
	# A click focuses any button too (73d), so Tab goes on from it and Space presses it again.
	for button: Node in find_children("*", "TextureButton", true, false):
		if button is UiTab:
			continue
		var focused_button := button as TextureButton
		focused_button.gui_input.connect(
			func(event: InputEvent) -> void:
				var press := event as InputEventMouseButton
				if (
					press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT
					and not focused_button.disabled
				):
					_focus = focused_button
					_burst_focused = false,
		)
	for index: int in TABS.size():
		(get_node("Tabs/Tab%d" % index) as UiTab).chosen.connect(_on_tab_chosen)
	UiTab.pass_other_input(self)
	(get_node(^"OK") as TextureButton).pressed.connect(_confirm)
	(get_node(^"Cancel") as TextureButton).pressed.connect(_ask_save)
	(get_node(^"Close") as TextureButton).pressed.connect(_ask_save)
	_bind_burst_buttons()
	_bind_tool_tips()
	show_tab(0)


func _get_control(path: String) -> Control:
	return get_node_or_null(
		NodePath("%s/%s" % [path.get_base_dir().capitalize(), UiSceneBuilder.get_node_name(path.get_file())])
	)


## The controller's LB / RB (ui.md "Controller" 5): the next or previous tab, wrapping.
func cycle_tab(step: int) -> void:
	UiTab.play_sound(self)
	show_tab(posmod(tab + step, TABS.size()))


## A click on tab [param index] (the tab plays the tab sound): like any press in the window it drops the burst
## edit's focus.
func _on_tab_chosen(index: int) -> void:
	_burst_focused = false
	if index != tab:
		show_tab(index)


## Shows tab [param index] (its art, its controls; the tab strip's selected tab).
func show_tab(index: int) -> void:
	tab = index
	for other: int in TABS.size():
		(get_node("Tabs/Tab%d" % other) as UiTab).show_selected(other == index)
		(get_node(TABS[other].capitalize()) as CanvasItem).visible = other == index
	_tool_tip.visible = false
	# A tab switch drops the focus (CW keeps it on a hidden control; the RE's advice).
	_focus = null
	_burst_focused = false


## Whether [param control] takes the focus by a click: an enabled check, combo or slider.
static func _is_focusable(control: Control) -> bool:
	if control is UiCheckBox:
		return not (control as UiCheckBox).disabled
	if control is OptionsComboBox:
		return not (control as OptionsComboBox).disabled
	return control is UiSlider and not (control as UiSlider).disabled


## Whether Tab can move the focus to [param control]: a focusable control, the burst edit or an enabled button.
func _is_tab_stop(control: Control) -> bool:
	if control is TextureButton:
		return not (control as TextureButton).disabled
	return _is_focusable(control) or control == _get_control("game/edit:inarow")


## Moves the focus [param step] stops on, wrapping (Tab / Shift+Tab; 73d): OK, Cancel, Close, then the shown tab's
## enabled controls in creation (WZ) order, the burst edit and the + / − included. CW also walks the hidden tabs'
## controls; the clone keeps to the shown tab (the RE's advice). Nothing happens until a click has focused something.
func _cycle_focus(step: int) -> void:
	if _focus == null and not _burst_focused:
		return
	var order: Array[Control] = []
	for button_name: String in ["OK", "Cancel", "Close"]:
		order.append(get_node(button_name) as Control)
	for child: Node in get_node(TABS[tab].capitalize()).get_children():
		var control := child as Control
		if control != null and _is_tab_stop(control):
			order.append(control)
	var current: Control = _get_control("game/edit:inarow") if _burst_focused else _focus
	var at: int = order.find(current)
	at = (0 if step > 0 else order.size() - 1) if at < 0 else posmod(at + step, order.size())
	var edit: Control = _get_control("game/edit:inarow")
	_burst_focused = order[at] == edit
	_focus = null if _burst_focused else order[at]


## A key for the focused control (73d): a slider steps (Left / PageUp −1, Right / PageDown +1, Home, End), a combo
## opens (Left / Right / Down) and then moves and picks in its list (Up / Down / Enter); checks ignore keys. True
## when the key was used.
func _handle_focus_key(key: InputEventKey) -> bool:
	# Space presses a focused button (OK; Cancel / Close ask first; + / −).
	var button := _focus as TextureButton
	if button != null:
		if key.keycode == KEY_SPACE and not key.echo and not button.disabled:
			button.pressed.emit()
			return true
		return false
	var slider := _focus as UiSlider
	if slider != null:
		var steps: Dictionary[Key, int] = { KEY_LEFT: -1, KEY_PAGEUP: -1, KEY_RIGHT: 1, KEY_PAGEDOWN: 1 }
		if steps.has(key.keycode):
			slider.set_value(slider.value + steps[key.keycode], true)
		elif key.keycode == KEY_HOME:
			slider.set_value(0, true)
		elif key.keycode == KEY_END:
			slider.set_value(slider.positions - 1, true)
		else:
			return false
		return true
	var combo := _focus as OptionsComboBox
	if combo == null:
		return false
	if not combo.is_list_open():
		if key.keycode in [KEY_LEFT, KEY_RIGHT, KEY_DOWN]:
			combo.open_list()
			return true
		return false
	if key.keycode in [KEY_UP, KEY_DOWN]:
		combo.move_highlight(-1 if key.keycode == KEY_UP else 1)
	elif key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		combo.pick_highlight()
	else:
		return false
	return true


## The control's value from the options (the pending one when set).
func _get_value(key: String) -> int:
	return _pending.get(key, _options.get_value(key))


func _show_value(path: String, control: Control) -> void:
	var key: String = CONTROL_KEYS[path]
	if control is UiCheckBox:
		(control as UiCheckBox).checked = _get_value(key) != 0
	elif control is UiSlider:
		(control as UiSlider).set_value(_get_value(key))
	elif control is OptionsComboBox:
		var index: int = _get_value(key) - int(COMBO_OFFSETS.get(path, 0))
		if key == "resolution":
			_resolution_rows = _get_resolution_rows()
			var names := PackedStringArray()
			for row: Vector2i in _resolution_rows:
				names.append(get_resolution_name(row.x, row.y != 0))
			(control as OptionsComboBox).items.assign(names)
			index = _resolution_rows.find(Vector2i(_get_value("resolution"), _get_value("fullscreen")))
		(control as OptionsComboBox).set_index(index)
	elif control is UiText:
		(control as UiText).text = str(_get_value(key))
		_refresh_burst_buttons()


func _bind(path: String, control: Control) -> void:
	var key: String = CONTROL_KEYS[path]
	var live: bool = path.get_base_dir() in LIVE_TABS and key != "language"
	if control is UiCheckBox:
		var check: UiCheckBox = control
		check.clicked.connect(
			func() -> void:
				check.checked = not check.checked
				Sfx.play(self, "UI/BtMouseClick")
				_change(key, int(check.checked), live),
		)
	elif control is UiSlider:
		(control as UiSlider).value_changed.connect(
			func(value: int) -> void:
				_change(key, value, live),
		)
	elif control is OptionsComboBox:
		(control as OptionsComboBox).selected.connect(
			func(index: int) -> void:
				if key == "resolution":
					var row: Vector2i = _resolution_rows[index] if index < _resolution_rows.size() else Vector2i.ZERO
					_change("resolution", row.x, false)
					_change("fullscreen", row.y, false)
				else:
					_change(key, index + int(COMBO_OFFSETS.get(path, 0)), live),
		)
	elif control is UiText:
		control.gui_input.connect(_on_burst_input)


## Sets [param key] to [param value]: at once when [param live], else on OK.
func _change(key: String, value: int, live: bool) -> void:
	if live:
		_options.set_value(key, value)
		_options.apply()
	else:
		_pending[key] = value


func _bind_burst_buttons() -> void:
	for button_name: String in ["button_inarowUp", "button_inarowDown"]:
		var button: TextureButton = get_node_or_null("Game/" + button_name)
		if button == null:
			continue
		button.pressed.connect(
			func() -> void:
				_set_burst(_get_value("shot_count") + (1 if button_name.ends_with("Up") else -1)),
		)
		var tip: String = BURST_UP_TIP if button_name.ends_with("Up") else BURST_DOWN_TIP
		# Shown at once at the button's top-right corner; a disabled button shows none (73d).
		button.mouse_entered.connect(
			func() -> void:
				if not button.disabled:
					_show_tool_tip(tip, UiRects.global_rect(button)),
		)
		button.mouse_exited.connect(
			func() -> void:
				_tool_tip.visible = false,
		)


func _set_burst(count: int) -> void:
	_change("shot_count", clampi(count, BURST_MIN, BURST_MAX), true)
	var edit: UiText = _get_control("game/edit:inarow")
	if edit != null:
		edit.text = str(_get_value("shot_count"))
	_refresh_burst_buttons()


func _refresh_burst_buttons() -> void:
	var count: int = _get_value("shot_count")
	var up: TextureButton = get_node_or_null(^"Game/button_inarowUp")
	var down: TextureButton = get_node_or_null(^"Game/button_inarowDown")
	if up != null:
		up.disabled = count >= BURST_MAX
	if down != null:
		down.disabled = count <= BURST_MIN


## Typing into the burst count (2 digits): a click focuses it.
func _on_burst_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_burst_focused = true
		_focus = null


## The checks' and buttons' tooltips (73c).
func _bind_tool_tips() -> void:
	for path: String in ["graphic/check:vsync", "game/check:inarow", "game/check:auto"]:
		var control: Control = _get_control(path)
		var tip: String = str(layout.get_value(path + "/ToolTip", ""))
		if control == null or tip.is_empty():
			continue
		# The check's box is its lt–rb (the art sits at + (2, 1)).
		control.mouse_entered.connect(
			func() -> void:
				# The WZ text breaks its lines with a literal "\n", which the tooltip reads.
				_show_tool_tip(tip, Rect2(control.global_position - CHECK_OFFSET, CHECK_SIZE)),
		)
		control.mouse_exited.connect(
			func() -> void:
				_tool_tip.visible = false,
		)


## A tooltip box (margin 0) at [param box]'s top-right corner (73d: at once, not following the cursor).
func _show_tool_tip(text: String, box: Rect2) -> void:
	_tool_tip.show_box(text, Vector2(box.end.x, box.position.y), TOOL_TIP_MARGIN)


## OK: applies and saves every control (73d), unless the map refuses a new resolution (SP 4691: closes unsaved).
func _confirm() -> void:
	var resolution_changed: bool = (
		_pending.get("resolution", _options.get_value(GameOptions.RESOLUTION))
		!= _options.get_value(GameOptions.RESOLUTION)
		or _pending.get("fullscreen", _options.get_value(GameOptions.FULLSCREEN))
		!= _options.get_value(GameOptions.FULLSCREEN)
	)
	if resolution_changed and is_resolution_locked.call():
		_options.restore(_snapshot)
		notice_wanted.emit(RESOLUTION_LOCKED)
		_close()
		return
	# A mode the display can't show reverts the resolution, and the rest still saves (SP 4387).
	var chosen: Vector2i = ScreenResolution.RESOLUTIONS[
		clampi(
			int(_pending.get("resolution", _options.get_value(GameOptions.RESOLUTION))),
			0,
			ScreenResolution.RESOLUTIONS.size() - 1,
		)
	]
	if resolution_changed and not _fits_display(chosen):
		var full_screen: bool = int(_pending.get("fullscreen", _options.get_value(GameOptions.FULLSCREEN))) != 0
		notice_wanted.emit(UNSUPPORTED_MODE % [chosen.x, chosen.y, FULL_SCREEN_MODE if full_screen else WINDOWED_MODE])
		_pending.erase("resolution")
		_pending.erase("fullscreen")
	var display_changed: bool = _pending.keys().any(
		func(key: String) -> bool:
			return key in DISPLAY_KEYS and _pending[key] != _options.get_value(key),
	)
	for key: String in _pending:
		_options.set_value(key, _pending[key])
	_options.apply()
	if display_changed:
		_options.apply_display()
	_options.save()
	_close()


## Cancel: the options as they were when the window opened.
func _cancel() -> void:
	_options.restore(_snapshot)
	_close()


func _ask_save() -> void:
	question_wanted.emit(SAVE_QUESTION, _confirm, _cancel)


func _close() -> void:
	closed.emit()
	queue_free()


## A drag step moves the window with the cursor, unsnapped.
func _get_drag_position(motion: InputEventMouseMotion, grab: Vector2) -> Vector2:
	return (position + motion.position - grab).floor()


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_burst_focused = false
			try_start_drag(button.position)
		else:
			end_drag()
		accept_event()
		return
	drag_to(event as InputEventMouseMotion)


## The HUD's topmost modal is now [param top] ([signal DialogHost.top_modal_changed]).
func on_top_modal_changed(top: Control) -> void:
	is_top_modal = top == self


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or not is_visible_in_tree():
		return
	# Only the topmost modal takes keys (a question over the window has its own).
	if not is_top_modal:
		return
	get_viewport().set_input_as_handled()
	if key.keycode == KEY_TAB and not key.echo:
		_cycle_focus(-1 if key.shift_pressed else 1)
		return
	if _focus != null and is_instance_valid(_focus) and _handle_focus_key(key):
		return
	if key.echo:
		return
	if _burst_focused and _handle_burst_key(key):
		return
	if key.keycode == KEY_ESCAPE:
		_cancel()
	elif key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_confirm()


func _handle_burst_key(key: InputEventKey) -> bool:
	var edit: UiText = _get_control("game/edit:inarow")
	if edit == null:
		return false
	if key.keycode == KEY_BACKSPACE:
		edit.text = edit.text.left(-1)
	elif key.unicode >= 0x30 and key.unicode <= 0x39 and edit.text.length() < 2:
		edit.text += char(key.unicode)
	else:
		return false
	# An empty field counts as 5 (73c); the buttons follow the typed count.
	var count: int = int(edit.text) if not edit.text.is_empty() else 5
	if count >= BURST_MIN and count <= BURST_MAX:
		_change("shot_count", count, true)
	_refresh_burst_buttons()
	return true
