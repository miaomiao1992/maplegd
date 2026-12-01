@tool
## A whole map converted from "Map/Map/MapN/<id>.img".
##
## Sprites are not embedded: tiles, objects and backgrounds reference their sets by name, which
## [MapAssets] resolves to the converted Map/Tile, Map/Obj and Map/Back resources.
class_name MapData
extends Resource

@export var id: int
## The names from String/Map.img ("mapName", "streetName").
@export var map_name: String = ""
@export var street_name: String = ""
## Its description (String/Map.img "mapDesc", the world map's tooltip), often empty.
@export var map_desc: String = ""
@export var info: MapInfoData
## Its reactor placements (the server spawns them): {"id", "x", "y", "flipped", "time" (reactorTime, s),
## "name"}.
@export var reactors: Array[Dictionary] = []
## Its seats ("seat/<i>" points; field.md "Seats and chairs" 1), in index order.
@export var seats: Array[Vector2i] = []
## The map's "area" rects in index order (KPQ's puzzle spots; read only by the server).
@export var areas: Array[Rect2i] = []
## Its ship ("shipObj"; field.md "Ships and instanced maps" 3; live only 010002090): {"x" docked, "x0" away,
## "y", "t_move" (s), "flipped", "kind", "art" (SpriteAnimationData)}; empty for none.
@export var ship: Dictionary = { }
## Its minimap, null for maps without one.
@export var minimap: MinimapData
## Its time-of-day clock's area in map coordinates ("clock"; live only 010002090), empty for none.
@export var clock := Rect2i()
@export var footholds: Array[FootholdData] = []
@export var ladder_ropes: Array[LadderRopeData] = []
@export var portals: Array[PortalData] = []
@export var life: Array[LifeData] = []
## Backgrounds in draw order.
@export var backgrounds: Array[BackgroundData] = []
## The eight rendering layers, index 0 drawn first.
@export var layers: Array[MapLayerData] = []


## Returns the first portal named [param portal_name], or null.
func find_portal(portal_name: String) -> PortalData:
	for portal: PortalData in portals:
		if portal.portal_name == portal_name:
			return portal
	return null
