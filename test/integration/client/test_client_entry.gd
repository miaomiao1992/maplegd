## The client-side Field entering a CW map on the in-memory server.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")

var client: ClientFixture


func before_each() -> void:
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()


func test_entering_henesys_shows_the_map_player_and_hud() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var field: Field = client.field
	assert_eq(field.map_id, ServerHarness.HENESYS)
	assert_not_null(field.player)
	assert_not_null(field.data)
	assert_false(field.npcs.is_empty(), "Henesys has NPCs")
	assert_not_null(field.hud)
	assert_false(client.sent_with_op(Packet.ENTER_FIELD).is_empty())


func test_the_inventory_sent_on_entering_marks_nothing_new() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var mark: NewItemMark = client.field.hud.item_window.new_mark
	client.field.character_client._on_inventory_operation(
		InventoryPackets.inventory_operation(ItemData.Tab.CASH, { 1: [Pets.PREMIUM_FOOD, 5] }, false, true)
	)
	assert_false(mark.is_marked(), "the login load isn't a gain")
	client.field.character_client._on_inventory_operation(
		InventoryPackets.inventory_operation(ItemData.Tab.CASH, { 2: [Pets.PREMIUM_FOOD, 1] })
	)
	assert_eq(mark.slot, 2, "a later gain still marks")


## The character's saved Enable 3 Rows comes back on entering (the user, 2026-10-29: it didn't persist).
func test_the_saved_three_rows_option_comes_back() -> void:
	# start() points the options at this file.
	DirAccess.make_dir_recursive_absolute(ClientFixture.UiFixtures.TMP_DIR)
	var config := ConfigFile.new()
	config.set_value(GameOptions.SOCIAL_SECTION % "Hero", GameOptions.QUICK_SLOT_3_ROWS, 1)
	config.save(ClientFixture.UiFixtures.OPTIONS_PATH)
	await client.start("Hero", ServerHarness.HENESYS)
	assert_true(client.field.hud.windows.quick_slot.three_rows)


## The swing trail comes from the weapon mastery's afterimage set: the player's own, and a remote attacker's from
## its attack message (the user, 2026-10-29: the trail didn't change with the mastery).
func test_the_trail_follows_the_weapon_mastery() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var player: Player = client.field.player
	player.stats.weapon_mastery = 6
	assert_eq(player._get_afterimage_set(), 6)
	var remote := RemoteCharacter.new()
	add_child_autofree(remote)
	remote.play_attack({ "mastery": 10 }, { }, 0)
	assert_eq(remote._get_afterimage_set(), 10)


## A mob's hit leaves a climbing character on its ladder or rope; only fixed-damage mobs still knock it off (CW
## combat.md 49a; the user, 2026-10-30).
func test_a_hit_keeps_a_climber_on_the_ladder() -> void:
	await client.start("Climber", 10001002)
	var player: Player = client.field.player
	var mob: Mob = client.field.mobs[0]
	assert_false(player.hits._holds_on(mob), "standing: knocked back")
	player.controller.ladder_rope = LadderRopeData.new()
	assert_true(player.hits._holds_on(mob), "climbing: stays on")
	var fixed: MobData = mob.data.duplicate()
	fixed.info = mob.data.info.duplicate()
	fixed.info["fixedDamage"] = 1
	mob.data = fixed
	assert_false(player.hits._holds_on(mob), "a fixed-damage mob knocks it off")
	player.controller.ladder_rope = null


## The Beauty Album is part of the Equipment window: it rides along, and closing the Equipment window closes it too
## (one Esc; the user, 2026-10-30).
func test_the_beauty_album_closes_with_the_equipment_window() -> void:
	await client.start("Styler", ServerHarness.HENESYS)
	var hud: Hud = client.field.hud
	hud.windows.toggle_equipment_window()
	client.field.beauty_album_client.toggle()
	var album: BeautyAlbumWindow = client.field.beauty_album_client._window
	assert_eq(album.get_parent(), hud.equipment_window, "part of the Equipment window")
	assert_eq(album.tool_tip_layer, hud.windows._popups, "its hint goes to the popups")
	hud.windows.toggle_equipment_window()
	assert_null(client.field.beauty_album_client._window, "closed with it")
	await wait_process_frames(1)
	assert_false(is_instance_valid(album))


## After an Up-key teleport within the map, a held Up waits the key repeat delay before using a portal again, so a
## two-way portal doesn't bounce the character straight back (the user, live 2026-10-30).
func test_an_in_map_portal_waits_before_the_next() -> void:
	await client.start("Walker", ServerHarness.HENESYS)
	var field: Field = client.field
	field._entered_ms = field.time_ms - Field.ENTER_GRACE_MS
	var target: PortalData = field.portals.find_named("sp")
	var source := PortalData.new()
	source.type = PortalList.Type.VISIBLE
	source.target_map = field.map_id
	source.target_portal_name = target.portal_name
	var mobility: PlayerMobility = field.player.mobility
	# No exclusive request pending (entering may still hold one).
	field.hud.exclusive_gate.clear()
	field.hud.exclusive_gate._last_ms = -ExclusiveGate.DEFAULT_GAP_MS
	field._on_portal_entered(source, false)
	assert_eq(client.sent_with_op(Packet.TELEPORT_REPORT).size(), 1, "the first teleport")
	# Landed, past the client's own 120 ms teleport lock.
	mobility._teleport_pending = false
	field._on_portal_entered(source, false)
	assert_eq(client.sent_with_op(Packet.TELEPORT_REPORT).size(), 1, "held back within the gap")
	field._in_map_teleport_ms -= Field.IN_MAP_PORTAL_GAP_MS
	field._on_portal_entered(source, false)
	assert_eq(client.sent_with_op(Packet.TELEPORT_REPORT).size(), 2, "allowed after it")


## An in-map portal's Teleport flash is a free effect above the portals, not the character's own (the user's live
## clip, 2026-11-02: it covers the portal and the character).
func test_an_in_map_portal_flash_draws_above_the_portals() -> void:
	await client.start("Walker", ServerHarness.HENESYS)
	var field: Field = client.field
	field._entered_ms = field.time_ms - Field.ENTER_GRACE_MS
	var source := PortalData.new()
	source.type = PortalList.Type.VISIBLE
	source.target_map = field.map_id
	source.target_portal_name = field.portals.find_named("sp").portal_name
	field.hud.exclusive_gate.clear()
	field.hud.exclusive_gate._last_ms = -ExclusiveGate.DEFAULT_GAP_MS
	field._on_portal_entered(source, false)
	assert_eq(field.free_effect_layer.find_children("*", "OneShotEffect", false, false).size(), 1, "a free effect")
	assert_eq(field.player.find_children("*", "OneShotEffect", true, false).size(), 0, "not the character's own")
