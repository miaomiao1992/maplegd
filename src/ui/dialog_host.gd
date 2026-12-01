## The HUD's modal dialogs (notices, Yes / No, number and name prompts, the megaphone dialogs, NPC script dialogs),
## each over its own [ModalBlocker] in the Modals layer, and the revive window. While a modal is up the character
## takes no keys ([method is_modal_open]).
class_name DialogHost
extends RefCounted

## A notice or other modal is about to show (it ends Picture Mode).
signal opening
## An NPC dialog opened: a dragged item is let go.
signal holds_released
## The topmost modal changed ([param top] is its dialog, null when none is up): only it takes keys.
signal top_modal_changed(top: Control)

## The Modals layer the blockers go in, the Windows layer (the revive window) and the HUD's root (its size, the
## sounds).
var layer: Control
var windows: Control
var root: Control
## The key router (an NPC dialog's NPC Chat key) and the exclusive request gate (the revive window's town button).
var key_router: KeyRouter
var exclusive_gate: ExclusiveGate
## The NPC script dialog showing, if any.
var npc_dialog: NpcDialog
var revive_window: ReviveWindow
## The open modal dialogs' blockers (notices, Yes / No; not the NPC dialog's).
var _modals: Array[ModalBlocker] = []
## The open megaphone dialog, closed when its line goes out.
var _megaphone_dialog: MegaphoneDialog


func _init(modal_layer: Control, windows_layer: Control, hud_root: Control) -> void:
	layer = modal_layer
	windows = windows_layer
	root = hud_root


## Shows [param dialog] modal, centered over a click blocker. A dialog with an [code]on_top_modal_changed[/code]
## method hears when it stops or starts being the topmost modal.
func show_modal(dialog: Control) -> void:
	# Any notice or Yes / No ends Picture Mode.
	opening.emit()
	# A notice or yes / no dialog plays DlgNotice (audio.md 11).
	if dialog is NoticeDialog:
		Sfx.play(root, "UI/DlgNotice")
	if dialog.has_method(&"on_top_modal_changed"):
		top_modal_changed.connect(Callable(dialog, &"on_top_modal_changed"))
	_modals.append(_open_blocker(dialog, true))


## Asks for a number in a modal [NumberDialog] centered on the screen; [param on_value] gets the answer (nothing
## when canceled).
func ask_number(
	prompt: String,
	default: int,
	low: int,
	high: int,
	on_value: Callable,
	digits: int = NumberDialog.MAX_DIGITS,
) -> void:
	var dialog := NumberDialog.ask(prompt, default, low, high, digits)
	dialog.confirmed.connect(on_value)
	dialog.notice_wanted.connect(show_notice)
	show_modal(dialog)


## Opens the megaphone dialog (the super's with its whisper box); [param on_text] gets the text and the whisper
## choice.
func ask_megaphone(is_super: bool, on_text: Callable) -> void:
	var dialog := MegaphoneDialog.ask(is_super)
	dialog.confirmed.connect(on_text)
	dialog.notice_wanted.connect(show_notice)
	show_modal(dialog)
	_megaphone_dialog = dialog


## The megaphone sent: its dialog closes (a refused send keeps it open).
func close_megaphone_dialog() -> void:
	if is_instance_valid(_megaphone_dialog):
		_megaphone_dialog.queue_free()
	_megaphone_dialog = null


## Asks for a name with [param prompt] in a modal [NamePromptDialog]; [param on_name] gets the trimmed entry.
func ask_name(prompt: String, on_name: Callable) -> void:
	var dialog := NamePromptDialog.ask(prompt)
	dialog.confirmed.connect(on_name)
	show_modal(dialog)


## Asks [param prompt] for free text up to [param limit] characters (no name memory); [param on_text] gets it trimmed.
func ask_text(prompt: String, limit: int, on_text: Callable) -> void:
	var dialog := NamePromptDialog.ask(prompt)
	dialog.text_limit = limit
	dialog.remembers = false
	dialog.confirmed.connect(on_text)
	show_modal(dialog)


## Shows [param text] in a modal [NoticeDialog] centered on the screen.
func show_notice(text: String) -> void:
	show_modal(NoticeDialog.show_text(text))


## Asks [param text] in a modal yes / no [NoticeDialog]; [param on_yes] runs on Yes, [param on_no] on No.
func ask_yes_no(text: String, on_yes: Callable, on_no: Callable = Callable()) -> void:
	var dialog := NoticeDialog.ask_yes_no(text)
	dialog.answered.connect(
		func(yes: bool) -> void:
			if yes:
				on_yes.call()
			elif on_no.is_valid():
				on_no.call(),
	)
	show_modal(dialog)


## Shows an NPC script dialog over a screen-wide blocker (modal; one at a time: another arriving while one is open
## is ignored, npcs.md "Script dialogs" 1), letting go of a dragged item. Say / YesNo / Accept / Menu open where the
## last of them closed, kept on the screen; the rest centered at (W / 2 − ⌊w / 2⌋, H / 2 − ⌊h / 2⌋).
## [param on_answer] gets (type, answer).
func show_npc_dialog(dialog: NpcDialog, on_answer: Callable) -> void:
	if is_npc_dialog_open():
		dialog.free()
		return
	npc_dialog = dialog
	dialog.answered.connect(on_answer)
	dialog.notice_wanted.connect(show_notice)
	dialog.is_npc_chat_key = func(key: InputEventKey) -> bool:
		return key_router.is_bound_to(key, KeyMapData.Type.ACTION, KeyMapData.ACTION_NPC_CHAT)
	holds_released.emit()
	_open_blocker(dialog, false)
	var screen: Vector2 = root.size
	var centered: Vector2 = (screen / 2.0).floor() - (dialog.size / 2.0).floor()
	if NpcDialog.is_placed_by_save(dialog.type) and NpcDialog.saved_position != null:
		var saved: Vector2 = NpcDialog.saved_position
		dialog.position = Vector2(
			clampf(saved.x, 0.0, maxf(screen.x - dialog.size.x, 0.0)),
			clampf(saved.y, 0.0, maxf(screen.y - dialog.size.y, 0.0)),
		)
	else:
		dialog.position = centered


func is_npc_dialog_open() -> bool:
	return is_instance_valid(npc_dialog) and not npc_dialog.is_queued_for_deletion()


## Closes the NPC dialog without answering (a map change).
func close_npc_dialog() -> void:
	if is_instance_valid(npc_dialog):
		npc_dialog.queue_free()
	npc_dialog = null


## Whether a notice or Yes / No dialog is open (they run modally, so the field gets no keys).
func is_modal_open() -> bool:
	for index: int in range(_modals.size() - 1, -1, -1):
		if not is_instance_valid(_modals[index]) or _modals[index].is_queued_for_deletion():
			_modals.remove_at(index)
	return not _modals.is_empty()


## Whether a modal's blocker is still listed (one closing this frame counts; [method is_modal_open] drops those).
func has_modals() -> bool:
	return not _modals.is_empty()


## Whether [param control] is a modal's blocker (not a window: the controller confirms the dialog over it).
func is_blocker(control: Control) -> bool:
	return control in _modals


## The newest modal's dialog (the Options window opens as one), or null.
func get_top_dialog() -> Node:
	if not _modals.is_empty() and is_instance_valid(_modals[-1]) and _modals[-1].get_child_count() > 0:
		return _modals[-1].get_child(0)
	return null


## Opens the revive window (decomp/spec/field.md "Death and revive"; not modal), unless it is open. Its town button
## calls [param on_town] when the exclusive gate lets the request out (then it closes).
func show_revive(on_the_spot: bool, on_town: Callable) -> void:
	opening.emit()
	if is_instance_valid(revive_window):
		return
	revive_window = ReviveWindow.create(on_the_spot)
	windows.add_child(revive_window)
	WindowPlacement.register(revive_window)
	revive_window.position = ((root.size - revive_window.size) / 2.0).floor()
	revive_window.town_pressed.connect(
		func() -> void:
			if exclusive_gate.begin(true):
				on_town.call()
				close_revive(),
	)


func close_revive() -> void:
	if is_instance_valid(revive_window):
		revive_window.queue_free()
	revive_window = null


## Puts [param dialog] over a new blocker; the topmost modal changes as it comes and goes.
func _open_blocker(dialog: Control, centered: bool) -> ModalBlocker:
	var blocker := ModalBlocker.open(layer, dialog, centered)
	blocker.tree_exited.connect(_tell_top_modal)
	_tell_top_modal()
	return blocker


## Tells the dialogs which modal is on top: the last blocker in the layer still open.
func _tell_top_modal() -> void:
	if not is_instance_valid(layer) or not layer.is_inside_tree():
		return
	var top: Control = null
	for index: int in range(layer.get_child_count() - 1, -1, -1):
		var blocker := layer.get_child(index) as ModalBlocker
		if blocker != null and blocker.is_open():
			top = blocker.dialog
			break
	top_modal_changed.emit(top)
