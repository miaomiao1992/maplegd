## CashWeaponSkin (avatar/cash_weapon_skin.gd; avatar.md 33): a cash weapon
## (170xxxx) draws its folder named after the worn weapon's type; without that
## folder (or the action in it) it draws the type LinkCashWeaponData.img links
## (30 for every listed type), unless "exceptLinkCashWeaponData" is set; else no
## weapon is drawn. The look keeps the weapon under the cash weapon.
extends "res://test/fixtures/cw_test.gd"

## Teddy Bear: folders 30, 31, 32, 37, 38 and exceptLinkCashWeaponData.
const FLAGGED_SKIN: int = 1702013
## Janus Sword: only folder 30 since v2.0.0, no flag.
const SINGLE_FOLDER_SKIN: int = 1702116
const SWORD: int = 1302000
const WAND: int = 1372000
const SPEAR: int = 1432000
const CLAW: int = 1472000
const BASE_LOOK: Array = [["", 2000], ["", 12000], ["Face", 20000], ["Hair", 30000]]


func _skin(item_id: int) -> AvatarPartData:
	return Assets.avatar_part("Weapon", item_id)


## A synthetic cash weapon with [param folders] (type → action names) and the flag when [param excepted].
func _make_skin(folders: Dictionary, excepted: bool) -> AvatarPartData:
	var skin := AvatarPartData.new()
	skin.id = 1709999
	skin.info = { "exceptLinkCashWeaponData": 1 } if excepted else { }
	for weapon_type: int in folders:
		var actions: Dictionary = { }
		for action: String in folders[weapon_type]:
			var frame := AvatarFrameData.new()
			frame.properties = { "from": "%d/%s" % [weapon_type, action] }
			actions[action] = [frame]
		skin.weapon_types[weapon_type] = actions
	return skin


func _make_links() -> CashWeaponLinkData:
	var links := CashWeaponLinkData.new()
	links.weapon_types = { 31: 30, 43: 30, 47: 30 }
	return links


func _source(frames: Array) -> String:
	return str((frames[0] as AvatarFrameData).properties["from"]) if not frames.is_empty() else ""


## The part ids an avatar wearing [param worn] over the base look draws.
func _drawn_ids(worn: Array) -> Array:
	var avatar: Avatar = add_child_autofree(Avatar.new())
	avatar.wear(BASE_LOOK + worn)
	return (
		avatar.get(&"_draw_list") as Array
	).map(
		func(entry: Array) -> int:
			return (entry[4] as AvatarPartData).id if entry[4] != null else 0,
	)


func test_weapon_type_is_the_id_family_modulo_100() -> void:
	assert_eq(CashWeaponSkin.get_weapon_type(SWORD), 30)
	assert_eq(CashWeaponSkin.get_weapon_type(WAND), 37)
	assert_eq(CashWeaponSkin.get_weapon_type(SPEAR), 43)
	assert_eq(CashWeaponSkin.get_weapon_type(CLAW), 47)
	assert_true(CashWeaponSkin.is_skin(SINGLE_FOLDER_SKIN))
	assert_false(CashWeaponSkin.is_skin(SWORD))


## Live table: every listed type links to 30, and 30 itself (like barehands, 39) isn't listed.
func test_live_link_table() -> void:
	var links: CashWeaponLinkData = Assets.cash_weapon_links()
	assert_not_null(links)
	for weapon_type: int in [31, 32, 33, 37, 38, 40, 41, 42, 43, 44, 45, 46, 47]:
		assert_eq(links.get_linked_type(weapon_type), 30, "type %d" % weapon_type)
	assert_eq(links.get_linked_type(30), -1)
	assert_eq(links.get_linked_type(39), -1)
	assert_eq(links.frames.get("heal|0"), "alert|1", "the frame links are kept as data")


func test_converted_skins_keep_the_clients_folders() -> void:
	assert_eq(_skin(SINGLE_FOLDER_SKIN).weapon_types.keys(), [30])
	assert_eq(_skin(FLAGGED_SKIN).weapon_types.keys(), [30, 31, 32, 37, 38])
	assert_true(CashWeaponSkin.is_link_excepted(_skin(FLAGGED_SKIN)))
	assert_false(CashWeaponSkin.is_link_excepted(_skin(SINGLE_FOLDER_SKIN)))


func test_skin_with_its_own_folder_for_the_type_draws_it() -> void:
	var skin: AvatarPartData = _skin(FLAGGED_SKIN)
	var links: CashWeaponLinkData = Assets.cash_weapon_links()
	var frames: Array = CashWeaponSkin.get_frames(skin, 37, &"stand1", links)
	assert_false(frames.is_empty())
	assert_same(frames[0], skin.weapon_types[37]["stand1"][0])
	assert_eq(
		_source(
			CashWeaponSkin.get_frames(
				_make_skin({ 30: ["stand1"], 43: ["stand1"] }, false),
				43,
				&"stand1",
				_make_links(),
			)
		),
		"43/stand1",
	)


func test_skin_with_only_folder_30_draws_it_over_another_type() -> void:
	var skin: AvatarPartData = _skin(SINGLE_FOLDER_SKIN)
	var links: CashWeaponLinkData = Assets.cash_weapon_links()
	for weapon_type: int in [43, 47, 37, 30]:
		var frames: Array = CashWeaponSkin.get_frames(skin, weapon_type, &"stand2", links)
		assert_false(frames.is_empty(), "type %d" % weapon_type)
		assert_same(frames[0], skin.weapon_types[30]["stand2"][0], "type %d" % weapon_type)
	assert_eq(CashWeaponSkin.get_frames(skin, 39, &"stand1", links), [], "barehands: no link, nothing drawn")
	assert_eq(CashWeaponSkin.get_frames(skin, 43, &"stand2", null), [], "no table, no link")


func test_except_link_flag_draws_nothing_without_the_types_folder() -> void:
	var links: CashWeaponLinkData = Assets.cash_weapon_links()
	assert_eq(CashWeaponSkin.get_frames(_skin(FLAGGED_SKIN), 47, &"stand1", links), [], "live: Teddy Bear over a claw")
	var excepted: AvatarPartData = _make_skin({ 30: ["stand1", "walk1"], 31: ["stand1"] }, true)
	assert_eq(_source(CashWeaponSkin.get_frames(excepted, 31, &"stand1", _make_links())), "31/stand1")
	assert_eq(CashWeaponSkin.get_frames(excepted, 47, &"stand1", _make_links()), [], "no folder 47")
	assert_eq(CashWeaponSkin.get_frames(excepted, 31, &"walk1", _make_links()), [], "no action link either")


## Without the flag an action missing from the type's folder comes from the linked folder.
func test_missing_action_takes_the_linked_folder() -> void:
	var skin: AvatarPartData = _make_skin({ 30: ["stand1", "walk1"], 31: ["stand1"] }, false)
	assert_eq(_source(CashWeaponSkin.get_frames(skin, 31, &"stand1", _make_links())), "31/stand1")
	assert_eq(_source(CashWeaponSkin.get_frames(skin, 31, &"walk1", _make_links())), "30/walk1")
	assert_eq(_source(CashWeaponSkin.get_frames(skin, 47, &"walk1", _make_links())), "30/walk1")
	assert_eq(CashWeaponSkin.get_frames(skin, 47, &"jump", _make_links()), [])
	assert_eq(CashWeaponSkin.get_frames(skin, 45, &"stand1", _make_links()), [], "type 45 isn't in the table")


## The weapon under a cash weapon stays in the look (first); other cash items still hide their slot's item.
func test_look_keeps_the_weapon_under_a_cash_weapon() -> void:
	var tabs: Dictionary = {
		ItemData.Tab.EQUIP: { -1: [1002000, 1, { }], -11: [SPEAR, 1, { }] },
		ItemData.Tab.DECO: {
			-(EquipSlots.CASH_OFFSET + 1): [1002186, 1, { }],
			-(EquipSlots.CASH_OFFSET + 11): [SINGLE_FOLDER_SKIN, 1, { }],
		},
	}
	assert_eq(AvatarLook.get_worn_parts(tabs), [["Weapon", SPEAR], ["Cap", 1002186], ["Weapon", SINGLE_FOLDER_SKIN]])
	assert_eq(
		Avatar.implicit_parts([["Coat", 1040002], ["Pants", 1060002], ["Weapon", SINGLE_FOLDER_SKIN]]),
		[["Weapon", Avatar.BAREHANDS]],
		"a cash weapon alone is still barehanded",
	)
	assert_eq(
		PaletteWindow.wearing([["Weapon", SPEAR], ["Weapon", SINGLE_FOLDER_SKIN]], FLAGGED_SKIN, { }),
		[["Weapon", SPEAR], ["Weapon", FLAGGED_SKIN]],
	)


## The cash weapon is drawn in the weapon's place, and the weapon still picks the stance (a spear stands in stand2).
func test_avatar_draws_the_cash_weapon_instead_of_the_weapon() -> void:
	var avatar: Avatar = add_child_autofree(Avatar.new())
	avatar.wear(BASE_LOOK + [["Weapon", SPEAR], ["Weapon", SINGLE_FOLDER_SKIN]])
	assert_eq(avatar.stand_action, &"stand2")
	avatar.show_action(avatar.stand_action, true)
	var drawn: Array = (
		avatar.get(&"_draw_list") as Array
	).map(
		func(entry: Array) -> int:
			return (entry[4] as AvatarPartData).id if entry[4] != null else 0,
	)
	assert_has(drawn, SINGLE_FOLDER_SKIN)
	assert_does_not_have(drawn, SPEAR)


func test_avatar_draws_no_weapon_when_the_cash_weapon_has_nothing_for_the_type() -> void:
	assert_has(_drawn_ids([["Weapon", CLAW]]), CLAW)
	var flagged: Array = _drawn_ids([["Weapon", CLAW], ["Weapon", FLAGGED_SKIN]])
	assert_does_not_have(flagged, CLAW)
	assert_does_not_have(flagged, FLAGGED_SKIN)
	assert_has(_drawn_ids([["Weapon", WAND], ["Weapon", FLAGGED_SKIN]]), FLAGGED_SKIN)
	assert_does_not_have(_drawn_ids([["Weapon", SINGLE_FOLDER_SKIN]]), SINGLE_FOLDER_SKIN, "no weapon under it")
