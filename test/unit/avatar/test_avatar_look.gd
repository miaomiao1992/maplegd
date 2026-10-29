## AvatarLook (avatar/avatar_look.gd; wave 1E): the look the select screen,
## the player and the others in the map draw (B10: the select screen uses the
## same build). Base parts come from the appearance with face / hair defaults;
## worn items from the negative Equip / Deco slots, a cash item hiding the
## normal one of its slot and the pet's equip left out. ChatType's log types
## are pinned too.
extends "res://test/fixtures/cw_test.gd"

const CAP: int = 1002000
const CASH_CAP: int = 1002186
const SWORD: int = 1302000
const PET_EQUIP: int = 1802000
const COAT: int = 1040002


func test_base_parts_follow_the_skin_and_default_face_and_hair() -> void:
	assert_eq(AvatarLook.get_base_parts({ }), [["", 2000], ["", 12000], ["Face", 20000], ["Hair", 30000]])
	assert_eq(
		AvatarLook.get_base_parts({ "skin": 3, "face": 21001, "hair": 31002 }),
		[["", 2003], ["", 12003], ["Face", 21001], ["Hair", 31002]],
	)
	assert_eq(AvatarLook.DEFAULT_FACE, 20000)
	assert_eq(AvatarLook.DEFAULT_HAIR, 30000)


## Only negative (worn) slots count; a cash cap at −(100 + 1) hides the cap at
## −1; the pet's equip is drawn on the pet, not the character.
func test_worn_parts() -> void:
	var tabs: Dictionary = {
		ItemData.Tab.EQUIP: {
			-1: [CAP, 1, { }],
			-11: [SWORD, 1, { }],
			-5: [COAT, 1, { }],
			-14: [PET_EQUIP, 1, { }],
			3: [CAP, 1, { }],
		},
		ItemData.Tab.DECO: { -(EquipSlots.CASH_OFFSET + 1): [CASH_CAP, 1, { }], 2: [CASH_CAP, 1, { }] },
	}
	var worn: Array = AvatarLook.get_worn_parts(tabs)
	assert_does_not_have(worn, ["Cap", CAP], "covered by the cash cap")
	assert_has(worn, ["Cap", CASH_CAP])
	assert_has(worn, ["Weapon", SWORD])
	assert_has(worn, ["Coat", COAT])
	assert_eq(worn.size(), 3, "no pet equip, no held items")
	assert_eq(EquipSlots.get_slot(PET_EQUIP), EquipSlots.PET_EQUIP)


func test_build_is_base_then_worn() -> void:
	var tabs: Dictionary = { ItemData.Tab.EQUIP: { -11: [SWORD, 1, { }] } }
	var appearance: Dictionary = { "skin": 1, "face": 20001, "hair": 30001 }
	assert_eq(AvatarLook.build(appearance, tabs), AvatarLook.get_base_parts(appearance) + [["Weapon", SWORD]])


## B10: the login server's character entry draws the same look as the game.
func test_select_screen_look_matches_the_game() -> void:
	var tabs: Dictionary = {
		ItemData.Tab.EQUIP: { -1: [CAP, 1, { }], -14: [PET_EQUIP, 1, { }] },
		ItemData.Tab.DECO: { -(EquipSlots.CASH_OFFSET + 1): [CASH_CAP, 1, { }] },
	}
	var record: Dictionary = {
		"id": 7,
		"name": "Dresser",
		"map_id": 10001000,
		"data": { "stats": { }, "appearance": { "skin": 2 }, "inventory": tabs },
	}
	var login := LoginServer.new(null)
	var look: Array = login.make_entry(record)["look"]
	assert_eq(look, AvatarLook.build({ "skin": 2 }, tabs))
	assert_eq(look[2], ["Face", 20000], "a missing face takes the default")
	assert_has(look, ["Cap", CASH_CAP])
	assert_does_not_have(look, ["Cap", CAP])


func test_no_ring_style_without_rings() -> void:
	assert_eq(AvatarLook.get_ring_value({ }, "chatBalloon"), 0)
	assert_eq(AvatarLook.RING_SLOTS, [12, 13, 15, 16] as Array[int])


func test_chat_types() -> void:
	assert_eq(
		[
			ChatType.NORMAL,
			ChatType.WHISPER,
			ChatType.PARTY,
			ChatType.BUDDY,
			ChatType.GRAY,
			ChatType.NOTICE,
			ChatType.ADMIN,
			ChatType.SYSTEM,
			ChatType.MEGAPHONE,
			ChatType.SUPER_MEGAPHONE,
			ChatType.ITEM_MEGAPHONE,
			ChatType.WEATHER,
			ChatType.DOUBLE_ITEM_MEGAPHONE,
		],
		[0, 1, 2, 3, 6, 9, 10, 11, 12, 13, 15, 31, 37],
	)


## A canvas's integer "z" is the client's z itself: zmap's names are −1 (front-most) … −N, so 0 draws over every
## named layer (the Inferno Horns' swing frames went behind the character).
func test_integer_z_draws_over_named_layers() -> void:
	var layers: AvatarLayerData = Assets.avatar_layers()
	var front: int = layers.get_priority(StringName(layers.order[0]))
	assert_gt(layers.get_priority(&"0"), front, "z 0 is over the front-most named layer")
	assert_eq(layers.get_priority(&"-1"), front, "z -1 is the front-most named layer")
	assert_eq(layers.get_priority(&"noSuchLayer"), -1, "an unknown name stays at the back")


## A face accessory's frames are by face expression (the Battle Scar 1017000 has no body actions): it still draws.
func test_face_accessory_draws_with_the_expression() -> void:
	var avatar: Avatar = add_child_autofree(Avatar.new())
	avatar.wear([["", 2000], ["", 12000], ["Face", 20000], ["Hair", 30000], ["Accessory", 1017000]])
	var drawn: Array = (
		avatar.get(&"_draw_list") as Array
	).map(
		func(entry: Array) -> int:
			return (entry[4] as AvatarPartData).id if entry[4] != null else 0,
	)
	assert_has(drawn, 1017000)
