## Beauty (server/server_beauty.gd, server/server_beauty_album.gd,
## server/beauty_salon_script.gd; items.md "Beauty, crates and stamps"):
## cosmetic coupons, the Beauty Album (save / apply / delete / films, town
## only, 3 s apart) and a salon NPC's coupon dialog.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
## Frieren Hair Coupon (unisex hair 32000) and Frieren Face Coupon (22000).
const HAIR_COUPON: int = 2542000
const FACE_COUPON: int = 2897000
const SKIN_COUPON: int = 5153000
## Ms. Tan, Henesys Skin-Care.
const MS_TAN: int = 217
const NON_TOWN: int = 1000

var harness: Harness
var styler: ClientSession
var viewer: ClientSession


func before_each() -> void:
	harness = Harness.new()
	var joined: Array[ClientSession] = Social.join_all(harness, ["Styler", "Viewer"])
	styler = joined[0]
	viewer = joined[1]


func album_request(action: int, tab: int, slot: int) -> Dictionary:
	harness.send(styler, BeautyAlbumPackets.beauty_album(action, tab, slot))
	var replies: Array[Dictionary] = harness.step(styler, BeautyAlbum.GAP_MS)
	return Harness.first_op(replies, Packet.BEAUTY_ALBUM_STATE)


func test_style_genders() -> void:
	assert_eq(Beauty.get_style_gender(30000), 0)
	assert_eq(Beauty.get_style_gender(31000), 1)
	assert_eq(Beauty.get_style_gender(32000), -1)
	assert_eq(Beauty.get_style_gender(21001), 1)


func test_cosmetic_looks() -> void:
	var hair: ItemData = Assets.item(HAIR_COUPON)
	assert_true(Beauty.is_cosmetic(hair))
	assert_false(Beauty.is_cosmetic(Assets.item(Social.RED_POTION)))
	var look: Dictionary = ServerBeauty.get_cosmetic_look(styler.character, hair)
	assert_eq(int(look["hair"]), 32000)
	styler.character.appearance["hair"] = 32000
	assert_eq(ServerBeauty.get_cosmetic_look(styler.character, hair), { }, "the same style")


func test_using_a_hair_coupon_changes_the_look_for_everyone() -> void:
	var slot: int = Social.give(styler, HAIR_COUPON)
	harness.send(styler, InventoryPackets.use_item(slot, HAIR_COUPON))
	harness.tick()
	var replies: Array[Dictionary] = Harness.take(styler)
	assert_eq(int(styler.character.appearance["hair"]), 32000)
	assert_false(styler.character.inventory.has(HAIR_COUPON))
	assert_eq(
		Harness.first_op(replies, Packet.APPEARANCE)["appearance"],
		styler.character.appearance,
	)
	assert_eq(
		Harness.with_op(Harness.take(viewer), Packet.USER_LOOK),
		[UserPackets.user_look(styler.character.id, styler.character.get_look())],
	)


func test_a_face_coupon_of_the_current_face_is_refused() -> void:
	styler.character.appearance["face"] = 22000
	var slot: int = Social.give(styler, FACE_COUPON)
	harness.send(styler, InventoryPackets.use_item(slot, FACE_COUPON))
	assert_eq(harness.step(styler), [CharacterPackets.stat_changed({ }, true)])
	assert_true(styler.character.inventory.has(FACE_COUPON))


func test_a_new_album_has_three_open_slots_per_tab() -> void:
	assert_eq(
		ServerBeautyAlbum.get_album(styler.character),
		{
			"0": { "open": 3, "slots": { } },
			"1": { "open": 3, "slots": { } },
			"2": { "open": 3, "slots": { } },
		},
	)


func test_saving_applying_and_deleting_a_look() -> void:
	styler.character.appearance["hair"] = 30030
	var state: Dictionary = album_request(BeautyAlbum.SAVE, 0, 1)
	assert_eq(int(state["result"]), BeautyAlbum.OK)
	assert_eq(state["album"]["0"]["slots"], { "1": 30030 })
	assert_eq(int(album_request(BeautyAlbum.SAVE, 0, 1)["result"]), BeautyAlbum.IN_USE)
	styler.character.appearance["hair"] = 30000
	state = album_request(BeautyAlbum.APPLY, 0, 1)
	assert_eq(int(styler.character.appearance["hair"]), 30030)
	assert_eq(state["album"]["0"]["slots"], { "1": 30000 }, "the current look takes the slot")
	state = album_request(BeautyAlbum.DELETE, 0, 1)
	assert_eq(state["album"]["0"]["slots"], { })
	assert_eq(int(album_request(BeautyAlbum.DELETE, 0, 1)["result"]), BeautyAlbum.EMPTY)
	assert_eq(int(album_request(BeautyAlbum.APPLY, 0, 1)["result"]), BeautyAlbum.EMPTY)


func test_a_slot_past_the_open_ones_is_not_open() -> void:
	assert_eq(int(album_request(BeautyAlbum.SAVE, 0, 3)["result"]), BeautyAlbum.NOT_OPEN)


func test_requests_three_seconds_apart() -> void:
	harness.send(styler, BeautyAlbumPackets.beauty_album(BeautyAlbum.SAVE, 0, 0))
	harness.tick()
	harness.send(styler, BeautyAlbumPackets.beauty_album(BeautyAlbum.SAVE, 2, 0))
	var replies: Array[Dictionary] = harness.step(styler)
	var states: Array[Dictionary] = Harness.with_op(replies, Packet.BEAUTY_ALBUM_STATE)
	assert_eq(int(states[-1]["result"]), BeautyAlbum.TOO_SOON)


func test_the_album_works_in_towns_only() -> void:
	harness.server.set_field(styler, NON_TOWN)
	harness.send(styler, TransferPackets.enter_field(NON_TOWN))
	harness.tick()
	assert_eq(int(album_request(BeautyAlbum.SAVE, 0, 0)["result"]), BeautyAlbum.NOT_IN_TOWN)


func test_a_film_opens_a_slot_until_the_tab_is_full() -> void:
	var slot: int = Social.give(styler, 5553000, 2)
	assert_eq(int(album_request(BeautyAlbum.FILM, 0, slot)["result"]), BeautyAlbum.FILM_USED)
	assert_eq(int(ServerBeautyAlbum.get_album(styler.character)["0"]["open"]), 4)
	assert_eq(styler.character.inventory.count_item(5553000), 1)
	ServerBeautyAlbum.get_album(styler.character)["0"]["open"] = 24
	assert_eq(int(album_request(BeautyAlbum.FILM, 0, slot)["result"]), BeautyAlbum.FILMS_FULL)
	assert_eq(int(album_request(BeautyAlbum.FILM, 0, 29)["result"]), BeautyAlbum.NO_ITEM)


## Films aren't held by the album's 3 s gap: two in a row both open a slot (the user, 2026-10-30).
func test_films_in_a_row_both_open_a_slot() -> void:
	var slot: int = Social.give(styler, 5553000, 2)
	harness.send(styler, BeautyAlbumPackets.beauty_album(BeautyAlbum.FILM, 0, slot))
	harness.send(styler, BeautyAlbumPackets.beauty_album(BeautyAlbum.FILM, 0, slot))
	var states: Array[Dictionary] = Harness.with_op(harness.step(styler), Packet.BEAUTY_ALBUM_STATE)
	assert_eq(states.map(func(state: Dictionary) -> int: return int(state["result"])), [6248, 6248])
	assert_eq(int(ServerBeautyAlbum.get_album(styler.character)["0"]["open"]), 5)


## A film's description shows its tab's open slots in place of "%d" (the user, 2026-10-30).
func test_a_film_description_shows_the_open_slots() -> void:
	BeautyAlbum.remember_open_counts({ "0": { "open": 7 } })
	assert_eq(BeautyAlbum.fill_film_text(5553000, "(currently: %d slots)"), "(currently: 7 slots)")
	assert_eq(BeautyAlbum.fill_film_text(5552000, "(currently: %d slots)"), "(currently: 3 slots)", "face: the free 3")
	assert_eq(BeautyAlbum.fill_film_text(2000000, "%d"), "%d", "other items as they are")
	BeautyAlbum.remember_open_counts({ })


## Ms. Tan: her greeting (Next), the skin choice dialog without the current
## skin, then the coupon is used and the result shows before / after.
func test_the_skin_care_salon_changes_the_skin_for_a_coupon() -> void:
	Social.give(styler, SKIN_COUPON)
	var script: NpcScript = (load(ServerNpcs.SCRIPT_PATH % MS_TAN) as GDScript).new() as NpcScript
	ServerNpcs.run_script(harness.server, styler, script, MS_TAN)
	var greeting: Dictionary = Harness.first_op(Harness.take(styler), Packet.NPC_DIALOG)
	assert_eq(int(greeting["npc_id"]), MS_TAN)
	harness.send(styler, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	var choice: Dictionary = Harness.first_op(harness.step(styler), Packet.NPC_DIALOG)
	assert_eq(int(choice["type"]), NpcDialogs.STYLE_CHOICE)
	assert_eq(choice["styles"], [1, 2, 3, 4, 5, 6], "skin 0 is the current one")
	harness.send(styler, NpcPackets.npc_dialog_reply(NpcDialogs.STYLE_CHOICE, 3))
	var replies: Array[Dictionary] = harness.step(styler)
	assert_eq(int(styler.character.appearance["skin"]), 3)
	assert_false(styler.character.inventory.has(SKIN_COUPON))
	var result: Dictionary = Harness.first_op(replies, Packet.NPC_DIALOG)
	assert_eq(int(result["type"]), NpcDialogs.STYLE_RESULT)
	assert_eq(str(result["text"]), BeautySalonScript.RESULT_TEXTS["skin"])


func test_the_salon_refuses_without_a_coupon() -> void:
	var script: NpcScript = (load(ServerNpcs.SCRIPT_PATH % MS_TAN) as GDScript).new() as NpcScript
	ServerNpcs.run_script(harness.server, styler, script, MS_TAN)
	Harness.take(styler)
	harness.send(styler, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	var refusal: Dictionary = Harness.first_op(harness.step(styler), Packet.NPC_DIALOG)
	assert_true(str(refusal["text"]).contains(BeautySalonScript.NO_COUPON))
	assert_eq(int(styler.character.appearance.get("skin", 0)), 0)


func test_coupon_choices() -> void:
	var appearance: Dictionary = { "hair": 30032, "face": 20100, "skin": 2 }
	assert_eq(Beauty.get_choices(SKIN_COUPON, appearance, 0), [0, 1, 3, 4, 5, 6] as Array[int])
	var colors: Array[int] = Beauty.get_choices(5151100, appearance, 0)
	assert_false(30032 in colors)
	for hair: int in colors:
		assert_eq(hair - hair % 10, 30030)
	assert_snapshot(
		"social/beauty_choices",
		{
			"haircolor": colors,
			"eyecolor": Beauty.get_choices(5152100, appearance, 0),
			"hair_signature_male": Beauty.get_choices(5150100, appearance, 0),
			"face_signature_female": Beauty.get_choices(5152200, appearance, 1),
		},
	)
