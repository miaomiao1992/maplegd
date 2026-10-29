## A map's portals and how the v83 client finds the one a character uses (CPortalList: loaded by 0x71165A,
## searched by 0x712AB1 / 0x712B61 / 0x712B24). Portals are searched from the last one in the map back to the
## first.
class_name PortalList
extends RefCounted

## Portal types (WZ "pt").
enum Type {
	SPAWN = 0,
	HIDDEN = 1,
	VISIBLE = 2,
	TOUCH = 3,
	CHANGEABLE = 4,
	CHANGEABLE_HIDDEN = 5,
	TOWN_PORTAL_POINT = 6,
	SCRIPT = 7,
	SCRIPT_HIDDEN = 8,
	SCRIPT_TOUCH = 9,
	HIDDEN_ANIMATED = 10,
	SCRIPT_HIDDEN_ANIMATED = 11,
	SPRING_1 = 12,
	SPRING_2 = 13,
	## A script portal to a party quest's next stage (field.md Data, pt 14).
	SCRIPT_NEXT_STAGE = 14,
}

## Target map of portals that lead nowhere (WZ "tm").
const NO_MAP: int = 999999999
## Types drawn with the "pv" animation (0x71165A).
const VISIBLE_TYPES: Array[int] = [Type.VISIBLE, Type.CHANGEABLE, Type.SCRIPT]
## Types also entered by touching them, every update (the second list of 0x71165A).
const TOUCH_TYPES: Array[int] = [Type.TOUCH, Type.SCRIPT_TOUCH, Type.SPRING_1, Type.SPRING_2]
## Types that never teleport within their own map (0x94DF9B).
const NO_LOCAL_TELEPORT_TYPES: Array[int] = [Type.CHANGEABLE, Type.CHANGEABLE_HIDDEN]
## Types that run a server script when they lead nowhere (field.md "Portals and map transfer" 3).
const SCRIPT_TYPES: Array[int] = [Type.SCRIPT, Type.SCRIPT_HIDDEN, Type.SCRIPT_HIDDEN_ANIMATED, Type.SCRIPT_NEXT_STAGE]
## Pressing up enters a portal within this many pixels of it horizontally (0x94DF9B passes 20) and
## vertically (0x712AB1).
const KEY_HALF_WIDTH: int = 20
const KEY_HALF_HEIGHT: int = 50
## Touch area of a portal without "hRange" / "vRange", centered on it.
const DEFAULT_RANGE: int = 100

## The Adventurer's Journal portals (The Marks We Leave Behind): each one is there only while its quest is started
## (the user, live 2026-10-28).
const JOURNAL_PORTALS: Dictionary[String, int] = {
	"pt_600005": 600005,
	"pt_600006": 600006,
	"pt_600007": 600007,
	"pt_600009": 600009,
	"pt_600010": 600010,
}

## Portals in map order, without the town portal points (kept apart by the client).
var portals: Array[PortalData] = []
## Portals the character can't see or use now (by id): a house portal without a house there, a journal portal
## outside its quest.
var closed: Dictionary[int, bool] = { }


func _init(map_portals: Array[PortalData]) -> void:
	for portal: PortalData in map_portals:
		if portal.type != Type.TOWN_PORTAL_POINT:
			portals.append(portal)


## The portal pressing up at ([param x], [param y]) enters, or null: the last one (not a spawn point) whose
## box of [constant KEY_HALF_WIDTH] × [constant KEY_HALF_HEIGHT] around it holds the point.
func find_key_portal(x: int, y: int) -> PortalData:
	for index: int in range(portals.size() - 1, -1, -1):
		var portal: PortalData = portals[index]
		if (
			portal.type != Type.SPAWN and not closed.has(portal.id)
			and box_has(
				portal.x - KEY_HALF_WIDTH,
				portal.y - KEY_HALF_HEIGHT,
				portal.x + KEY_HALF_WIDTH,
				portal.y + KEY_HALF_HEIGHT,
				x,
				y,
			)
		):
			return portal
	return null


## The touch portal ([constant TOUCH_TYPES]) whose "hRange" × "vRange" box, centered on it, holds
## ([param x], [param y]), or null.
func find_touch_portal(x: int, y: int) -> PortalData:
	for index: int in range(portals.size() - 1, -1, -1):
		var portal: PortalData = portals[index]
		if portal.type not in TOUCH_TYPES or closed.has(portal.id):
			continue
		@warning_ignore("integer_division")
		var half_width: int = int(portal.properties.get("hRange", DEFAULT_RANGE)) / 2
		@warning_ignore("integer_division")
		var half_height: int = int(portal.properties.get("vRange", DEFAULT_RANGE)) / 2
		if box_has(portal.x - half_width, portal.y - half_height, portal.x + half_width, portal.y + half_height, x, y):
			return portal
	return null


## The quest [param portal] needs completed to be there, its find not yet taken ([constant JOURNAL_PORTALS]), or 0.
static func get_gate_quest(portal: PortalData) -> int:
	return JOURNAL_PORTALS.get(portal.script_name, 0)


## The last portal named [param portal_name], or null.
func find_named(portal_name: String) -> PortalData:
	for index: int in range(portals.size() - 1, -1, -1):
		if portals[index].portal_name == portal_name:
			return portals[index]
	return null


## Whether ([param x], [param y]) lies in the box from ([param left], [param top]) up to but not including
## ([param right], [param bottom]) (PtInRect).
static func box_has(left: int, top: int, right: int, bottom: int, x: int, y: int) -> bool:
	return x >= left and x < right and y >= top and y < bottom
