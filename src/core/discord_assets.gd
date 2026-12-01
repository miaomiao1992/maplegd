## The Discord Rich Presence art asset keys ([DiscordPresenceNode]), shared with the exporter
## (importer/export_discord_assets.gd), which makes one PNG per key for the Developer Portal application.
## Kept free of the field's scripts so script-mode tools can use it.
class_name DiscordAssets
extends RefCounted

const MAP_HELPER: String = "MapHelper"
const LOGIN_ART: String = "Login"
const WORLD_PREFIX: String = "ServerSelect/BtWorld/"
const WORLD_ART: String = WORLD_PREFIX + "%d/normal"
## The login's unnamed-world button (BtWorld/-1).
const UNNAMED_WORLD: int = -1

## The game icon: maps without a mark, and anything missing.
const FALLBACK: String = "maple"
const LOGIN: String = "login"
const CASH_SHOP: String = "cash_shop"
const WORLD_FALLBACK: String = "world_default"


## Map mark [param mark]'s key ("Henesys" → "mark_henesys").
static func mark_key(mark: String) -> String:
	return "mark_" + mark.to_lower()


## World [param world_id]'s key ("world_80"; the unnamed-world one for -1).
static func world_key(world_id: int) -> String:
	return WORLD_FALLBACK if world_id == UNNAMED_WORLD else "world_%d" % world_id


## The map's mark key, or the fallback for a map without a mark or with one not in MapHelper (so not exported).
static func map_image(data: MapData) -> String:
	if data == null or data.info == null:
		return FALLBACK
	var mark: String = str(data.info.properties.get("mapMark", ""))
	if mark in ["", "None"]:
		return FALLBACK
	var helper: UiLayoutData = Assets.ui_layout(MAP_HELPER)
	if helper == null or helper.get_canvas("mark/" + mark) == null:
		return FALLBACK
	return mark_key(mark)


## The world's icon key, or the unnamed-world one when the world has no button art.
static func world_image(world_id: int) -> String:
	var art: UiLayoutData = Assets.ui_layout(LOGIN_ART)
	if art == null or art.get_animation(WORLD_ART % world_id) == null:
		return WORLD_FALLBACK
	return world_key(world_id)
