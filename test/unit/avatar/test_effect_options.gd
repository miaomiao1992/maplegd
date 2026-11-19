## EffectOptions (avatar/effect_options.gd; avatar.md 33a): the five effect
## flags as bits, as the request's five 0 / 1 values, as QuestEx 90013's text
## and as the look's last entry; and what they switch on the avatar: a cash
## weapon's effect pieces by Default Effects (every action but jump) and Jump
## Effects (jump).
extends "res://test/fixtures/cw_test.gd"

## Frieren's Staff: effect pieces in stand1, walk1 and jump of its folder 30.
const EFFECT_SKIN: int = 1702030
const SWORD: int = 1302000
const BASE_LOOK: Array = [["", 2000], ["", 12000], ["Face", 20000], ["Hair", 30000]]
const SKIN_LOOK: Array = BASE_LOOK + [["Weapon", SWORD], ["Weapon", EFFECT_SKIN]]


func _options(off: Array) -> int:
	var options: int = EffectOptions.ALL_ON
	for flag: EffectOptions.Flag in off:
		options = EffectOptions.with_flag(options, flag, false)
	return options


## The names of the cash weapon's pieces [param avatar] draws now.
func _skin_pieces(avatar: Avatar) -> Array:
	var pieces: Array = []
	for entry: Array in avatar.get(&"_draw_list") as Array:
		if entry[4] != null and (entry[4] as AvatarPartData).id == EFFECT_SKIN:
			pieces.append(String((entry[5] as AvatarSpriteData).part_name))
	pieces.sort()
	return pieces


func _has_effect_piece(avatar: Avatar) -> bool:
	return _skin_pieces(avatar).any(
		func(piece: String) -> bool:
			return piece.begins_with("effect"),
	)


func _has_weapon_piece(avatar: Avatar) -> bool:
	return _skin_pieces(avatar).any(
		func(piece: String) -> bool:
			return piece.begins_with("weapon"),
	)


func test_all_flags_are_on_by_default() -> void:
	assert_eq(EffectOptions.ALL_ON, 0b11111)
	assert_eq(EffectOptions.to_values(EffectOptions.ALL_ON), [1, 1, 1, 1, 1] as Array[int])
	assert_eq(EffectOptions.from_values([]), EffectOptions.ALL_ON, "missing values are on")
	assert_eq(EffectOptions.from_record(""), EffectOptions.ALL_ON, "no record: on")
	assert_eq(EffectOptions.get_from_look(BASE_LOOK), EffectOptions.ALL_ON, "a look without the entry")
	for flag: EffectOptions.Flag in EffectOptions.Flag.values():
		assert_true(EffectOptions.is_on(EffectOptions.ALL_ON, flag))


func test_values_travel_in_the_table_order() -> void:
	# wp_normal, wp_jump, wp_particle, cape, cap.
	var options: int = EffectOptions.from_values([1, 0, 1, 0, 1])
	assert_true(EffectOptions.is_on(options, EffectOptions.Flag.WP_NORMAL))
	assert_false(EffectOptions.is_on(options, EffectOptions.Flag.WP_JUMP))
	assert_true(EffectOptions.is_on(options, EffectOptions.Flag.WP_PARTICLE))
	assert_false(EffectOptions.is_on(options, EffectOptions.Flag.CAPE))
	assert_true(EffectOptions.is_on(options, EffectOptions.Flag.CAP))
	assert_eq(EffectOptions.to_values(options), [1, 0, 1, 0, 1] as Array[int])
	for bits: int in EffectOptions.ALL_ON + 1:
		assert_eq(EffectOptions.from_values(EffectOptions.to_values(bits)), bits)


func test_only_five_zero_or_one_values_are_valid() -> void:
	assert_true(EffectOptions.are_valid_values([1, 0, 1, 0, 1]))
	assert_true(EffectOptions.are_valid_values([0, 0, 0, 0, 0]))
	assert_false(EffectOptions.are_valid_values([1, 0, 1, 0]), "four values")
	assert_false(EffectOptions.are_valid_values([1, 0, 1, 0, 1, 1]), "six values")
	assert_false(EffectOptions.are_valid_values([1, 0, 2, 0, 1]), "a 2")
	assert_false(EffectOptions.are_valid_values([1, 0, -1, 0, 1]), "a negative")
	assert_false(EffectOptions.are_valid_values([1, 0, "1", 0, 1]), "a string")
	assert_false(EffectOptions.are_valid_values(null))
	assert_false(EffectOptions.are_valid_values(31))


func test_record_names_each_flag_and_reads_a_missing_key_as_on() -> void:
	var options: int = _options([EffectOptions.Flag.WP_JUMP, EffectOptions.Flag.CAP])
	var text: String = EffectOptions.to_record(options)
	assert_eq(text, "cap=0;cape=1;wp_jump=0;wp_normal=1;wp_particle=1")
	assert_eq(EffectOptions.from_record(text), options)
	assert_eq(EffectOptions.from_record("wp_normal=0"), _options([EffectOptions.Flag.WP_NORMAL]))
	assert_eq(EffectOptions.from_record("cape=0;cap=x"), _options([EffectOptions.Flag.CAPE]), "only \"0\" is off")
	for bits: int in EffectOptions.ALL_ON + 1:
		assert_eq(EffectOptions.from_record(EffectOptions.to_record(bits)), bits)


func test_look_carries_the_flags_as_its_last_entry() -> void:
	var options: int = _options([EffectOptions.Flag.WP_NORMAL])
	var look: Array = EffectOptions.put_in_look(SKIN_LOOK, options)
	assert_eq(look.size(), SKIN_LOOK.size() + 1)
	assert_eq(look[-1], [EffectOptions.LOOK_CATEGORY, options])
	assert_eq(EffectOptions.get_from_look(look), options)
	assert_eq(SKIN_LOOK.size(), 6, "the look given is left alone")
	# Changed flags replace the entry; all on leaves it out.
	var changed: Array = EffectOptions.put_in_look(look, _options([EffectOptions.Flag.CAPE]))
	assert_eq(changed.size(), look.size())
	assert_eq(EffectOptions.get_from_look(changed), _options([EffectOptions.Flag.CAPE]))
	assert_eq(EffectOptions.put_in_look(look, EffectOptions.ALL_ON), SKIN_LOOK)
	assert_eq(MessageCodec.round_trip({ "look": look })["look"], look, "it survives the wire")


func test_cash_weapon_effect_pieces_follow_default_and_jump_effects() -> void:
	assert_true(CashWeaponSkin.is_effect_piece(&"effect"))
	assert_true(CashWeaponSkin.is_effect_piece(&"effect2"))
	assert_false(CashWeaponSkin.is_effect_piece(&"weapon"))
	assert_false(CashWeaponSkin.is_effect_piece(&"weaponL"))
	var no_normal: int = _options([EffectOptions.Flag.WP_NORMAL])
	var no_jump: int = _options([EffectOptions.Flag.WP_JUMP])
	assert_false(CashWeaponSkin.shows_effect_pieces(no_normal, false))
	assert_true(CashWeaponSkin.shows_effect_pieces(no_normal, true))
	assert_true(CashWeaponSkin.shows_effect_pieces(no_jump, false))
	assert_false(CashWeaponSkin.shows_effect_pieces(no_jump, true))
	# The other three flags hide no piece.
	var others: int = _options([EffectOptions.Flag.WP_PARTICLE, EffectOptions.Flag.CAPE, EffectOptions.Flag.CAP])
	assert_true(CashWeaponSkin.shows_effect_pieces(others, false))
	assert_true(CashWeaponSkin.shows_effect_pieces(others, true))


func test_avatar_hides_the_skins_effect_pieces_by_action() -> void:
	var avatar: Avatar = add_child_autofree(Avatar.new())
	avatar.wear(SKIN_LOOK)
	assert_eq(avatar.effect_options, EffectOptions.ALL_ON)
	for action: StringName in [&"stand1", &"walk1", &"jump"]:
		avatar.show_action(action, true)
		assert_true(_has_effect_piece(avatar), "all on: %s draws the effect" % action)
	# Default Effects off: gone in every action but jump; the weapon piece stays.
	avatar.set_effect_options(_options([EffectOptions.Flag.WP_NORMAL]))
	for action: StringName in [&"stand1", &"walk1"]:
		avatar.show_action(action, true)
		assert_false(_has_effect_piece(avatar), "Default Effects off: %s" % action)
		assert_true(_has_weapon_piece(avatar), "the weapon itself is never hidden (%s)" % action)
	avatar.show_action(&"jump", true)
	assert_true(_has_effect_piece(avatar), "Default Effects off: jump keeps its effect")
	# Jump Effects off: gone in jump only.
	avatar.set_effect_options(_options([EffectOptions.Flag.WP_JUMP]))
	assert_false(_has_effect_piece(avatar), "Jump Effects off: jump")
	assert_true(_has_weapon_piece(avatar))
	avatar.show_action(&"stand1", true)
	assert_true(_has_effect_piece(avatar), "Jump Effects off: stand1 keeps its effect")
	# Special Effects, Cape and Hat hide nothing of the weapon.
	avatar.set_effect_options(
		_options([EffectOptions.Flag.WP_PARTICLE, EffectOptions.Flag.CAPE, EffectOptions.Flag.CAP])
	)
	assert_true(_has_effect_piece(avatar))


func test_avatar_takes_the_flags_its_look_carries() -> void:
	var avatar: Avatar = add_child_autofree(Avatar.new())
	var all_on: Array = []
	avatar.wear(SKIN_LOOK)
	all_on = _skin_pieces(avatar)
	avatar.wear(EffectOptions.put_in_look(SKIN_LOOK, _options([EffectOptions.Flag.WP_NORMAL])))
	assert_eq(avatar.effect_options, _options([EffectOptions.Flag.WP_NORMAL]))
	assert_false(_has_effect_piece(avatar), "standing without Default Effects")
	assert_true(_has_weapon_piece(avatar))
	# The entry is no part: the same parts are worn.
	assert_eq(avatar.parts.size(), (SKIN_LOOK + Avatar.implicit_parts(SKIN_LOOK)).size())
	avatar.wear(SKIN_LOOK)
	assert_eq(avatar.effect_options, EffectOptions.ALL_ON, "a look without the entry turns everything on")
	assert_eq(_skin_pieces(avatar), all_on)
