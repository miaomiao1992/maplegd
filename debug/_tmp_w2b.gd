## Wave 2B render check (throwaway): builds one window in a state and saves one capture.
## Usage: godot --path . res://debug/_tmp_w2b.tscn -- <window> <case> <out.png>
extends Node

var viewport: SubViewport


func _ready() -> void:
	Assets.root = "res://assets_cw"
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var window: String = args[0]
	var case: int = int(args[1])
	var out: String = args[2]
	viewport = SubViewport.new()
	viewport.size = Vector2i(800, 600)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	add_child(viewport)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.3, 0.5, 0.4)
	backdrop.size = Vector2(800, 600)
	viewport.add_child(backdrop)
	await call(window, case)
	for index: int in 4:
		await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png(out)
	print("saved ", out)
	get_tree().quit()


func side(case: int) -> void:
	var view := SideMessages.new()
	view.position = Vector2(400, 300)
	viewport.add_child(view)
	view.set_process(false)
	var colors: Array[Color] = [Color.WHITE, SideMessages.EXP_COLOR, Color(0.5, 1, 0.5)]
	var lines: int = [3, 6, 8, 8, 8][case]
	for index: int in lines:
		view.add_line("You have gained %d mesos (line %d) ijgyq" % [index * 37, index], colors[index % 3])
		view.call("_process", [0.4, 0.9, 0.55, 1.3, 0.2][case])
	if case == 3:
		view.call("_process", 2.0)
	if case == 4:
		view.add_line("short", Color.WHITE, 1000.0)
		view.call("_process", 0.5)
		view.add_line("A very long line that is wider than the strip itself and must be cut on the left side ok")


## Waits until the clock is at the middle of frame [param frame] of quest icon [param icon], then redraws.
func _quest_at(window: QuestWindow, icon: String, frame: int) -> void:
	var animation: SpriteAnimationData = Assets.ui_layout("Quest").get_animation("Quest/icon/" + icon)
	var total: int = 0
	var center: int = 0
	for index: int in animation.frames.size():
		if index == frame:
			center = total + int(animation.frames[index].delay / 2.0)
		total += animation.frames[index].delay
	while absi(Time.get_ticks_msec() % total - center) > 5:
		OS.delay_usec(200)
	window.redraw()
	await get_tree().process_frame
	window.set_process(false)


func _quest_click(window: QuestWindow, at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = button
		click.pressed = pressed
		click.position = at
		window.call("_gui_input", click)


func quest(case: int) -> void:
	viewport.size = Vector2i(1000, 700)
	var quests := ClientQuests.new()
	quests.context.level = 30
	quests.context.job = 110
	quests.context.map_id = 10001000
	quests.records.apply(10009, QuestRecords.State.STARTED, "")
	quests.records.apply(10000, QuestRecords.State.COMPLETED, 0)
	var window: QuestWindow = QuestWindow.create(quests)
	window.text_context = func() -> Dictionary:
		return { "name": "Tester" }
	window.in_helper = func(quest_id: int) -> bool:
		return quest_id == 10009
	window.can_add_to_helper = func(_quest_id: int) -> bool:
		return true
	viewport.add_child(window)
	await get_tree().process_frame
	await get_tree().process_frame
	window.set_process(false)
	window.position = Vector2(10, 10)
	var icon: String = "icon5"
	var frame: int = 0
	match case:
		0:
			frame = 0
		1:
			frame = 2
		2:
			frame = 4
		3:
			for step: int in 5:
				_quest_click(window, Vector2(100, 100), MOUSE_BUTTON_WHEEL_DOWN)
			frame = 1
		4, 5:
			window.cycle_tab(1)
			icon = "icon8"
			frame = 1 if case == 4 else 7
		6:
			window.cycle_tab(2)
		7:
			window.show_quest_detail(10009)
			icon = "icon8"
			frame = 3
		8:
			_quest_click(window, Vector2(100, 60))
			frame = 3
		9:
			_quest_click(window, Vector2(100, 53 + 21 * 3 + 5))
			frame = 1
		10:
			window.cycle_tab(1)
			_quest_click(window, Vector2(100, 53 + 21 * 1 + 5))
			icon = "icon3"
			frame = 2
		11:
			_quest_click(window, Vector2(100, 53 + 21 * 1 + 5))
			frame = 2
	window.set_process(true)
	await get_tree().process_frame
	await get_tree().process_frame
	if case >= 12:
		# Driven by the window's own processing: wait for the frame's middle, then one processed frame.
		var center: int = 90 * (case - 12) + 45
		while absi(Time.get_ticks_msec() % 4360 - center) > 3:
			OS.delay_usec(200)
		await get_tree().process_frame
		await get_tree().process_frame
		window.set_process(false)
		return
	window.set_process(false)
	await _quest_at(window, icon, frame)


func minimap(case: int) -> void:
	var maps: Array[int] = [10001000, 10001000, 10001000, 10002000, 10002000, 10000020, 10001000, 10001000]
	var states: Array[int] = [0, 1, 2, 0, 1, 0, 0, 0]
	var users: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(-3000, 0),
		Vector2i(0, 0),
		Vector2i(0, -2000),
		Vector2i(100, 900),
		Vector2i(-500, 300),
		Vector2i(2500, 200),
		Vector2i(800, 100),
	]
	var window: MinimapWindow = MinimapWindow.create()
	window.set_state(states[case] as MinimapWindow.State)
	var user: Array[Vector2i] = [users[case]]
	window.get_user_position = func() -> Vector2i:
		return user[0]
	var others: Array = [["another", users[case] + Vector2i(150, 0)], ["party", users[case] + Vector2i(-200, 50)]]
	window.get_others = func() -> Array:
		return others
	if case == 5:
		var quests := ClientQuests.new()
		quests.context.level = 30
		quests.context.job = 110
		quests.context.map_id = maps[case]
		window.quests = quests
	viewport.add_child(window)
	window.position = Vector2(20, 20)
	await get_tree().process_frame
	window.set_map(Assets.map(maps[case]))
	await get_tree().process_frame
	if case >= 6:
		# The character and the others move; the markers follow on the 4th tick.
		for step: int in 7:
			user[0] += Vector2i(-180, 30)
			others = [["another", user[0] + Vector2i(40, -60)], ["friend", user[0] + Vector2i(-90, 0)]]
			if case == 7 and step == 3:
				others.append(["another", user[0] + Vector2i(10, 10)])
			window.tick()
			await get_tree().process_frame
	window.position = Vector2(20, 20)


func _chat_lines(chat: ChatLog, from: int, count: int) -> void:
	var samples: Array = [
		[0, "Tester : hello there everyone", { }],
		[6, "You have lost 120 EXP.", { }],
		[
			13,
			"Shouter : this is a megaphone line with a badge that goes on long enough to wrap around",
			{ "channel": 4, "whisper": true },
		],
		[
			15,
			"Seller : selling [Red Potion] cheap, whisper me now",
			{ "channel": 0, "whisper": false, "span": "[Red Potion]", "item": { "item_id": 2000000, "data": { } } },
		],
		[
			1,
			"Friend>> psst, a whisper that is rather long and certainly needs to wrap onto the next row of the chat",
			{ },
		],
		[
			37,
			"Crier : the [Blue Potion] line [Blue Potion] twice",
			{ "channel": 11, "whisper": true, "span": "[Blue Potion]" },
		],
		[10012, "A system notice line", { }],
		[
			7,
			"averyveryverylongwordwithoutanyspacesatallthatmustbreakmidwordbecauseitislongerthantheentirerowwidthok",
			{ },
		],
	]
	for index: int in count:
		var sample: Array = samples[(from + index) % samples.size()]
		chat.lines.append(
			[sample[0], "%d %s" % [from + index, sample[1]], "[%02d:%02d]" % [(from + index) % 24, 7], sample[2]]
		)
		chat.changed.emit()


func _chat_event(view: Control, event: InputEvent) -> void:
	view.call("_gui_input", event)


func _chat_motion(view: Control, at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	_chat_event(view, motion)


func _chat_button(view: Control, at: Vector2, button: MouseButton, pressed: bool) -> void:
	var click := InputEventMouseButton.new()
	click.position = at
	click.button_index = button
	click.pressed = pressed
	_chat_event(view, click)


func chatlog(case: int) -> void:
	GameOptions.config_path = "user://_tmp_w2b_none.cfg"
	GameOptions.instance = null
	if case in [1, 2, 6, 7]:
		GameOptions.get_options().set_value(GameOptions.CHAT_TIMESTAMP, 1)
	var holder := Control.new()
	holder.position = Vector2(100, 400)
	viewport.add_child(holder)
	var view := ChatLogView.new()
	var background: SpriteData = Assets.ui_layout("StatusBar").get_canvas("chat/canvas:chatbackgrnd1")
	view.background = background.texture
	view.position = Vector2(4, 7 - view.size.y)
	view.build()
	holder.add_child(view)
	var chat := ChatLog.new()
	view.chat_log = chat
	_chat_lines(chat, 0, [6, 20, 20, 3, 3, 3, 10, 30, 12, 2][case])
	if case == 9:
		# Past 500 lines of one type the chat trims itself to a new array.
		for index: int in 505:
			chat.add_line("trim line %d" % index, 0 if index % 7 else 6)
		_chat_button(view, Vector2(100, 40), MOUSE_BUTTON_WHEEL_UP, true)
	await get_tree().process_frame
	match case:
		2:
			for step: int in 3:
				_chat_button(view, Vector2(100, 40), MOUSE_BUTTON_WHEEL_UP, true)
		3:
			_chat_motion(view, Vector2(200, 15))
		4:
			_chat_button(view, Vector2(200, 15), MOUSE_BUTTON_LEFT, true)
			_chat_motion(view, Vector2(200, -100))
		5:
			_chat_button(view, Vector2(200, 15), MOUSE_BUTTON_LEFT, true)
			_chat_motion(view, Vector2(200, -100))
			_chat_button(view, Vector2(200, -100), MOUSE_BUTTON_LEFT, false)
			await get_tree().process_frame
			_chat_lines(chat, 3, 9)
		6:
			# Lines arrive while at the end, then while scrolled up.
			await get_tree().process_frame
			_chat_lines(chat, 10, 4)
			await get_tree().process_frame
			_chat_button(view, Vector2(100, 40), MOUSE_BUTTON_WHEEL_UP, true)
			_chat_lines(chat, 14, 3)
			_chat_motion(view, Vector2(200, 30))
		7:
			# Message Time switched off after the lines came in.
			_chat_button(view, Vector2(100, 40), MOUSE_BUTTON_WHEEL_UP, true)
			GameOptions.get_options().set_value(GameOptions.CHAT_TIMESTAMP, 0)
			GameOptions.get_options().apply()
			_chat_lines(chat, 30, 2)
		8:
			_chat_motion(view, Vector2(200, 15))
			_chat_motion(view, Vector2(200, 40))
			_chat_lines(chat, 12, 1)
			view.call("set_height", 200)
			_chat_lines(chat, 13, 2)


func _type(input: Control, text: String) -> void:
	for code: int in text.to_utf32_buffer().to_int32_array():
		var key := InputEventKey.new()
		key.pressed = true
		key.unicode = code
		key.keycode = KEY_A
		input.call("_handle_key", key)


func _press(input: Control, keycode: Key) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = keycode
	input.call("_handle_key", key)


func chatinput(case: int) -> void:
	var holder := Control.new()
	holder.position = Vector2(100, 300)
	holder.size = Vector2(500, 40)
	viewport.add_child(holder)
	var back := ColorRect.new()
	back.color = Color(0.9, 0.9, 0.85)
	back.size = Vector2(420, 16)
	holder.add_child(back)
	var input := ChatInput.new()
	input.position = Vector2(4, 2)
	input.size = Vector2(400, 13)
	holder.add_child(input)
	await get_tree().process_frame
	# Keys arrive before the frame's processing, as input does.
	await get_tree().physics_frame
	input.open()
	match case:
		0:
			_type(input, "Hello, typing at the start; caret on")
		1:
			_type(input, "Hello, typing at the start; caret off")
			await get_tree().create_timer(0.75).timeout
		2:
			_type(input, "This line is long enough to scroll the box to keep the caret in view WWWWWWWW")
		3:
			_type(input, "This line is long enough to scroll the box to keep the caret in view WWWWWWWW")
			_press(input, KEY_HOME)
			_type(input, "ti")
			await get_tree().create_timer(1.25).timeout
		4:
			_type(input, "erase from the middle tt")
			for step: int in 6:
				_press(input, KEY_LEFT)
			_press(input, KEY_BACKSPACE)
			_press(input, KEY_DELETE)
			await get_tree().create_timer(0.6).timeout
		5:
			_type(input, "closed box")
			_press(input, KEY_ESCAPE)
			input.shown_unfocused = true
		6:
			await get_tree().create_timer(0.3).timeout
			await get_tree().physics_frame
			_type(input, "x")
			await get_tree().create_timer(0.3).timeout
			await get_tree().physics_frame
			_type(input, "y")
			await get_tree().create_timer(0.35).timeout


func _final_attack_skill() -> int:
	for job: int in [1101, 1201, 1301, 3101, 3201, 1100, 1200, 1300, 3100, 3200]:
		for index: int in 12:
			var skill: SkillData = Assets.skill(job * 1000 + index)
			if skill != null and skill.is_final_attack():
				return skill.id
	return 0


func keyslot(case: int) -> void:
	# The Final Attack outline's loop runs on frame deltas: frozen so runs compare.
	Engine.time_scale = 0.0
	var stats := CharacterStats.new()
	stats.skills = { 1001000: 1, 1001001: 1, 1001002: 1, 1101000: 1, 1101001: 1, 1101002: 1, 2001000: 1 }
	var final_attack: int = _final_attack_skill()
	stats.skills[final_attack] = 1
	print("final attack ", final_attack)
	stats.temporary.set_stat(TemporaryStats.FINAL_ATTACK, final_attack, final_attack, 999999999)
	var inventory: Dictionary[int, Dictionary] = {
		2: { 0: [2000000, 7], 1: [2000001, 9000], 2: [2000001, 4000] },
		3: { 0: [3010001, 1] },
		5: { 0: [5160000, 2] },
	}
	var now: int = Time.get_ticks_msec()
	var cooldowns: Dictionary[int, Array] = {
		1001000: [now + 12500, 30000],
		1001001: [now + 150000, 300000],
		1001002: [now + 800, 20000],
		1101000: [now - 50, 10000],
		1101001: [now + 1150, 6000],
		1101002: [now + 75500, 90000],
	}
	var bindings: Array = [
		[1, 1001000],
		[1, 1001001],
		[1, 1001002],
		[1, 1101000],
		[1, 1101001],
		[1, 1101002],
		[1, 1201000],
		[1, final_attack],
		[1, 2001000],
		[2, 2000000],
		[2, 2000001],
		[2, 3010000],
		[2, 3010001],
		[2, 5160000],
		[2, 5160001],
		[4, 0],
		[4, 3],
		[5, 50],
		[5, 51],
		[6, 100],
		[6, 101],
		[0, 0],
	]
	var layout: UiLayoutData = Assets.ui_layout("KeyBindings")
	var slots: Array[KeySlot] = []
	for index: int in bindings.size() * 2:
		var slot := KeySlot.new()
		slot.layout = layout
		slot.quick_slot = index < bindings.size()
		slot.inventory = inventory
		slot.stats = stats
		slot.cooldowns = cooldowns
		slot.binding = bindings[index % bindings.size()]
		slot.position = Vector2(20 + 34 * (index % 22), 40 + 40 * int(index / 22.0))
		if index == bindings.size() * 2 - 2:
			slot.gray_copy = true
			slot.binding = [5, 52]
		viewport.add_child(slot)
		slots.append(slot)
	await get_tree().process_frame
	match case:
		1:
			# The cooldowns run on: seconds tick down, one drops under a second, one under a minute.
			await get_tree().create_timer(0.4, true, false, true).timeout
		2:
			# Bindings change: the Final Attack slot to an item, an item to the Final Attack skill.
			await get_tree().create_timer(0.2, true, false, true).timeout
			slots[7].binding = [2, 2000000]
			slots[9].binding = [1, final_attack]
			slots[30].binding = [1, 1001000]
			stats.temporary.reset_stat(TemporaryStats.FINAL_ATTACK, final_attack)
		3:
			# A cooldown ends (removed) and the quick slot refreshes its bindings, as the field does.
			await get_tree().create_timer(0.2, true, false, true).timeout
			cooldowns.erase(1001000)
			slots[0].binding = slots[0].binding


func bufftray(case: int) -> void:
	var stats := TemporaryStats.new()
	var tray := BuffTray.new()
	tray.temporary = tray_stats_holder(stats)
	tray.size = Vector2(800, 600)
	var now: Array[int] = [100000]
	tray.get_now = func() -> int:
		return now[0]
	viewport.add_child(tray)
	tray.set_process(false)
	var skills: Array[int] = [
		1001000,
		1001001,
		1001002,
		1101000,
		1101001,
		1101002,
		1101003,
		1101004,
		1101005,
		2001000,
		2001001,
		2001002,
		2001003,
		2101000,
		2101001,
		2101002,
		2101003,
		2101004,
		2101005,
		1201000,
		1201001,
		1201002,
		1201003,
		1301000,
		1301001,
		1301002,
	]
	var lengths: Dictionary[int, int] = { }
	for index: int in skills.size():
		var left: int = [600000, 125000, 45500, 12500, 4200, 9000500, -1][index % 7]
		var reason: int = skills[index]
		stats.set_stat(0, 1, reason, TemporaryStats.NO_END if left < 0 else now[0] + left)
		lengths[reason] = TemporaryStats.NO_END if left < 0 else left * 2
	for item: int in [2000000, 2022003]:
		stats.set_stat(0, 1, -item, now[0] + 30000)
		lengths[-item] = 60000
	tray.note_set(lengths)
	await get_tree().process_frame
	match case:
		1, 4:
			# Two icons cross 3 s: their blink starts; then halfway through a blink period.
			stats.set_stat(0, 1, 1001000, now[0] + 3100)
			stats.set_stat(0, 1, 2001001, now[0] + 3300)
			tray.call("_repaint")
			now[0] += 400
			tray.call("_repaint")
			var starts: Dictionary = tray.get("_blink_start")
			var start_ms: int = Time.get_ticks_msec() + 20
			for reason: int in starts:
				starts[reason] = start_ms
			if case == 4:
				# The old repaint reached this icon a millisecond later.
				starts[2001001] = start_ms - 1
			while Time.get_ticks_msec() < start_ms + 249:
				OS.delay_usec(100)
			while Time.get_ticks_msec() < start_ms + 250:
				pass
			tray.call("_repaint")
			print("blink ", starts, " at ", Time.get_ticks_msec() - start_ms)
		2:
			# Buffs end and one is recast (to the front).
			for reason: int in [1101000, 2001002, 1201001, -2000000]:
				stats.reset_stat(0, reason)
			now[0] += 2000
			tray.note_set({ 1001001: 300000 })
		3:
			now[0] += 61000


func tray_stats_holder(stats: TemporaryStats) -> TemporaryStats:
	return stats


func _buddy_client() -> BuddyClient:
	var client := BuddyClient.new(
		null,
		func(_message: Dictionary) -> void:
			pass,
		func() -> String:
			return "Tester",
		func() -> int:
			return 2,
	)
	client.groups = ["Friends", "Guildies", "Empty Group"]
	var groups: Array[String] = [Buddies.DEFAULT_GROUP, "Friends", "Guildies"]
	var names: Array[String] = [
		"Alpha",
		"bravo",
		"Charlie",
		"Delta",
		"Echo",
		"Foxtrot",
		"Golf",
		"Hotel",
		"India",
		"Juliet",
		"Kilo",
		"Lima",
		"Mike",
		"November",
		"Oscar",
		"Papa",
		"Quebec",
		"Romeo",
		"Sierra",
		"TangoTangoLong",
	]
	for index: int in names.size():
		client.entries.append(
			{
				"id": 100 + index,
				"name": names[index],
				"group": groups[index % 3],
				"memo": "",
				"requested": index == 5,
				"job": [0, 100, 110, 200, 210, 300, 410][index % 7],
				"level": 10 + index * 7,
				"channel": [2, Buddies.OFFLINE, 5, 2, Buddies.OFFLINE][index % 5],
			}
		)
	for index: int in 31:
		client.blacklist.append(
			{ "name": "Blocked%d%s" % [index, "LongNameHere" if index % 4 == 0 else ""], "memo": "" }
		)
	return client


func _rows_click(tab: Control, at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = button
	click.pressed = true
	click.position = at
	tab.call("_on_rows_input", click)


func userlist(case: int) -> void:
	BuddyTab._collapsed_loaded = true
	BuddyTab._collapsed.clear()
	if case == 3:
		BuddyTab._collapsed["Friends"] = true
	var client: BuddyClient = _buddy_client()
	var window: UserListWindow = UserListWindow.create()
	var buddy: BuddyTab = window.get_node(UserListWindow.BUDDY)
	var blacklist: BlacklistTab = window.get_node(UserListWindow.BLACKLIST)
	buddy.buddy_client = client
	blacklist.buddy_client = client
	buddy.get_map_name = func() -> String:
		return "Henesys"
	viewport.add_child(window)
	window.position = Vector2(20, 20)
	window.select_tab(UserListWindow.Tab.BLACKLIST if case >= 6 else UserListWindow.Tab.BUDDY)
	await get_tree().process_frame
	var scroll: UiScrollBar = buddy.get_node("ScrollBar")
	match case:
		1:
			scroll.call("_scroll_to", 3)
		2:
			scroll.call("_scroll_to", scroll.get_last_first())
		3:
			scroll.call("_scroll_to", 2)
		4:
			_rows_click(buddy, Vector2(60, 120))
			scroll.call("_scroll_to", 1)
		5:
			for step: int in 9:
				scroll.call("_scroll_to", step)
			_rows_click(buddy, Vector2(60, 200))
			client.entries.remove_at(4)
			client.entries.remove_at(9)
			buddy.refresh()
		7:
			_rows_click(blacklist, Vector2(160, 51 + 18 * 3 + 4))
		8:
			client.blacklist.resize(3)
			_rows_click(blacklist, Vector2(30, 51 + 4))


func weather(case: int) -> void:
	var items: Array[int] = [5120000, 5120001, 5120006, 5120002, 5120008, 5120007, 5120003, 5120004, 5120005]
	var steps: Array[int] = [30, 30, 90, 10, 200, 45, 60, 120, 75]
	seed(1234 + case)
	var view := WeatherView.new()
	view.size = Vector2(800, 600)
	viewport.add_child(view)
	view.set_process(false)
	view.start(Assets.item(items[case]))
	for step: int in steps[case]:
		view.call("_process", 1.0 / 60.0 + 0.0013 * (step % 5))
	print("children ", view.get_child_count())
