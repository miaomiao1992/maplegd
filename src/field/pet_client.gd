## The client's half of pets (decomp/spec/pets.md): the local character's pet (summoned from the Cash tab, following
## with a [PetMovementController], its path sent with the character's), other players' pets (playing back their
## relayed paths), commands typed in map chat, feeding, the pet's pickups, reactions with their lines (a balloon
## for 5 s and the chat log), the level-up effect and the closeness, Item Pouch and refusal messages.
class_name PetClient
extends FieldClient

## The summoned pet changed (summoned, put away, or its record: skills, level).
signal pet_changed

## The HP / MP pouch (pets.md "HP / MP pouch"; items.md "Pet auto-potion"): SP 2412 / 2413 when none of the potion
## is left, SP 2414 / 2415 when 30 or fewer are (before the use); each kind of message at most every 3 s, the timers
## shared by HP and MP.
const POTION_NONE_LEFT: Array[String] = [
	"You are lacking the HP Potion that your pet is supposed to use.",
	"You are lacking the MP Potion that your pet is supposed to use.",
]
## A warning timer's cleared value: the next warning shows at once.
const TIMER_RESET: int = -1000000000
const POTION_RUNNING_LOW: Array[String] = [
	"Your pet is running low on the allotted HP potions.",
	"Your pet is running low on the allotted MP potions.",
]
## SP 2416 / 2417, when a new potion is set.
const POTION_SET: Array[String] = [
	"Your pet will consume the Potion once an enemy attack, equipment swap, or skill use, lowers your HP below the "
	+ "'HP alert' setting.",
	"When a hit from an enemy, equipment swap, or use of certain skills, triggers your MP alert setting, your pet "
	+ "will consume the potion automatically.",
]
const POTION_LOW_COUNT: int = 30
const POTION_MESSAGE_MS: int = 3000
const POTION_HP: int = 0
const POTION_MP: int = 1
## The option whose threshold each pouch uses (× 5 %, 0 = off).
const POTION_WARNING_KEYS: Array[String] = ["hp_warning", "mp_warning"]
const POTION_WARNING_STEP: int = 5
## The MP pouch's gap between uses.
const MP_POUCH_GAP_MS: int = 200

## A pouch check's outcome.
enum PotionCheck {
	NOT_NEEDED,
	USED,
	REFUSED,
}

## Chat lines (pets.md; the client's StringPool).
## SP 427 / 428.
const CLOSENESS_UP: String = "%s's Closeness has increased (+%d)"
const CLOSENESS_DOWN: String = "%s's Closeness has decreased (%d)"
## SP 4032 / 4033.
const POUCH_ON: String = "The Item Pouch skill will be enabled for all pets."
const POUCH_OFF: String = "The Item Pouch skill will be disabled for all pets."
## SP 2648 / 2647.
const NO_FOOD_PET: String = "You do not have a pet that can be fed.\r\nPlease check again."
const WRONG_FOOD: String = "Your pet cannot consume this food.\r\nPlease check again."
## SP 246, and Premium Pet Food's request gap.
const BUSY: String = "Other requests are in process.\r\nPlease try again in a little bit."
const PREMIUM_GAP_MS: int = 500
## SP 4126.
const FOOD_LEFT: String = "Yum, yum! %s x%d left!"
## SP 431: the pet went home hungry (with its name).
const HUNGRY_HOME: String = (
	"%s returned home due to hunger. Use the 'Pet Snack' sold from the nearest General "
	+ "Store to increase its Fullness."
)
## SP 432: the pet turned into a doll while out (with its name).
const TURNED_DOLL: String = (
	"%s turned into a doll because their magic duration has ended. Use Water of Life items to " + "revive them."
)
## SP 424: summoning a doll.
const DOLL: String = "Cannot move because the magic duration has ended.\r\nUse the Water of Life to revive them."
const SPEAK_COMMAND: String = "/pet"
const SPEAK_LEVEL: int = 15
## SP 2515, 1115, 1116, 1120, 1118: the skill items and the Name Tag.
const NO_SKILL_PET: String = "You do not have a pet that can use this skill."
## Why no pet can take an auto-move item (SP 2516 / 2517, after SP 2515).
const SKILL_WHY: Dictionary[int, String] = {
	Pets.SKILL_DROP_SWEEP: "\r\n( This skill can only be equipped on a pet\r\nthat has the loot function. )",
	Pets.SKILL_LONG_RANGE: "\r\n( This skill can only be equipped on a pet\r\nthat has the auto-loot function. )",
}
const RENAME: String = "The pet already has a name.\r\nWill you change it?"
const NAME_PROMPT: String = "Please name your pet."
const NAME_CONFIRM: String = (
	"'%s'\r\n\r\nDo you want to name your pet this?\r\n(Only one blank space is allowed\r\n"
	+ "in the text of the name.)"
)
const BAD_NAME: String = "This name cannot be used.\r\nPlease try again."
## SP 2530-2534 by skill item.
const SKILL_ADDED: Dictionary[int, String] = {
	5190000: "The Auto HP Potion Skill has been added to %s's list of skills.",
	5190001: "The Auto MP Potion Skill has been added to %s's list of skills.",
	5190002: "The Auto Move Skill has been added to %s's list of skills.",
	5190003: "The Expanded Auto Move skill has been added to %s's list of skills.",
}
## SP 434-436.
const HIDDEN_TEXTS: Dictionary[int, String] = {
	Pets.Hidden.MAP: "You cannot use a pet in this location.",
	Pets.Hidden.FOLLOWING: "Cannot summon pet while Following.",
	Pets.Hidden.REMOVED: "Pet was removed.",
}
const SPEECH_LINE: String = "%s : %s"
## The pet's chat log type (pets.md "Speech and actions" 4: type 31; drawn as an ordinary line here).
const SPEECH_LOG: int = ChatType.NORMAL
const BALLOON_MS: float = 5000.0
const BALLOON_GAP_MS: int = 1000
## SP 3009: a pet's spawn line.
const HELLO: String = "Hello!"
## UI/ChatBalloon.img/pet/<n>: a pet's info "chatBalloon", else 0 (no live pet sets one; #800000 text, live).
const BALLOON_STYLE: String = "pet/%d"
## The pet stands this long before it takes a command (pets.md "Commands and food" 1).
const COMMAND_STAND_MS: int = 500
## The characters a named command may have after the name.
const NAME_SEPARATORS: String = "!,~"
## The auto-move search box around the pet (pets.md "Formulas").
const SEARCH_HALF_WIDTH: int = 125
const LONG_SEARCH_HALF_WIDTH: int = 275
const SEARCH_ABOVE: int = 50
const SEARCH_BELOW: int = 10
## The pet's touch box around its feet for pickups (assumed: the stand frame's size).
const PICK_BOX := Rect2i(-20, -40, 40, 50)
const PICK_RETRY_MS: int = 3000

## The local pet's Cash slot (0 for none) and its record ([method ServerPets.make_pet]'s fields).
var slot: int = 0
var record: Dictionary = { }
## The local pet's item id (0 with none out).
var pet_item_id: int = 0
## The pouches' shared message timers, the MP pouch's last use, and which pouch watches every frame.
var _none_left_ms: int = TIMER_RESET
var _running_low_ms: int = TIMER_RESET
var _mp_sent_ms: int = -MP_POUCH_GAP_MS
var _watching: Array[bool] = [false, false]
## A multi-hit mob attack's damage so far.
var _hit_sum: int = 0
## The field time of the last tick (for checks that come without one).
var _now_ms: int = 0
var local_view: PetView
var item_pouch: bool = true
## Other players' pets by owner id.
var remote_views: Dictionary[int, PetView] = { }
var _controller: PetMovementController
var _stood_ms: int = 0
var _last_balloon_ms: Dictionary[int, int] = { }
var _pick_retry_ms: Dictionary[int, int] = { }


## The summoned pet's skill flags ([constant Pets.SKILL_CONSUME_HP] …), −1 with no pet out.
func get_skill() -> int:
	return int(record.get("skill", 0)) if slot != 0 else -1


func _init(owner: Field) -> void:
	GameOptions.get_options().applied.connect(_on_options_applied)
	super(owner)


## Whether a pet of the local character is out.
func has_pet() -> bool:
	return local_view != null


## The pet view of character [param character_id] (the local one included), or null.
func get_view(character_id: int) -> PetView:
	if field.is_own(character_id):
		return local_view
	return remote_views.get(character_id)


## "/pet <text>" (pets.md "Speech and actions" 2): the pet says the line only for you, at pet level 15 and up (silent
## below that). True when the line was this command.
func run_command(line: String) -> bool:
	var words: PackedStringArray = line.split(" ", false, 1)
	if words.is_empty() or words[0].to_lower() != SPEAK_COMMAND:
		return false
	if local_view == null:
		return true
	if int(record.get("level", 1)) < SPEAK_LEVEL or words.size() < 2:
		return true
	say(field.get_own_character_id(), words[1].strip_edges())
	return true


## Double-clicking a pet's item in Cash slot [param cash_slot]: a pet is summoned or put away; the Name Tag renames
## the summoned pet (pets.md 2c); a skill item goes on the pet picked in the [PetPickDialog] (2b); the Water of Life
## starts its script.
func use_pet_item(cash_slot: int, item_id: int) -> void:
	if item_id == Pets.NAME_TAG:
		_use_name_tag(cash_slot)
		return
	if item_id == Pets.WATER_OF_LIFE:
		send(PetPackets.pet(Pets.Action.REVIVE, { "slot": cash_slot }))
		return
	if not Pets.is_pet(item_id):
		_use_skill_item(cash_slot, item_id)
		return
	if not field.hud.exclusive_gate.can_send(field.player_stats.hp > 0, 200):
		return
	field.hud.exclusive_gate.begin(field.player_stats.hp > 0, 200)
	send(PetPackets.pet(Pets.Action.SUMMON, { "slot": cash_slot }))


## A pet skill item (pets.md "Commands and food" 2b): the Cash-tab pets that can take it are offered in the picker
## (even one); OK sends the use with the chosen pet's serial. With none, SP 2515 (plus why, for the auto-move items)
## and nothing is sent.
func _use_skill_item(cash_slot: int, item_id: int) -> void:
	var flag: int = Pets.get_skill_flag(Assets.item(item_id))
	var cash: Dictionary = field.inventory.get(ItemData.Tab.CASH, { })
	var offered: Array[Array] = []
	for pet_slot: int in Pets.get_skill_candidates(cash, flag):
		var entry: Array = cash[pet_slot]
		offered.append([pet_slot, int(entry[0]), entry[2]])
	if offered.is_empty():
		var why: String = SKILL_WHY.get(flag, "")
		hud.show_notice(NO_SKILL_PET + why)
		return
	var item: ItemData = Assets.item(item_id)
	var dialog := PetPickDialog.create(item.item_name if item != null else "", offered)
	dialog.answered.connect(
		func(pet_slot: int) -> void:
			var picked: Array = cash.get(pet_slot, [])
			if picked.size() > 2:
				send(
					PetPackets.pet(Pets.Action.SKILL, { "slot": cash_slot, "serial": int(picked[2].get("serial", 0)) })
				),
	)
	hud.show_dialog(dialog)


## The Name Tag: a pet with its own name asks first (SP 1115); then the name (SP 1116) and its confirmation (SP 1120).
func _use_name_tag(cash_slot: int) -> void:
	if local_view == null:
		hud.show_notice(NO_SKILL_PET)
		return
	var ask_name: Callable = func() -> void:
		hud.ask_text(
			NAME_PROMPT,
			Pets.MAX_NAME_LENGTH,
			func(typed: String) -> void:
				var new_name: String = typed.strip_edges()
				if not Pets.is_valid_name(new_name):
					hud.show_notice(BAD_NAME)
					return
				hud.ask_yes_no(
					NAME_CONFIRM % new_name,
					func() -> void:
						send(PetPackets.pet(Pets.Action.NAME, { "slot": cash_slot, "name": new_name })),
				),
		)
	var kind_name: String = local_view.data.pet_name if local_view.data != null else ""
	if str(record.get("name", "")) != kind_name:
		hud.ask_yes_no(RENAME, ask_name)
	else:
		ask_name.call()


## The owner of the pet under world point [param point] (its current frame's box), or 0.
func get_owner_at(point: Vector2) -> int:
	var own_id: int = field.get_own_character_id()
	var views: Dictionary[int, PetView] = remote_views.duplicate()
	if local_view != null:
		views[own_id] = local_view
	for owner_id: int in views:
		var view: PetView = views[owner_id]
		if is_instance_valid(view) and view.get_frame_rect().has_point(point - view.position):
			return owner_id
	return 0


## Double-clicking pet food in Use slot [param use_slot] (pets.md "Commands and food" 2), or Premium Pet Food in a
## Cash slot (pets.md 2a0: the cash-use gate of 500 ms, busy → SP 246, and the UseShopItem sound).
func feed(use_slot: int, item_id: int) -> void:
	if not has_pet():
		hud.show_notice(NO_FOOD_PET)
		return
	var premium: bool = item_id == Pets.PREMIUM_FOOD
	var gap_ms: int = PREMIUM_GAP_MS if premium else 200
	if not field.hud.exclusive_gate.can_send(field.player_stats.hp > 0, gap_ms):
		if premium:
			hud.show_notice(BUSY)
		return
	field.hud.exclusive_gate.begin(field.player_stats.hp > 0, gap_ms)
	if premium:
		Sfx.play(field, "Game/UseShopItem")
	elif local_view != null:
		# A 212xxxx food: the pet plays its eat action at once (pets.md "Commands and food" 2; audit P56-13).
		local_view.play_reaction(&"eat")
	send(PetPackets.pet(Pets.Action.FEED, { "slot": use_slot, "item_id": item_id }))


## A line the owner typed in map chat, checked as a command (pets.md "Commands and food" 1): the pet must have stood
## still long enough; a leading custom name (and a separator after it) makes it "named". The first command of the
## pet's level whose words hold the line exactly is sent.
func try_command(text: String) -> void:
	if local_view == null or local_view.data == null or _stood_ms < COMMAND_STAND_MS:
		return
	var line: String = text.strip_edges()
	var named: bool = false
	var custom: String = str(record.get("name", ""))
	if not custom.is_empty() and line.begins_with(custom):
		line = line.substr(custom.length())
		if not line.is_empty() and NAME_SEPARATORS.contains(line[0]):
			line = line.substr(1)
		line = line.strip_edges()
		named = true
	var level: int = int(record.get("level", 1))
	for index: int in local_view.data.interactions.size():
		var entry: Dictionary = local_view.data.interactions[index]
		if level < int(entry.get("l0", 0)) or level > int(entry.get("l1", 0)):
			continue
		if (entry.get("words", PackedStringArray()) as PackedStringArray).has(line):
			send(PetPackets.pet(Pets.Action.COMMAND, { "index": index, "named": named }))
			return


## The equipment window's pet potion slots and the inventory window's pet items and food.
func bind_hud() -> void:
	# The pet potion slots: usable with the pet's pouches; a dropped potion is kept with the key settings.
	hud.equipment_window.get_pet_skill = get_skill
	pet_changed.connect(hud.equipment_window.refresh)
	# The summoned pet's Cash slot wears the inventory's blue "activeIcon" frame.
	pet_changed.connect(
		func() -> void:
			hud.item_window.active_pet_slot = slot if has_pet() else 0
			hud.item_window.refresh(),
	)
	hud.equipment_window.pet_potion_set.connect(
		func(kind: int, item_id: int) -> void:
			hud.key_router.settings.pet_potions[kind] = item_id
			# A new potion explains itself (SP 2416 / 2417, type 11).
			if item_id != 0:
				hud.chat_log.add_line(POTION_SET[kind], ChatType.SYSTEM)
			send(PetPackets.set_pet_potion(kind, item_id)),
	)
	hud.item_window.pet_item_used.connect(use_pet_item)
	hud.item_window.pet_food_used.connect(feed)
	# The own Character Info card's pet panel follows the pet while it's open.
	pet_changed.connect(refresh_own_card)


## The local pet as the Character Info card shows it ([method ServerPets.get_info]'s fields; empty with none out).
func get_card_info() -> Dictionary:
	if slot == 0 or pet_item_id == 0:
		return { }
	var worn: Array = field.inventory.get(ItemData.Tab.DECO, { }).get(-Pets.get_equip_position(), [])
	return {
		"item_id": pet_item_id,
		"name": str(record.get("name", "")),
		"level": int(record.get("level", 1)),
		"closeness": int(record.get("closeness", 0)),
		"fullness": int(record.get("fullness", 0)),
		"equip": int(worn[0]) if not worn.is_empty() else 0,
	}


## Shows the local pet on the open card when it is the local character's own.
func refresh_own_card() -> void:
	var card: CharacterInfoWindow = hud.character_info_window
	if card != null and card.own:
		card.set_pet(get_card_info())


func register(router: MessageRouter) -> void:
	router.on(Packet.PET_EVENT, _on_pet_event)


func _on_pet_event(message: Dictionary) -> void:
	var owner_id: int = int(message.get("character_id", 0))
	var own: bool = field.connection == null or owner_id == field.connection.character_id
	match int(message.get("action", -1)):
		Pets.Event.SHOWN:
			if own:
				_show_local(message)
			else:
				show_remote(owner_id, message)
		Pets.Event.HIDDEN:
			if own:
				_hide_local(int(message.get("reason", 0)), bool(message.get("expired", false)))
			else:
				_hide_remote(owner_id)
		Pets.Event.MOVED:
			var view: PetView = remote_views.get(owner_id)
			if view != null:
				view.movement.path.queue(message.get("path", []))
		Pets.Event.REACTION:
			_react(owner_id, message)
		Pets.Event.LEVEL_UP:
			var leveled: PetView = get_view(owner_id)
			_play_effect(leveled, "Basic/LevelUp")
			_play_sound(leveled, "levelup")
		Pets.Event.CLOSENESS:
			var amount: int = int(message.get("amount", 0))
			var shown_name: String = str(record.get("name", ""))
			hud.chat_log.add_line(
				(CLOSENESS_UP if amount > 0 else CLOSENESS_DOWN) % [shown_name, amount],
				ChatType.SYSTEM,
			)
		Pets.Event.POUCH:
			item_pouch = bool(message.get("on", true))
			if not bool(message.get("sync", false)):
				hud.chat_log.add_line(POUCH_ON if item_pouch else POUCH_OFF, ChatType.SYSTEM)
		Pets.Event.NAME:
			var named_view: PetView = get_view(owner_id)
			if named_view != null:
				named_view.set_pet_name(str(message.get("name", "")))
		Pets.Event.EQUIP:
			var dressed: PetView = get_view(owner_id)
			if dressed != null:
				dressed.set_equip(int(message.get("equip", 0)))
		Pets.Event.NO_FOOD_PET:
			hud.show_notice(WRONG_FOOD)
		Pets.Event.SKILL_ADDED:
			var text: String = SKILL_ADDED.get(int(message.get("item_id", 0)), "")
			if not text.is_empty():
				hud.chat_log.add_line(text % str(message.get("name", "")), ChatType.SYSTEM)
		Pets.Event.NO_SKILL_PET:
			hud.show_notice(NO_SKILL_PET)
		Pets.Event.BAD_NAME:
			hud.show_notice(BAD_NAME)


## A Cash-tab update: keeps the local pet's record (its closeness, fullness and level) current.
func on_cash_slots(slots: Dictionary) -> void:
	if slot != 0 and slots.has(slot):
		var entry: Array = slots[slot]
		if entry.size() > 2:
			record = entry[2]
			_refresh_hungry()
			pet_changed.emit()
		var worn: Array = field.inventory.get(ItemData.Tab.DECO, { }).get(-Pets.get_equip_position(), [])
		if local_view != null:
			local_view.set_equip(int(worn[0]) if not worn.is_empty() else 0)


## The local pet looks hungry while its fullness (its item's, refreshed on each update) is at most 30 (pets.md
## "Hunger" 2a).
func _refresh_hungry() -> void:
	if local_view != null:
		local_view.hungry = int(record.get("fullness", Pets.MAX_FULLNESS)) <= PetView.HUNGRY_FULLNESS


## The local pet's equip changed (an equip move in the Deco tab).
## The pet equip counts only while the pet is out ([member CharacterStats.pet_out]): the totals, the stat window and
## the Equipment window's red overlay follow a summon or a put-away.
func _refresh_pet_equip() -> void:
	if field.player == null:
		return
	var out: bool = slot != 0
	if field.player.stats.pet_out == out:
		return
	field.player.stats.pet_out = out
	field.player.wardrobe.compute_stats()
	if hud.equipment_window != null:
		hud.equipment_window.refresh()
	field.character_client.refresh_stat_window()


func on_deco_slots() -> void:
	if local_view == null:
		return
	var worn: Array = field.inventory.get(ItemData.Tab.DECO, { }).get(-Pets.get_equip_position(), [])
	var equip: int = int(worn[0]) if not worn.is_empty() else 0
	if equip != local_view.equip_id:
		local_view.set_equip(equip)
		pet_changed.emit()


## Another player's pet, from their enter block's "pet" or a SHOWN event.
func show_remote(owner_id: int, info: Dictionary) -> void:
	if info.is_empty() or int(info.get("item_id", 0)) == 0 or field.space == null:
		return
	_hide_remote(owner_id)
	var playback := MovementController.new(field.space)
	var foothold_id: int = int(info.get("foothold", 0))
	playback.place(
		int(info.get("x", 0)),
		int(info.get("y", 0)),
		0.0,
		0.0,
		int(info.get("action", 0)),
		field.space.get_foothold(foothold_id) if foothold_id > 0 else null,
	)
	playback.path = MovePath.new()
	playback.path.begin(int(playback.x), int(playback.y), 0, 0)
	var view: PetView = PetView.create(
		int(info["item_id"]),
		str(info.get("name", "")),
		int(info.get("equip", 0)),
		playback,
	)
	remote_views[owner_id] = view
	_add_view(view, field.remote_characters.get(owner_id), playback)
	if bool(info.get("summoned", false)):
		greet(view)


## The owner left the map: its pet goes with it.
func on_remote_left(owner_id: int) -> void:
	_hide_remote(owner_id)


## Leaving the map: every pet view goes (the server shows the local pet again in the next map).
func on_map_left() -> void:
	for view: PetView in remote_views.values():
		if is_instance_valid(view):
			view.queue_free()
	remote_views.clear()
	if is_instance_valid(local_view):
		local_view.queue_free()
	local_view = null
	_controller = null
	_pick_retry_ms.clear()


## One logic tick (after the player's): the local pet follows (or roams) and picks up; every pet plays its action.
func tick(elapsed_ms: int, now_ms: int) -> void:
	_now_ms = now_ms
	if local_view != null and _controller != null:
		# In a house set to Roam Freely the pet wanders on its own (pets.md "House roaming"); decorating, it stands.
		var housing: HousingClient = field.housing_client
		_controller.roaming = housing != null and housing.is_pet_roaming()
		_controller.roam_paused = _controller.roaming and housing.is_decorating()
		_controller.fullness = int(record.get("fullness", Pets.MAX_FULLNESS))
		_controller.work(elapsed_ms)
		_stood_ms = _stood_ms + elapsed_ms if MoveAction.get_action(_controller.move_action) == MoveAction.STAND else 0
		_pick_drop_target(now_ms)
		local_view.tick(elapsed_ms)
		_try_pick_up(now_ms)
	for view: PetView in remote_views.values():
		view.movement.play_path()
		view.tick(elapsed_ms)
	_check_watched(now_ms)


## The HP / MP pouch (pets.md "HP / MP pouch" 1–6): with the pet's pouch flag, when the integer percent of HP
## after the incoming damage (MP: of MP) is under 5 × the HP (MP) Warning option, the first Use-tab stack of the
## pet's potion is used like an item use (the request pending, the use sound; the server's answer changes the
## stats). HP is checked right after each hit, and every frame while a skill's HP cost left it watched; it has no
## gate. MP is checked after each hit and every frame while watched (a skill's MP cost); it needs no pending request,
## HP above 0 and 200 ms since its last use. A use clears the watch; a refused one keeps it (retried each frame).
## [param damage] is the HP part (after Magic Guard's share). A multi-hit mob attack (attackCount over 1) sums its
## lines and checks HP once, on its last line, with the sum ("Multi-hit sum"); a line that takes MP
## ([param mp_damage] over 0) watches MP and checks it at once, on every line.
func on_hit(now_ms: int, damage: int, mp_damage: int = 0, line: int = 0, line_count: int = 1) -> void:
	if mp_damage > 0:
		_watching[POTION_MP] = _check_potion(POTION_MP, now_ms, 0) == PotionCheck.REFUSED
	if line_count <= 1:
		_check_potion(POTION_HP, now_ms, damage)
		return
	if line == 0:
		_hit_sum = 0
	_hit_sum += damage
	if line == line_count - 1:
		_check_potion(POTION_HP, now_ms, _hit_sum)


## A skill's cost was paid: the pouch of what it took watches until it can act (pets.md "HP / MP pouch" 6).
## An active skill also checks HP once (dmg 0), cost or not (pets.md "HP / MP pouch" 6, the trigger list).
func on_cost_paid(hp_cost: int, mp_cost: int) -> void:
	if hp_cost > 0:
		_watching[POTION_HP] = true
	else:
		_check_potion(POTION_HP, _now_ms, 0)
	if mp_cost > 0:
		_watching[POTION_MP] = true


func _check_watched(now_ms: int) -> void:
	for kind: int in 2:
		if _watching[kind]:
			_watching[kind] = _check_potion(kind, now_ms, 0) == PotionCheck.REFUSED


## Checks pouch [param kind] with HP lowered by [param incoming]: not needed, used or refused.
func _check_potion(kind: int, now_ms: int, incoming: int) -> PotionCheck:
	var skill: int = get_skill()
	var stats: CharacterStats = field.player_stats
	if skill < 0 or stats == null or not skill & EquipmentWindow.PET_POTION_FLAGS[kind]:
		return PotionCheck.NOT_NEEDED
	var setting: int = GameOptions.get_options().get_value(POTION_WARNING_KEYS[kind])
	var value: int = stats.hp - incoming if kind == POTION_HP else stats.mp
	var maximum: int = stats.total_max_hp if kind == POTION_HP else stats.total_max_mp
	if setting <= 0 or maximum <= 0:
		return PotionCheck.NOT_NEEDED
	# The integer percent (pets.md "HP / MP pouch" 1).
	@warning_ignore("integer_division")
	var percent: int = 100 * value / maximum
	if percent >= POTION_WARNING_STEP * setting:
		return PotionCheck.NOT_NEEDED
	if (
		kind == POTION_MP
		and (
			hud.item_window == null or hud.item_window.gate.pending
			or stats.hp <= 0 or now_ms - _mp_sent_ms < MP_POUCH_GAP_MS
		)
	):
		return PotionCheck.REFUSED
	var item_id: int = int(hud.key_router.settings.pet_potions[kind])
	var item: ItemData = Assets.item(item_id) if item_id != 0 else null
	if item == null:
		return PotionCheck.REFUSED
	var use_tab: Dictionary = field.inventory.get(ItemData.Tab.USE, { })
	var slots: Array = use_tab.keys().filter(
		func(at: int) -> bool:
			return int(use_tab[at][0]) == item_id,
	)
	if slots.is_empty():
		if now_ms - _none_left_ms > POTION_MESSAGE_MS:
			_none_left_ms = now_ms
			hud.chat_log.add_line(POTION_NONE_LEFT[kind], ChatType.SYSTEM)
		return PotionCheck.REFUSED
	slots.sort()
	# "Running low" counts before this use and shows even when the use is then refused.
	var total: int = slots.reduce(
		func(sum: int, at: int) -> int:
			return sum + int(use_tab[at][1]),
		0,
	)
	if total > POTION_LOW_COUNT:
		# Plenty again: the next low count warns at once (pets.md "HP / MP pouch"; audit P56-13).
		_running_low_ms = TIMER_RESET
	elif now_ms - _running_low_ms > POTION_MESSAGE_MS:
		_running_low_ms = now_ms
		hud.chat_log.add_line(POTION_RUNNING_LOW[kind], ChatType.SYSTEM)
	# The pouch ignores the item's own cooldown; a map's potion ban refuses it silently.
	var field_limit: int = field.data.info.field_limit if field.data != null and field.data.info != null else 0
	if (
		ItemData.is_morph_item(item) or stats.level < int(item.info.get("reqLevel", 0))
		or field_limit & MapInfoData.FieldLimit.NO_POTIONS
	):
		return PotionCheck.REFUSED
	hud.item_window.gate.pending = true
	Sfx.play_item_use(field, item_id)
	send(PetPackets.pet(Pets.Action.POTION, { "slot": int(slots[0]), "item_id": item_id }))
	# A send resets the "none left" timer, so running out warns at once (CW −1).
	_none_left_ms = TIMER_RESET
	if kind == POTION_MP:
		_mp_sent_ms = now_ms
	return PotionCheck.USED


## Sends the local pet's path since the last flush (with the character's).
func flush_path() -> void:
	if _controller == null or _controller.path == null:
		return
	var sent: Array = []
	for element: MovePath.Element in _controller.path.elements:
		sent.append(element.to_array())
	_controller.path.elements.clear()
	_controller.path.time_ms = 0
	if not sent.is_empty():
		send(PetPackets.pet(Pets.Action.MOVE, { "path": sent }))


func _show_local(message: Dictionary) -> void:
	field.hud.exclusive_gate.clear()
	if field.player == null or field.space == null:
		return
	if is_instance_valid(local_view):
		local_view.queue_free()
	slot = int(message.get("slot", 0))
	record = message.get("pet", { })
	pet_item_id = int(message.get("item_id", 0))
	_controller = PetMovementController.new(field.space, field.player.controller)
	_controller.pet_id = int(message.get("item_id", 0))
	_controller.roam_behavior = Assets.housing_pet_behavior()
	_controller.place_by_owner()
	_controller.path = MovePath.new()
	_controller.path.begin(int(_controller.x), int(_controller.y), 0, 0)
	_controller.warped.connect(
		func() -> void:
			_play_warp(local_view),
	)
	local_view = PetView.create(
		int(message.get("item_id", 0)),
		str(record.get("name", "")),
		int(message.get("equip", 0)),
		_controller,
	)
	_stood_ms = 0
	_refresh_hungry()
	_add_view(local_view, field.player, _controller)
	if bool(message.get("summoned", false)):
		greet(local_view)
	on_deco_slots()
	_refresh_pet_equip()
	pet_changed.emit()


func _hide_local(reason: int, expired: bool = false) -> void:
	field.hud.exclusive_gate.clear()
	var shown_name: String = local_view.pet_name if is_instance_valid(local_view) else ""
	if is_instance_valid(local_view):
		local_view.queue_free()
	local_view = null
	_controller = null
	slot = 0
	record = { }
	pet_item_id = 0
	_refresh_pet_equip()
	pet_changed.emit()
	if reason == Pets.Hidden.HUNGER:
		hud.chat_log.add_line(HUNGRY_HOME % shown_name, ChatType.SYSTEM)
	elif reason == Pets.Hidden.DOLL and expired:
		hud.chat_log.add_line(TURNED_DOLL % shown_name, ChatType.SYSTEM)
	elif reason == Pets.Hidden.DOLL:
		hud.show_notice(DOLL)
	elif HIDDEN_TEXTS.has(reason):
		hud.chat_log.add_line(HIDDEN_TEXTS[reason], ChatType.SYSTEM)


func _hide_remote(owner_id: int) -> void:
	var view: PetView = remote_views.get(owner_id)
	remote_views.erase(owner_id)
	if is_instance_valid(view):
		view.queue_free()


## Puts [param view] in its movement's layer: with Pets Back on (the default) right behind [param owner_node] (when
## it's in that layer), else at its own key (map-rendering.md 13: the pet kind, above its foothold group's life).
func _add_view(view: PetView, owner_node: Node2D, movement: MovementController) -> void:
	if owner_node != null:
		view.set_meta(LifeDrawOrder.OWNER_META, owner_node)
	if owner_node is Player:
		view.owner_movement = (owner_node as Player).controller
	elif owner_node is RemoteCharacter:
		view.owner_movement = (owner_node as RemoteCharacter).playback
	_set_draw_side(view)
	var container: Node2D = field.get_life_container(movement.layer)
	container.add_child(view)
	field.follow_layer(view, movement)
	LifeDrawOrder.sort(container)


## Pets Back: behind the owner (side −1), or off: no side, so the pet sorts at its own key.
static func _set_draw_side(view: PetView) -> void:
	if GameOptions.get_options().is_on(GameOptions.PET_BACK):
		view.set_meta(LifeDrawOrder.SIDE_META, -1)
	elif view.has_meta(LifeDrawOrder.SIDE_META):
		view.remove_meta(LifeDrawOrder.SIDE_META)


## The Options window changed Pets Back: every pet re-sorts.
func _on_options_applied() -> void:
	var views: Array = remote_views.values()
	if local_view != null:
		views.append(local_view)
	for view: PetView in views:
		if is_instance_valid(view) and view.get_parent() != null:
			_set_draw_side(view)
			LifeDrawOrder.sort(view.get_parent())


## A command's or food's reaction (pets.md "Speech and actions" 3): the pet plays the reaction's action and says
## its line.
func _react(owner_id: int, message: Dictionary) -> void:
	var view: PetView = get_view(owner_id)
	if view == null or view.data == null:
		return
	var success: bool = bool(message.get("success", false))
	var entry: Dictionary = { }
	if int(message.get("kind", 0)) == Pets.Reaction.COMMAND:
		var index: int = int(message.get("index", -1))
		entry = view.data.interactions[index] if index >= 0 and index < view.data.interactions.size() else { }
	else:
		entry = PetData.get_for_level(view.data.foods, int(message.get("level", 1)))
	var reactions: Array = entry.get("success" if success else "fail", [])
	var reaction_index: int = int(message.get("reaction", -1))
	if reaction_index < 0 or reaction_index >= reactions.size():
		return
	var reaction: Dictionary = reactions[reaction_index]
	var action: String = str(reaction.get("action", ""))
	view.play_reaction(StringName(action))
	_play_sound(view, action)
	var lines: PackedStringArray = reaction.get("lines", PackedStringArray())
	var line_index: int = int(message.get("line", -1))
	if line_index >= 0 and line_index < lines.size():
		say(owner_id, lines[line_index])
	if (int(message.get("kind", 0)) == Pets.Reaction.FOOD and field.is_own(owner_id)):
		var food: int = int(message.get("index", 0))
		var item: ItemData = Assets.item(food)
		hud.chat_log.add_line(FOOD_LEFT % [item.item_name if item != null else "", _count_item(food)], ChatType.SYSTEM)


## A pet just summoned says SP 3009 "Hello!" (its spawn line, login-and-channels.md 7: in the field and the Cash Shop
## preview), a balloon only; not when it reappears on a map change (pets.md: the client never greets on its own;
## the clone greets on summon only).
func greet(view: PetView) -> void:
	if view == null or field.chat_balloon_layer == null:
		return
	var style: String = BALLOON_STYLE % (int(view.data.info.get("chatBalloon", 0)) if view.data != null else 0)
	if not Assets.has_chat_balloon(style):
		style = BALLOON_STYLE % 0
	if is_instance_valid(view.balloon):
		view.balloon.queue_free()
	view.balloon = ChatBalloon.show_over(
		field.chat_balloon_layer,
		Assets.chat_balloon(style),
		HELLO,
		view,
		Vector2i(0, -view.get_balloon_height()),
		BALLOON_MS,
	)


## The pet of [param owner_id] says [param text]: a balloon over it for 5 s (one a second at most) and the chat log
## line "name : text".
func say(owner_id: int, text: String) -> void:
	var view: PetView = get_view(owner_id)
	if view == null or text.is_empty():
		return
	var now: int = field.time_ms
	if now - int(_last_balloon_ms.get(owner_id, -BALLOON_GAP_MS)) < BALLOON_GAP_MS:
		return
	_last_balloon_ms[owner_id] = now
	if is_instance_valid(view.balloon):
		view.balloon.queue_free()
	var style: String = BALLOON_STYLE % (int(view.data.info.get("chatBalloon", 0)) if view.data != null else 0)
	if not Assets.has_chat_balloon(style):
		style = BALLOON_STYLE % 0
	view.balloon = ChatBalloon.show_over(
		field.chat_balloon_layer,
		Assets.chat_balloon(style),
		text,
		view,
		Vector2i(0, -view.get_balloon_height()),
		BALLOON_MS,
	)
	hud.chat_log.add_line(SPEECH_LINE % [view.pet_name, text], SPEECH_LOG)


## The local pet's pickups (pets.md "Pickup"): a drop its box touches that the owner may take, mesos always, items
## with the item-pickup flag, while the Item Pouch is on; each drop at most every [constant PICK_RETRY_MS].
func _try_pick_up(now_ms: int) -> void:
	if not item_pouch or _controller == null:
		return
	var feet := Vector2i(int(_controller.x), int(_controller.y))
	var box := Rect2i(feet + PICK_BOX.position, PICK_BOX.size)
	var skill: int = int(record.get("skill", 0))
	for drop: DropView in field.drops.values():
		if not is_instance_valid(drop) or not drop.is_pickable() or not box.has_point(drop.get_pick_point()):
			continue
		if drop.meso == 0 and (not skill & Pets.SKILL_PICKUP_ITEM or _holds_quest_amount(drop)):
			continue
		if now_ms < int(_pick_retry_ms.get(drop.id, 0)) or not field.may_pick_up(drop):
			continue
		_pick_retry_ms[drop.id] = now_ms + PICK_RETRY_MS
		send(PetPackets.pet(Pets.Action.PICKUP, { "id": drop.id }))
		return


## Auto-move (skill 0x4; pets.md "Pickup" 3): the nearest drop by |dx| the pet could take within its search box
## (±125 px, ±275 with 0x2; 50 above to 10 below) and on its foothold group becomes its target; none: it follows.
func _pick_drop_target(now_ms: int) -> void:
	var skill: int = int(record.get("skill", 0))
	_controller.drop_x = NAN
	if not item_pouch or not skill & Pets.SKILL_DROP_SWEEP or _controller.foothold == null:
		return
	var half: int = LONG_SEARCH_HALF_WIDTH if skill & Pets.SKILL_LONG_RANGE else SEARCH_HALF_WIDTH
	var best: float = INF
	for drop: DropView in field.drops.values():
		if not is_instance_valid(drop) or not drop.is_pickable() or now_ms < int(_pick_retry_ms.get(drop.id, 0)):
			continue
		if drop.meso == 0 and (not skill & Pets.SKILL_PICKUP_ITEM or _holds_quest_amount(drop)):
			continue
		if not field.may_pick_up(drop):
			continue
		var at: Vector2i = drop.get_pick_point()
		var dx: float = at.x - _controller.x
		var dy: float = at.y - _controller.y
		if absf(dx) > half or dy < -SEARCH_ABOVE or dy > SEARCH_BELOW or absf(dx) >= best:
			continue
		# Only a drop on a foothold the pet can reach: the same foothold group (pets.md "Pickup" 3).
		var under: Foothold = field.space.find_foothold_below(at.x, at.y - 1)[0]
		if under == null or under.group != _controller.foothold.group:
			continue
		best = absf(dx)
		_controller.drop_x = at.x


## The pet's own warp effect, flipped by its facing, without a sound (pets.md "Movement" 1: no Basic/Teleport
## fallback; every live pet has one).
func _play_warp(view: PetView) -> void:
	if view != null:
		_play_effect(view, "%d/warp" % view.pet_id, not view.is_facing_left())


## Plays the pet effect at [param path] (Effect/PetEff.img) over [param view], [param mirrored] for a right-facing
## pet.
func _play_effect(view: PetView, path: String, mirrored: bool = false) -> void:
	var effects: SpriteAnimationSetData = Assets.effect("pet_effect")
	if view == null or effects == null or not effects.animations.has(path):
		return
	OneShotEffect.play(view.get_parent(), effects.animations[path], view.position, mirrored)


## The pet's own sound for [param action] (Sound/Pet.img/<pet>/<action>), when it has one.
func _play_sound(view: PetView, action: String) -> void:
	var sound: String = "Pet/%d/%s" % [view.pet_id, action] if view != null else ""
	if not sound.is_empty() and Assets.has_exact_sound(sound):
		Sfx.play(field, sound, 0, view.position)


## Whether the owner already holds the amount of [param drop]'s item its quest asks for: the pet neither walks to
## such a drop nor picks it up (pets.md "Pickup" 2, drops.md 23a; items only, never mesos).
func _holds_quest_amount(drop: DropView) -> bool:
	return QuestItemNeeds.is_enough(drop.item_id, _count_item(drop.item_id))


func _count_item(item_id: int) -> int:
	var total: int = 0
	for entry: Array in (field.inventory.get(ItemData.get_tab(item_id), { }) as Dictionary).values():
		if int(entry[0]) == item_id:
			total += int(entry[1])
	return total
