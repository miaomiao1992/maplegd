## The NPC script dialog (ui/npc_dialog.gd, NpcDialog.tscn) per dialog type
## (npcs.md "Script dialogs"): Say with Prev / Next, a last Say page (OK),
## Yes / No, Accept, a menu, the text and number inputs, and a text long
## enough to scroll; the text fully revealed, with the speaker's portrait and
## name tag, the type's buttons and the dialog's height.
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
## Raymond (Henesys' general store): a one-frame portrait, so the look
## doesn't depend on time.
const NPC: int = 232
const GREETING: String = (
	"Hello, #b#h ##k! Welcome to #bHenesys#k.\r\n" + "I sell #rpotions#k and other things you need on your travels."
)
const MENU: String = (
	"What would you like to do?\r\n" + "#L0##bBuy something#l\r\n#L1##bSell something#l\r\n#L2##bJust looking#k#l"
)
## Type → [snapshot name, text, extra].
const CASES: Array[Array] = [
	["say_next", NpcDialogs.SAY, GREETING, { "prev": false, "next": true }],
	["say_prev_next", NpcDialogs.SAY, GREETING, { "prev": true, "next": true }],
	["say_last", NpcDialogs.SAY, GREETING, { "prev": true, "next": false }],
	["yes_no", NpcDialogs.YES_NO, "Do you want to go to #bEllinia#k?", { }],
	["accept", NpcDialogs.ACCEPT, "Will you help me collect #r10 Snail Shells#k?", { }],
	["menu", NpcDialogs.ASK_MENU, MENU, { }],
	["ask_text", NpcDialogs.ASK_TEXT, "What is your name?", { "default": "Maple", "min": 4, "max": 12 }],
	["ask_number", NpcDialogs.ASK_NUMBER, "How many?", { "default": 5, "min": 1, "max": 100 }],
]

var _saved_position: Variant


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


func before_each() -> void:
	_saved_position = NpcDialog.saved_position
	NpcDialog.saved_position = null


func after_each() -> void:
	NpcDialog.saved_position = _saved_position


## The dialog in the tree with its text fully revealed (as a click does).
func _open(type: int, text: String, extra: Dictionary) -> NpcDialog:
	var dialog: NpcDialog = NpcDialog.create(NPC, type, text, extra, { "name": "Tester" })
	await UiFixtures.show(self, dialog)
	for view: Node in dialog.find_children("*", "DialogTextView", true, false):
		(view as DialogTextView).reveal_all()
	await wait_process_frames(1)
	return dialog


func test_portrait_has_one_frame() -> void:
	var stand: SpriteAnimationData = Assets.npc(NPC).get_animation(&"stand")
	assert_eq(stand.frames.size(), 1, "precondition for stable snapshots")


func test_every_type_look() -> void:
	for case: Array in CASES:
		var dialog: NpcDialog = await _open(case[1], case[2], case[3])
		assert_eq(dialog.type, case[1])
		var summary: String = "size %dx%d\n" % [dialog.size.x, dialog.size.y]
		assert_snapshot("ui/npc_dialog/" + case[0], summary + UiHelpers.summarize(dialog))
		dialog.queue_free()


func test_name_tag_shows_the_npc() -> void:
	var dialog: NpcDialog = await _open(NpcDialogs.SAY, GREETING, { "next": true })
	assert_true(UiHelpers.shows_text(dialog, "Raymond"))


func test_long_text_scrolls() -> void:
	var lines: PackedStringArray = []
	for index: int in 30:
		lines.append("Line %d of a very long story about Maple Island." % (index + 1))
	var dialog: NpcDialog = await _open(NpcDialogs.SAY, "\r\n".join(lines), { "next": true })
	var summary: String = "size %dx%d\n" % [dialog.size.x, dialog.size.y]
	assert_snapshot("ui/npc_dialog/say_scrolled", summary + UiHelpers.summarize(dialog))


func test_saved_place_types() -> void:
	# CreateAndPlace_q: Say, Yes / No, Accept and menus open where the last
	# closed; the inputs always centered.
	for type: int in [NpcDialogs.SAY, NpcDialogs.YES_NO, NpcDialogs.ACCEPT, NpcDialogs.ASK_MENU]:
		assert_true(NpcDialog.is_placed_by_save(type), "type %d" % type)
	for type: int in [NpcDialogs.ASK_TEXT, NpcDialogs.ASK_NUMBER]:
		assert_false(NpcDialog.is_placed_by_save(type), "type %d" % type)


## Param 0x10 (RE 2026-10-28): the player speaks on the left: their avatar's still stand frame facing right with its
## feet on x 80, their name on the bar, no NPC portrait, and an Accept dialog's Start / Later.
func test_the_player_speaks_with_param_0x10() -> void:
	var look: Array = [["", 2000], ["", 12000], ["Face", 20000], ["Hair", 30000], ["Coat", 1040002], ["Pants", 1060002]]
	var extra: Dictionary = { "param": NpcDialogs.PARAM_PLAYER_LEFT }
	var dialog: NpcDialog = NpcDialog.create(
		NPC,
		NpcDialogs.ACCEPT,
		"Shall I head to Henesys?",
		extra,
		{ "name": "Tester", "look": look },
	)
	await UiFixtures.show(self, dialog)
	var avatar: Avatar = dialog.get_node(NpcDialog.PLAYER_AVATAR)
	assert_true(avatar.visible, "the player's avatar")
	assert_false((dialog.get_node(NpcDialog.PORTRAIT) as CanvasItem).visible, "no NPC portrait")
	assert_eq(avatar.position.x, float(NpcDialog.PORTRAIT_X))
	assert_lt(avatar.scale.x, 0.0, "facing right, toward the text")
	assert_eq((dialog.get_node(NpcDialog.NAME_TAG) as Control).position.y, avatar.position.y, "the bar on the feet")
	assert_true(UiHelpers.shows_text(dialog, "Tester"))
	assert_false(UiHelpers.shows_text(dialog, "Raymond"))
	assert_true((dialog.get_node(^"Start") as CanvasItem).visible, "Start / Later")
	assert_false((dialog.get_node(^"Accept") as CanvasItem).visible)


## A word split across runs ("#t…#" then "...", "#b…#k" then ",") breaks whole: the start of the word goes to the
## next line with the rest (the user's choice, 2026-10-29).
func test_a_word_across_runs_breaks_whole() -> void:
	for text: String in [
		"You're back... and with the pieces of #t4031007#... Thank you so much.",
		"It's a #rjournal#k. Whoever wrote it walked all of #bVictoria Island#k, back when half of it didn't have a name.",
	]:
		var laid: Dictionary = DialogText.layout(
			text,
			NpcDialog.LAYOUT_WIDTH,
			NpcDialog.MARGIN,
			DialogText.DEFAULT_COLOR,
			{ "npc_layout": true },
		)
		var line_starts: Dictionary = { }
		for piece: DialogText.Piece in laid["pieces"]:
			if piece.kind == DialogText.Kind.TEXT and not line_starts.has(piece.rect.position.y):
				line_starts[piece.rect.position.y] = piece.text
		for start: String in line_starts.values():
			assert_false(start.begins_with(".") or start.begins_with(","), "a line starts \"%s\" (%s)" % [start, text])


## Param 0x02 (the player on the right) and 0x04 (the NPC on the right) flip the layout (ui-drawing.md "The NPC
## dialog"; live: the Adventurer's Journal, Jay, Mong from Kong): the speaker on x 450, the text at x 23, Prev / Next
## 130 px left, the it / ic / is frame.
func test_the_speaker_on_the_right() -> void:
	var look: Array = [["", 2000], ["", 12000], ["Face", 20000], ["Hair", 30000]]
	var extra: Dictionary = { "param": NpcDialogs.PARAM_PLAYER_RIGHT, "prev": true, "next": true }
	var dialog: NpcDialog = NpcDialog.create(NPC, NpcDialogs.SAY, "Hello.", extra, { "name": "Tester", "look": look })
	await UiFixtures.show(self, dialog)
	var avatar: Avatar = dialog.get_node(NpcDialog.PLAYER_AVATAR)
	assert_eq(avatar.position.x, float(NpcDialog.RIGHT_PORTRAIT_X))
	assert_eq(avatar.scale.x, 1.0, "facing left, toward the text")
	var normal: NpcDialog = NpcDialog.create(NPC, NpcDialogs.SAY, "Hello.", { "prev": true, "next": true }, { })
	await UiFixtures.show(self, normal)
	var next: Control = dialog.get_node(^"Next")
	assert_eq(next.position.x, (normal.get_node(^"Next") as Control).position.x - NpcDialog.RIGHT_BUTTON_SHIFT)
	var top: TiledTextureRect = dialog.get_node(^"Top")
	assert_ne(top.texture, (normal.get_node(^"Top") as TiledTextureRect).texture, "the it frame")
	var npc_right: NpcDialog = NpcDialog.create(
		NPC,
		NpcDialogs.SAY,
		"Hello.",
		{ "param": NpcDialogs.PARAM_NPC_RIGHT },
		{ },
	)
	await UiFixtures.show(self, npc_right)
	assert_true((npc_right.get_node(NpcDialog.PORTRAIT) as CanvasItem).visible)
	assert_gt((npc_right.get_node(NpcDialog.PORTRAIT) as Control).position.x, 300.0, "the NPC on the right")


## Text just past 240 px (less than two 8-px steps over) grows the dialog instead of cutting its last row; more
## gets the scroll bar at 240 (the user, 2026-10-29: Rina's menu with "Looking for the Red Cape" lost its row).
func test_text_just_past_the_limit_grows_the_dialog() -> void:
	var npc: NpcData = Assets.npc(201)
	var header: String = str(npc.dialog_lines.get("d0", "")) + QuestDialogs.TURN_IN_HEADER
	for case: Array in [[10120, false], [506002, true]]:
		var text: String = header + QuestDialogs.QUEST_LINE % [
			0,
			QuestDialogs._quest_label(case[0]) + QuestDialogs.COMPLETE_SUFFIX,
		]
		var dialog: NpcDialog = NpcDialog.create(201, NpcDialogs.ASK_MENU, text, { })
		add_child_autofree(dialog)
		var bar: CanvasItem = dialog.get_node(NpcDialog.SCROLL_BAR)
		assert_eq(bar.visible, case[1], str(case[0]))
		var view: Control = dialog._text_view()
		var laid: Dictionary = DialogText.layout(
			text,
			NpcDialog.LAYOUT_WIDTH,
			NpcDialog.MARGIN,
			DialogText.DEFAULT_COLOR,
			{ "npc_layout": true },
		)
		if not case[1]:
			assert_gt(view.size.y, float(laid["height"]) - 2.0 * NpcDialog.CLIP_INSET, "the whole text shows")


## Left / Right step through the buttons in the order the client makes them, not by x, wrapping (npcs.md Script
## dialogs 8; the user, live 2026-11-02).
func test_arrow_keys_follow_the_creation_order() -> void:
	var cases: Array = [
		[NpcDialogs.SAY, { "next": true }, ["Next", "Close"]],
		[NpcDialogs.SAY, { "prev": true, "next": true }, ["Prev", "Next", "Close"]],
		[NpcDialogs.YES_NO, { }, ["Yes", "No", "Close"]],
		[NpcDialogs.ASK_MENU, { }, ["Close", "Next"]],
	]
	for case: Array in cases:
		var dialog: NpcDialog = await _open(case[0], "Hello", case[1])
		var order: Array = case[2]
		dialog.call(&"_move_focus", 1)
		assert_eq(String(dialog._focused.name), order[0], "first Right: the first")
		dialog.call(&"_move_focus", 1)
		assert_eq(String(dialog._focused.name), order[1])
		dialog._focused = null
		dialog.call(&"_move_focus", -1)
		assert_eq(String(dialog._focused.name), order[-1], "first Left: the last")
		dialog.call(&"_move_focus", -1)
		assert_eq(String(dialog._focused.name), order[-2])
		dialog.queue_free()
