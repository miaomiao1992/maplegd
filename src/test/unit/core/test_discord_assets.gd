## DiscordAssets (core/discord_assets.gd): the Rich Presence art keys shared with the exporter, and
## the fallbacks for maps without a known mark and worlds without button art.
extends "res://test/fixtures/cw_test.gd"


func test_keys() -> void:
	assert_eq(DiscordAssets.mark_key("Henesys"), "mark_henesys")
	assert_eq(DiscordAssets.world_key(80), "world_80")
	assert_eq(DiscordAssets.world_key(DiscordAssets.UNNAMED_WORLD), "world_default")


func test_map_image_falls_back() -> void:
	assert_eq(DiscordAssets.map_image(null), DiscordAssets.FALLBACK)
	var data := MapData.new()
	assert_eq(DiscordAssets.map_image(data), "maple", "no info")


func test_cw_images() -> void:
	var images: Dictionary = {
		"henesys": DiscordAssets.map_image(Assets.map_data(10001000)),
		"world_80": DiscordAssets.world_image(80),
		"world_12345": DiscordAssets.world_image(12345),
	}
	assert_eq(images["world_12345"], DiscordAssets.WORLD_FALLBACK)
	assert_snapshot("core/discord_images", images)
